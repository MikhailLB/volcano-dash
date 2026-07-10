import '../cipher/cipher_mint.dart';

// ============================================================
// FORGE SEAL — minted secrets (endpoints + credentials)
// ============================================================
// Six byte arrays produced by `dart run tool/mint_press.dart` under
// the signet declared in `cipher/cipher_mint.dart`. Plaintext must
// never appear as a literal in this file.
//
// If any plaintext credential changes:
//   1. Edit `tool/mint_press.dart`, run it.
//   2. Paste all six arrays below.
// If the signet or paceLen changes in cipher_mint.dart, EVERY array
// must be regenerated in one pass or decoding produces gibberish
// and the shell falls back to native forever.
// ============================================================

// wireHatch  <=  "https://volcanodaash.com/config.php"
const List<int> _wireHatch = <int>[
  188, 241, 157, 169, 87, 215, 194, 86, 163, 154, 85, 94, 42, 46, 136,
  125, 210, 53, 138, 128, 145, 26, 244, 165, 154, 218, 174, 39, 213,
  149, 105, 163, 238, 7, 80
];

// gcdBase  <=  "https://gcdsdk.appsflyer.com/install_data/v4.0/"
const List<int> _gcdBase = <int>[
  188, 241, 157, 169, 87, 215, 194, 86, 178, 150, 93, 78, 47, 43, 201,
  120, 195, 36, 138, 142, 211, 0, 254, 186, 155, 218, 174, 36, 156,
  149, 96, 254, 234, 14, 76, 42, 35, 155, 97, 126, 229, 17, 102, 210,
  182, 208, 210
];

// chromeVer  <=  "149.0.7827.163"
const List<int> _chromeVer = <int>[
  229, 177, 208, 247, 20, 195, 218, 65, 231, 194, 23, 12, 125, 115
];

// webkitVer  <=  "537.36"
const List<int> _webkitVer = <int>[225, 182, 222, 247, 23, 219];

// tapKey  <=  AppsFlyer Dev Key (22 chars)
const List<int> _tapKey = <int>[
  135, 227, 138, 180, 22, 137, 137, 55, 160, 132, 64, 86, 44, 115, 176,
  90, 228, 97, 178, 164, 212, 28
];

// bellProject  <=  Firebase project number
const List<int> _bellProject = <int>[
  227, 176, 218, 232, 16, 216, 220, 78, 229, 198, 0, 14
];

/// Full POST URL for the config gate.
String liftWireHatch() => pluck(_wireHatch);

/// AppsFlyer Dev Key.
String liftTapKey() => pluck(_tapKey);

/// Firebase Cloud Messaging project number.
String liftBellProject() => pluck(_bellProject);

/// Chrome major-version fragment for the forged User-Agent.
String liftChromeVer() => pluck(_chromeVer);

/// WebKit fragment paired with Chrome in the forged UA.
String liftWebkitVer() => pluck(_webkitVer);

/// Assembles the direct GCD (Get Conversion Data) probe URL for a
/// given app + device pair. Returns "" if the base is not yet packed
/// — callers must treat empty as "no direct-probe available".
String liftGcdUrl(String bundleId, String deviceId) {
  final String base = pluck(_gcdBase);
  if (base.isEmpty) return '';
  return '$base$bundleId?devkey=${liftTapKey()}&device_id=$deviceId';
}
