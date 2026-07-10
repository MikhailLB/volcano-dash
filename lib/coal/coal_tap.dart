import 'dart:async';
import 'dart:convert';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../forge/forge_dial.dart';
import '../forge/forge_seal.dart';
import 'coal_husk.dart';

// ============================================================
// COAL TAP — AppsFlyer bridge + attribution collector
// ============================================================
// Three async channels can deliver attribution:
//   1. onInstallConversionData — fresh install (canonical path)
//   2. onDeepLinking            — UDL click event
//   3. onAppOpenAttribution     — retargeting / warm-open payload
//
// The gate must not fire until we have something usable OR a
// timeout has expired. Merge order per §"Config Request Contract"
// §2: install → warm → link (first-write-wins).
//
// Two-phase acquisition (pitfalls §11):
//   Phase 1 — race SDK callbacks with a 25 s ceiling.
//   Phase 2 — if phase 1 delivered no usable attribution, poll the
//             GCD server directly every 4 s AND wait for a warm
//             onAppOpenAttribution callback in parallel (45 s cap).
// Purely organic installs skip phase 2 entirely because the "any
// attribution" gate short-circuits the wait.
//
// TEST_ATTRIBUTION build flag injects synthetic non-organic data
// so QA can exercise the gate + WebView flow without a real
// AppsFlyer environment. Enable via
//   flutter run --dart-define=TEST_ATTRIBUTION=true
// ============================================================

class CoalTap {
  CoalTap();

  AppsflyerSdk? _sdk;
  bool _lit = false;

  Map<String, dynamic>? _installPan;
  Map<String, dynamic>? _linkPan;
  Map<String, dynamic>? _warmPan;

  final Completer<Map<String, dynamic>> _installSeal =
      Completer<Map<String, dynamic>>();
  final Completer<Map<String, dynamic>> _linkSeal =
      Completer<Map<String, dynamic>>();
  final Completer<Map<String, dynamic>> _warmSeal =
      Completer<Map<String, dynamic>>();

  static const bool _testMode =
      bool.fromEnvironment('TEST_ATTRIBUTION', defaultValue: false);

  /// True when any of the three pans carries a populated
  /// attribution-relevant field (not just an organic-install stub).
  bool get hasAnyAttribution {
    const List<String> keys = <String>[
      'media_source',
      'campaign',
      'campaign_id',
      'pid',
      'af_sub1',
      'af_sub2',
      'af_sub3',
      'af_sub4',
      'af_sub5',
      'agency',
      'siteid',
      'af_adset',
      'af_c_id',
    ];
    bool full(Map<String, dynamic>? m) {
      if (m == null || m.isEmpty) return false;
      for (final String k in keys) {
        final dynamic v = m[k];
        if (v == null) continue;
        if (v is String && v.isEmpty) continue;
        return true;
      }
      return false;
    }

    return full(_installPan) || full(_linkPan) || full(_warmPan);
  }

  bool get hasInstallPan =>
      _installPan != null && _installPan!.isNotEmpty;

  /// True when a deep-link click carries a non-organic payload —
  /// used by the router to arm phase 2 without waiting for the
  /// install callback (pitfalls §11).
  bool get linkLooksPaid {
    final Map<String, dynamic>? d = _linkPan;
    if (d == null || d.isEmpty) return false;
    const List<String> paidKeys = <String>[
      'media_source',
      'shortlink',
      'c',
      'af_dp',
      'af_web_dp',
      'deep_link_value',
      'deep_link_sub1',
    ];
    for (final String k in paidKeys) {
      final dynamic v = d[k];
      if (v is String && v.isNotEmpty) return true;
    }
    return false;
  }

