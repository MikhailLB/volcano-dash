// ============================================================
// RUN PHASE — persisted routing verdict
// ============================================================
// Encoded to SharedPreferences by CoalVault. Three states:
//
//   • spark  — first launch (or storage wiped); the shell runs
//              the full attribution → gate pipeline.
//   • ember  — the shell has been granted a WebView portal by the
//              gate. Subsequent boots try the cached URL directly.
//   • ash    — the gate returned a valid HTTP body with ok:false.
//              TERMINAL state for the install lifetime — no further
//              gate calls are permitted. Reinstall is the only
//              reset. See android_gray_guide.md §"Config Request
//              Contract" §9.
// ============================================================

enum RunPhase {
  spark,
  ember,
  ash;

  static RunPhase decode(String? raw) {
    switch (raw) {
      case 'ember':
        return RunPhase.ember;
      case 'ash':
        return RunPhase.ash;
      default:
        return RunPhase.spark;
    }
  }

  String encode() => name;
}
