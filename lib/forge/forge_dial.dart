import 'forge_pact.dart';
import 'forge_seal.dart';

// ============================================================
// FORGE DIAL — shell-wide constant lookup
// ============================================================
// Identity fields are plain literals (already public in the store
// listing). Endpoints and credentials resolve lazily through the
// mint cipher so the plaintext never lands in the compiled binary.
//
// [FINGERPRINT] Every field in the Identity block MUST differ
// across projects. Reused packageId / marketId / displayName are
// the primary cross-app clustering signals for store scanners.
// ============================================================

class ForgeDial {
  ForgeDial._();

  // ── Identity ─────────────────────────────────────────────
  static const String packageId = 'com.voldash.volcanodash';
  static const String marketId = 'com.voldash.volcanodash';
  static const String displayName = 'Volcano Dash';

  /// PascalCase, no spaces. Injected into the User-Agent suffix
  /// (slot category) alongside packageId. See coal_husk.dart.
  static const String slotToken = 'VolcanoDash';

  // ── Minted endpoints + credentials ──────────────────────
  static String get wireHatch => liftWireHatch();
  static String get tapKey => liftTapKey();
  static String get bellProject => liftBellProject();

  // ── Public links ─────────────────────────────────────────
  static const String siteUrl = kSiteHome;
  static const String privacyUrl = kPrivacyDoc;
  static const String supportUrl = kSupportDoc;

  // ── Timing knobs ─────────────────────────────────────────
  /// Re-offer the push-invite this many seconds after Skip.
  /// TZ hard rule: 3 days. Do not lower without approval.
  static const int alertCooldownSeconds = 3 * 24 * 60 * 60;

  /// Wait window before the organic-retry GCD probe fires after
  /// the SDK reports af_status=Organic on install.
  static const int organicRecheckDelay = 5;
}