  /// Initialises the AppsFlyer SDK. Safe to call twice.
  Future<void> ignite() async {
    if (_lit) return;
    _lit = true;

    if (kDebugMode && _testMode) {
      final Map<String, dynamic> synthetic = <String, dynamic>{
        'af_status': 'Non-organic',
        'af_message': 'synthetic test attribution',
        'media_source': 'Test Source',
        'campaign': 'testcamp',
        'campaign_id': 'testcamp_id',
        'pid': 'Test Source',
        'af_sub1': 'testextra2',
        'af_sub2': 'testextra3',
        'af_sub3': 'testextra4',
        'af_sub4': 'testextra5',
        'af_sub5': 'testextra6',
        'agency': 'Test Agency',
        'is_first_launch': true,
        'install_time': DateTime.now().toUtc().toIso8601String(),
      };
      _installPan = synthetic;
      _closeInstall(synthetic);
      _closeLink();
      _closeWarm(const <String, dynamic>{});
      debugPrint('[CoalTap] TEST_ATTRIBUTION on — synthetic pan injected, '
          'AppsFlyer SDK not started');
      return;
    }

    final String devKey = ForgeDial.tapKey;
    if (kDebugMode) {
      debugPrint('[CoalTap] ignite — devKey.len=${devKey.length} '
          'bundle=${ForgeDial.packageId}');
    }
    if (devKey.isEmpty) {
      _closeInstall(const <String, dynamic>{});
      _closeLink();
      _closeWarm(const <String, dynamic>{});
      return;
    }

    final AppsFlyerOptions opts = AppsFlyerOptions(
      afDevKey: devKey,
      appId: ForgeDial.packageId,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
    );
    _sdk = AppsflyerSdk(opts);

    _sdk!.onInstallConversionData((dynamic raw) {
      final Map<String, dynamic> data = _flatten(raw);
      if (kDebugMode) {
        debugPrint('[CoalTap] onInstallConversionData: ${jsonEncode(data)}');
      }
      _installPan = data;

      final String status = data['af_status']?.toString() ?? '';
      if (status.toLowerCase() == 'organic') {
        // False-positive fix — verify via a direct GCD probe.
        Future<void>.delayed(
          Duration(seconds: ForgeDial.organicRecheckDelay),
          _reprobeGcd,
        );
      } else {
        _closeInstall(data);
      }
    });

    _sdk!.onAppOpenAttribution((dynamic raw) {
      final Map<String, dynamic> data = _flatten(raw);
      if (kDebugMode) {
        debugPrint('[CoalTap] onAppOpenAttribution: ${jsonEncode(data)}');
      }
      _warmPan = data;
      _closeWarm(data);
    });

    _sdk!.onDeepLinking((DeepLinkResult r) {
      final DeepLink? click = r.deepLink;
      final Map<String, dynamic> data =
          click != null ? _flatten(click.clickEvent) : <String, dynamic>{};
      if (kDebugMode) {
        debugPrint('[CoalTap] onDeepLinking status=${r.status} '
            'click=${jsonEncode(data)}');
      }
      _linkPan = data.isEmpty ? null : data;
      _closeLink();
    });

    try {
      final dynamic reply = await _sdk!.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
      if (kDebugMode) {
        debugPrint('[CoalTap] initSdk OK, af_id=${await uid() ?? "n/a"} '
            '(reply=$reply)');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[CoalTap] initSdk FAILED: $e — degrading to device-only');
      }
      _closeInstall(const <String, dynamic>{});
      _closeLink();
      _closeWarm(const <String, dynamic>{});
    }
  }

