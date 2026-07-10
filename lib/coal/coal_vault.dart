import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../mold/mold_phase.dart';

// ============================================================
// COAL VAULT — persistence layer (prefs + secure storage)
// ============================================================
// Plain flags live in SharedPreferences. Sensitive URLs (cached
// portal + one-shot cold-tap push URL) live in
// flutter_secure_storage so a `run-as … strings` dump doesn't
// reveal them.
//
// Key names are deliberately opaque so their intent is not obvious
// from a static inspection.
// ============================================================

class CoalVault {
  CoalVault({FlutterSecureStorage? sealed})
      : _sealed = sealed ?? const FlutterSecureStorage();

  static const String _kPhase = 'vd_phase_r1';
  static const String _kPortal = 'vd_pt_r1';
  static const String _kPortalTtl = 'vd_pt_ttl_r1';
  static const String _kAlertCk = 'vd_alrt_ck_r1';
  static const String _kAlertOk = 'vd_alrt_ok_r1';
  static const String _kAlertOsDown = 'vd_alrt_os_r1';
  static const String _kPending = 'vd_pdg_r1';

  late final SharedPreferences _prefs;
  final FlutterSecureStorage _sealed;

  Future<void> ignite() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ── Run phase ─────────────────────────────────────────────
  RunPhase readPhase() => RunPhase.decode(_prefs.getString(_kPhase));

  Future<void> writePhase(RunPhase phase) =>
      _prefs.setString(_kPhase, phase.encode());

  // ── Cached portal URL (secure) ────────────────────────────
  Future<String?> readPortal() => _sealed.read(key: _kPortal);

  Future<void> writePortal(String url) =>
      _sealed.write(key: _kPortal, value: url);

  int? readPortalTtl() => _prefs.getInt(_kPortalTtl);

  Future<void> writePortalTtl(int unixSeconds) =>
      _prefs.setInt(_kPortalTtl, unixSeconds);

  bool isPortalFresh() {
    final int? ttl = readPortalTtl();
    if (ttl == null) return false;
    return _nowSeconds() < ttl;
  }

  // ── Alert (notification permission) promo ────────────────
  bool isAlertGranted() => _prefs.getBool(_kAlertOk) ?? false;

  Future<void> writeAlertGranted(bool v) =>
      _prefs.setBool(_kAlertOk, v);

  bool isAlertOsBlocked() => _prefs.getBool(_kAlertOsDown) ?? false;

  Future<void> markAlertOsBlocked() =>
      _prefs.setBool(_kAlertOsDown, true);

  int? readAlertCooldown() => _prefs.getInt(_kAlertCk);

  Future<void> writeAlertCooldown(int unixSeconds) =>
      _prefs.setInt(_kAlertCk, unixSeconds);

  bool shouldOfferAlert() {
    if (isAlertGranted()) return false;
    if (isAlertOsBlocked()) return false;
    final int? until = readAlertCooldown();
    if (until == null) return true;
    return _nowSeconds() >= until;
  }

  // ── One-shot cold-tap push URL (secure, read+delete) ─────
  Future<void> stashPending(String? url) async {
    if (url == null) {
      await _sealed.delete(key: _kPending);
    } else {
      await _sealed.write(key: _kPending, value: url);
    }
  }

  Future<String?> takePending() async {
    final String? url = await _sealed.read(key: _kPending);
    if (url != null) await _sealed.delete(key: _kPending);
    return url;
  }

  static int _nowSeconds() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
