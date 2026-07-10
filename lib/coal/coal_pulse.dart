import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

// ============================================================
// COAL PULSE — connectivity + DNS reachability
// ============================================================
// `isLive()` combines platform connectivity state with a real DNS
// resolve. Captive networks and hotel Wi-Fi that show "connected"
// without upstream get treated as offline.
//
// VPN is whitelisted as a real carrier (pitfalls §3). Bluetooth
// and `other` also count — the shell must not force No-Internet
// on a real (albeit unusual) link.
//
// DNS timeout is 7 s (pitfalls §3) — long enough for slow cell
// handoffs, short enough to move the pipeline forward.
//
// A raw ConnectivityResult stream is exposed for the WebView to
// react to disconnects; consumers MUST debounce ≥700 ms to swallow
// the [none] burst emitted during VPN handovers.
// ============================================================

class CoalPulse {
  CoalPulse({Connectivity? plugin})
      : _plugin = plugin ?? Connectivity();

  final Connectivity _plugin;
  static const Duration _dnsWait = Duration(seconds: 7);
  static const String _probeHost = 'cloudflare.com';

  // VPN + everything else non-`none` counts as a live carrier.
  static const Set<ConnectivityResult> _liveCarriers = <ConnectivityResult>{
    ConnectivityResult.wifi,
    ConnectivityResult.mobile,
    ConnectivityResult.ethernet,
    ConnectivityResult.vpn,
    ConnectivityResult.bluetooth,
    ConnectivityResult.other,
  };

  Future<bool> isLive() async {
    if (!await isCarrierUp()) return false;
    try {
      final List<InternetAddress> hit = await InternetAddress
          .lookup(_probeHost)
          .timeout(_dnsWait);
      return hit.isNotEmpty && hit.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Fast, DNS-free carrier query. Only asks the platform whether
  /// SOME network transport is attached (Wi-Fi/mobile/ethernet/VPN
  /// /bluetooth/other). Used by the flow router as an instant gate
  /// before firing any network-dependent work (Firebase, AppsFlyer,
  /// gate POST) — the caller can bail to the offline screen without
  /// waiting on a 7 s DNS probe when the OS already knows the
  /// carrier is down.
  Future<bool> isCarrierUp() async {
    try {
      final List<ConnectivityResult> states = await _plugin
          .checkConnectivity()
          .timeout(const Duration(seconds: 2));
      return states.any(_liveCarriers.contains);
    } catch (_) {
      // Platform channel timing out is itself a strong offline signal.
      return false;
    }
  }

  Stream<List<ConnectivityResult>> get changes =>
      _plugin.onConnectivityChanged;
}