  Future<String?> uid() async {
    if (kDebugMode && _testMode) {
      return 'test-af-uid-${ForgeDial.packageId}';
    }
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> awaitInstall({int seconds = 30}) async {
    try {
      return await _installSeal.future.timeout(
        Duration(seconds: seconds),
        onTimeout: () {
          if (kDebugMode) {
            debugPrint('[CoalTap] awaitInstall TIMEOUT after ${seconds}s');
          }
          return const <String, dynamic>{};
        },
      );
    } catch (_) {
      return const <String, dynamic>{};
    }
  }

  Future<Map<String, dynamic>> awaitLink({int seconds = 8}) async {
    try {
      return await _linkSeal.future.timeout(
        Duration(seconds: seconds),
        onTimeout: () => const <String, dynamic>{},
      );
    } catch (_) {
      return const <String, dynamic>{};
    }
  }

  Future<Map<String, dynamic>> awaitWarm({int seconds = 30}) async {
    try {
      return await _warmSeal.future.timeout(
        Duration(seconds: seconds),
        onTimeout: () {
          if (kDebugMode) {
            debugPrint('[CoalTap] awaitWarm TIMEOUT after ${seconds}s');
          }
          return const <String, dynamic>{};
        },
      );
    } catch (_) {
      return const <String, dynamic>{};
    }
  }

  /// Direct-poll GCD every [intervalSeconds] up to [maxSeconds].
  /// Ends early only on a *real* attribution hit (non-organic
  /// status with a populated source). Organic responses are
  /// ignored (pitfalls §11 fix).
  Future<void> pollGcd({
    int maxSeconds = 90,
    int intervalSeconds = 4,
  }) async {
    if (ForgeDial.tapKey.isEmpty) return;
    if (_installSeal.isCompleted && hasInstallPan) {
      if (kDebugMode) {
        debugPrint('[CoalTap] pollGcd skip — install already sealed');
      }
      return;
    }

    final DateTime deadline =
        DateTime.now().add(Duration(seconds: maxSeconds));

    while (DateTime.now().isBefore(deadline)) {
      // Bail as soon as any parallel path (SDK callback, another
      // pollGcd) delivered install data — no reason to keep
      // hitting the server.
      if (_installSeal.isCompleted && hasInstallPan) {
        if (kDebugMode) {
          debugPrint('[CoalTap] pollGcd bail — sealed by another path');
        }
        return;
      }
      final Map<String, dynamic>? data = await _pullGcd();
      if (data != null) {
        final String? status = data['af_status']?.toString();
        final String? state = data['status']?.toString();
        final String? ms = data['media_source']?.toString();
        final String? camp = data['campaign']?.toString();
        final String? pid = data['pid']?.toString();
        final dynamic cached = data['iscache'];

        final bool paidLooking = status != null &&
            status.isNotEmpty &&
            status.toLowerCase() != 'organic' &&
            status.toLowerCase() != 'error';
        final bool sourced = (ms != null && ms.isNotEmpty) ||
            (camp != null && camp.isNotEmpty) ||
            (pid != null && pid.isNotEmpty);

        if (state != 'error' && paidLooking && sourced) {
          if (kDebugMode) {
            debugPrint('[CoalTap] pollGcd SEALED via server '
                '(af_status=$status media_source=$ms iscache=$cached)');
          }
          _installPan = data;
          _closeInstall(data);
          return;
        }
        if (kDebugMode) {
          debugPrint('[CoalTap] pollGcd not-ready '
              '(state=$state af_status=$status ms=$ms iscache=$cached), '
              'retry in ${intervalSeconds}s');
        }
      }
      await Future<void>.delayed(Duration(seconds: intervalSeconds));
    }
    if (kDebugMode) {
      debugPrint('[CoalTap] pollGcd deadline (${maxSeconds}s) '
          'without paid attribution');
    }
  }

  /// One-shot GCD verification triggered from the SDK's
  /// Organic callback (see `onInstallConversionData`). Redundant
  /// with the router's parallel `pollGcd` loop but kept as a
  /// belt-and-braces safety in case the router forgets to run
  /// the poll.
  ///
  /// Sealing rules:
  ///   • Real paid payload → overwrite `_installPan`, seal.
  ///   • Anything else (empty, organic, error) → DO NOT seal.
  ///     Otherwise the parallel `pollGcd` bails via
  ///     `_installSeal.isCompleted` and we lose the chance of a
  ///     late-arriving real payload.
  Future<void> _reprobeGcd() async {
    if (_installSeal.isCompleted) return;
    final Map<String, dynamic>? data = await _pullGcd();
    if (data == null || data.isEmpty) return;

    final String? status = data['af_status']?.toString();
    if (status == null ||
        status.isEmpty ||
        status.toLowerCase() == 'organic' ||
        status.toLowerCase() == 'error') {
      if (kDebugMode) {
        debugPrint('[CoalTap] organic-recheck: still $status — '
            'leave install open for pollGcd');
      }
      return;
    }

    if (kDebugMode) {
      debugPrint('[CoalTap] organic-recheck payload: ${jsonEncode(data)}');
    }
    _installPan = data;
    _closeInstall(data);
  }

  Future<Map<String, dynamic>?> _pullGcd() async {
    try {
      final String? af = await uid();
      if (af == null || af.isEmpty) return null;
      final String url = liftGcdUrl(ForgeDial.packageId, af);
      if (url.isEmpty) return null;

      if (kDebugMode) debugPrint('[CoalTap] GCD GET $url');
      final dynamic reply = await pitHttp
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));

      if (kDebugMode) {
        debugPrint('[CoalTap] GCD status=${reply.statusCode} '
            'body=${reply.body}');
      }
      if (reply.statusCode == 200) {
        final Map<String, dynamic> data =
            jsonDecode(reply.body) as Map<String, dynamic>;
        return data;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[CoalTap] GCD error: $e');
    }
    return null;
  }

