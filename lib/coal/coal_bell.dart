import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'coal_husk.dart';
import 'coal_vault.dart';

// ============================================================
// COAL BELL — Firebase Messaging + local notifications
// ============================================================
// Cold-start taps (app was killed) persist the URL into the vault
// so the flow router opens it on next boot. Warm taps
// (background/foreground) deliver the URL live through [onBeam]
// without persisting — push URLs are one-shot.
//
// Android notification channel id below MUST match the manifest
// meta-data `default_notification_channel_id`.
//
// [FINGERPRINT] Rename BOTH kChannelId + kChannelName per project.
// The channel id ends up in device prefs — reused values cluster
// apps across submissions.
// ============================================================

const String kChannelId = 'voldash_coal_chime';
const String kChannelName = 'Volcano Dash Updates';
const String _smallIcon = '@drawable/ic_notification';

@pragma('vm:entry-point')
Future<void> _skyHandler(RemoteMessage message) async {
  // Background messages are rendered by the OS; the tap is
  // processed on resume (warm) or boot (cold).
}

class CoalBell {
  CoalBell(this._vault);

  final CoalVault _vault;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _fm;
  String? _token;
  bool _ready = false;

  /// Live push URL delivery (warm tap or foreground message with
  /// a url payload) — loaded straight into the WebView.
  void Function(String url)? onBeam;

  /// Fires when FCM rotates the token — flow router uses this to
  /// re-POST the gate with the fresh token.
  void Function(String token)? onTokenRotated;

  String? get token => _token;

  Future<void> ignite() async {
    if (_ready) return;
    try {
      // Every FCM/Firebase call below is wrapped in an explicit
      // timeout. Without network, `getToken()` and
      // `getInitialMessage()` block for a very long time on some
      // devices and freeze the flow router (which awaits ignite()
      // before doing anything else). Each guard falls through as if
      // Firebase were unavailable — the shell must continue.
      if (Firebase.apps.isEmpty) {
        await Firebase
            .initializeApp()
            .timeout(const Duration(seconds: 6));
      }
      _fm = FirebaseMessaging.instance;
      FirebaseMessaging.onBackgroundMessage(_skyHandler);

      await _installLocal();

      try {
        _token = await _fm!.getToken().timeout(const Duration(seconds: 6));
      } catch (_) {
        _token = null;
      }
      _fm!.onTokenRefresh.listen((String t) {
        _token = t;
        onTokenRotated?.call(t);
      });

      FirebaseMessaging.onMessage.listen(_onForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_onWarmTap);

      try {
        final RemoteMessage? initial = await _fm!
            .getInitialMessage()
            .timeout(const Duration(seconds: 4));
        if (initial != null) await _onColdTap(initial);
      } catch (_) {
        // Initial message unavailable — normal on cold offline start.
      }

      _ready = true;
    } catch (_) {
      // Firebase not configured, Play Services absent, or offline —
      // the bell stays dormant; the shell must continue.
    }
  }

  Future<void> _installLocal() async {
    await _local.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings(_smallIcon),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (NotificationResponse r) {
        final String? payload = r.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final Map<String, dynamic> data =
              jsonDecode(payload) as Map<String, dynamic>;
          final String? url = _pickBeamUrl(data);
          if (url != null && url.isNotEmpty) onBeam?.call(url);
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? and =
          _local.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await and?.createNotificationChannel(
        const AndroidNotificationChannel(
          kChannelId,
          kChannelName,
          description: 'Live updates from Volcano Dash',
          importance: Importance.high,
        ),
      );
    }
  }

  /// Requests OS permission; stores the OS-denied flag so the
  /// promo screen never loops (AdventureRoad pitfalls TZ §"Push
  /// permission screen").
  Future<bool> askPermission() async {
    if (_fm == null) return false;
    final NotificationSettings settings = await _fm!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final AuthorizationStatus status = settings.authorizationStatus;
    final bool granted = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;

    await _vault.writeAlertGranted(granted);
    if (status == AuthorizationStatus.denied) {
      await _vault.markAlertOsBlocked();
    }
    return granted;
  }

  void _onForeground(RemoteMessage message) async {
    final RemoteNotification? n = message.notification;
    if (n == null || !Platform.isAndroid) return;

    AndroidNotificationDetails? details;
    final String? imageUrl = n.android?.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final Uint8List? bytes = await _pullImage(imageUrl);
      if (bytes != null) {
        details = AndroidNotificationDetails(
          kChannelId,
          kChannelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _smallIcon,
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(bytes),
            largeIcon:
                const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          ),
        );
      }
    }

    details ??= const AndroidNotificationDetails(
      kChannelId,
      kChannelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: _smallIcon,
    );

    await _local.show(
      n.hashCode,
      n.title,
      n.body,
      NotificationDetails(android: details),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }

  Future<void> _onColdTap(RemoteMessage message) async {
    final String? url = _pickBeamUrl(message.data);
    if (url != null && url.isNotEmpty) {
      await _vault.stashPending(url);
    }
  }

  void _onWarmTap(RemoteMessage message) {
    final String? url = _pickBeamUrl(message.data);
    if (url != null && url.isNotEmpty) onBeam?.call(url);
  }

  /// Multi-key URL sanitiser (pitfalls §12). Payloads carry the
  /// push URL under any of several possible keys — try all, reject
  /// anything that isn't http/https with an authority (so an
  /// AppsFlyer test placeholder like `deep_link_test` does NOT
  /// crash the WebView).
  String? _pickBeamUrl(Map<String, dynamic> data) {
    const List<String> keys = <String>[
      'url',
      'link',
      'landing_page',
      'deep_link_value',
      'af_dp',
      'af_web_dp',
    ];
    for (final String k in keys) {
      final dynamic v = data[k];
      if (v is! String) continue;
      final Uri? u = Uri.tryParse(v);
      if (u == null) continue;
      if (u.scheme != 'http' && u.scheme != 'https') continue;
      if (u.authority.isEmpty) continue;
      return v;
    }
    return null;
  }

  Future<Uint8List?> _pullImage(String url) async {
    try {
      final dynamic res = await pitHttp
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return res.bodyBytes as Uint8List;
    } catch (_) {}
    return null;
  }
}
