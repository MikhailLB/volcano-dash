import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../forge/forge_dial.dart';
import '../forge/forge_seal.dart';

// ============================================================
// COAL HUSK — HTTP client wearing a real-device User-Agent
// ============================================================
// The forged UA is applied to BOTH the gate POST client and the
// WebView (setUserAgent). Chrome / WebKit version fragments come
// from the mint (see forge_seal) so their plaintext never lands
// in the binary.
//
// GAME THEME CATEGORY: slot (appid/appname suffix REQUIRED)
// Per .cursor/rules/gray_user_agent.mdc, slot themes must append
// `appid/<packageId> appname/<AppName>` after Mobile Safari/… —
// Volcano Dash is a smelting slot skin, so the suffix is present.
// If the theme is ever reclassified as a crash game, drop the
// suffix and ship a fresh build (partner backends cache the value
// per install).
// ============================================================

class CoalHusk extends http.BaseClient {
  CoalHusk({http.Client? delegate})
      : _delegate = delegate ?? http.Client();

  final http.Client _delegate;
  String _ua = 'Mozilla/5.0';

  String get userAgent => _ua;

  /// Reads device info and assembles the UA. MUST be called once in
  /// `main()` before any bridge that issues an outbound request.
  Future<void> ignite() async {
    final String chrome = _or(liftChromeVer(), '149.0.0.0');
    final String webkit = _or(liftWebkitVer(), '537.36');

    String core;
    try {
      final DeviceInfoPlugin probe = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final AndroidDeviceInfo a = await probe.androidInfo;
        final String tag = a.display.isNotEmpty ? a.display : a.id;
        core = 'Mozilla/5.0 (Linux; Android ${a.version.release}; '
            '${a.brand} ${a.model} Build/$tag) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Chrome/$chrome Mobile Safari/$webkit';
      } else if (Platform.isIOS) {
        final IosDeviceInfo i = await probe.iosInfo;
        final String os = i.systemVersion.replaceAll('.', '_');
        core = 'Mozilla/5.0 (iPhone; CPU iPhone OS $os like Mac OS X) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Version/${i.systemVersion} Mobile/15E148 Safari/$webkit';
      } else {
        core = 'Mozilla/5.0 (Linux; Android 14; Pixel 8 Build/UP1A) '
            'AppleWebKit/$webkit (KHTML, like Gecko) '
            'Chrome/$chrome Mobile Safari/$webkit';
      }
    } catch (_) {
      core = 'Mozilla/5.0 (Linux; Android 14; Pixel 8 Build/UP1A) '
          'AppleWebKit/$webkit (KHTML, like Gecko) '
          'Chrome/$chrome Mobile Safari/$webkit';
    }

    // Slot-theme identity suffix, per .cursor/rules/gray_user_agent.mdc.
    _ua = '$core appid/${ForgeDial.packageId} appname/${ForgeDial.slotToken}';
  }

  static String _or(String v, String fb) => v.isNotEmpty ? v : fb;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => _ua);
    return _delegate.send(request);
  }

  @override
  void close() => _delegate.close();
}

/// Shared outbound client — gate POST, GCD probe, notification
/// image fetch all route through this instance. WebView receives
/// the identical UA via `WebViewController.setUserAgent`.
final CoalHusk pitHttp = CoalHusk();