  /// Normalises whatever the AppsFlyer plugin hands over into a
  /// flat `Map<String, dynamic>` of the attribution fields.
  ///
  /// The 6.x Flutter plugin wraps every callback payload in an
  /// envelope of the form:
  ///
  ///   `{"status": "success", "payload": { af_status, ... }}`
  ///   `{"status": "failure", "error":   "..."}`
  ///
  /// Failing to unwrap this envelope makes `af_status`,
  /// `media_source`, `campaign`, etc. sit at `raw["payload"]["…"]`
  /// while the router reads them from the top level — so
  /// `hasAnyAttribution` never fires, phase 2 sits forever, and
  /// the dispatcher POST body ships a nested `{status, payload}`
  /// blob the backend cannot parse.
  Map<String, dynamic> _flatten(dynamic raw) {
    Map<String, dynamic>? m;
    if (raw is Map) {
      m = raw.map<String, dynamic>((dynamic k, dynamic v) =>
          MapEntry<String, dynamic>(k.toString(), v));
    } else if (raw is String) {
      try {
        final dynamic decoded = jsonDecode(raw);
        if (decoded is Map) {
          m = decoded.map<String, dynamic>((dynamic k, dynamic v) =>
              MapEntry<String, dynamic>(k.toString(), v));
        }
      } catch (_) {}
    }
    if (m == null) return <String, dynamic>{};

    // Plugin envelope unwrap. Only trust `payload` when
    // `status` explicitly says success — a failure envelope
    // should degrade to an empty pan, not to the raw error text.
    if (m.containsKey('status') && m.containsKey('payload')) {
      final dynamic status = m['status'];
      final dynamic payload = m['payload'];
      if (status == 'success' && payload is Map) {
        return payload.map<String, dynamic>((dynamic k, dynamic v) =>
            MapEntry<String, dynamic>(k.toString(), v));
      }
      return <String, dynamic>{};
    }
    return m;
  }

  void _closeInstall(Map<String, dynamic> data) {
    if (_installSeal.isCompleted) return;
    _installSeal.complete(data);
  }

  void _closeLink() {
    if (_linkSeal.isCompleted) return;
    _linkSeal.complete(_linkPan ?? const <String, dynamic>{});
  }

  void _closeWarm(Map<String, dynamic> data) {
    if (_warmSeal.isCompleted) return;
    _warmSeal.complete(data);
  }

  /// Merges the three pans into the request body base per §2.
  /// First-write-wins from install → warm → link.
  Map<String, dynamic> mergedBody() {
    final Map<String, dynamic> out = <String, dynamic>{};
    void mergeInto(Map<String, dynamic>? src) {
      if (src == null) return;
      src.forEach((String k, dynamic v) {
        out.putIfAbsent(k, () => v);
      });
    }

    if (_installPan != null) out.addAll(_installPan!);
    mergeInto(_warmPan);
    mergeInto(_linkPan);
    return out;
  }
}
