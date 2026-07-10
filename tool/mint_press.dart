// ignore_for_file: avoid_print
// ============================================================
// MINT PRESS — packs plaintext secrets into minted byte arrays
// ============================================================
// Mirrors `lib/cipher/cipher_mint.dart` (DJB2 seed → Mulberry32
// keystream → positional XOR). Run whenever the plaintext table
// below changes:
//
//   dart run tool/mint_press.dart
//
// then paste the printed arrays into `lib/forge/forge_seal.dart`.
//
// ⚠️ Always via `dart run` — native 64-bit ints. Do NOT port to
// PowerShell (32-bit overflow corrupts bytes).
//
// Keep `forgeSignet` + `paceLen` IDENTICAL to the constants in
// cipher_mint.dart or decoded strings become gibberish and the
// shell degrades to the native game path forever.
// ============================================================

const String forgeSignet = 'Kx7#pQ2!L9jVn';
const int paceLen = 33;

List<int> spinPace() {
  int hash = 5381;
  for (final int c in forgeSignet.codeUnits) {
    hash = ((hash << 5) + hash + c) & 0xFFFFFFFF;
  }
  int state = hash == 0 ? 0xB5297A4D : hash;
  final List<int> pace = List<int>.filled(paceLen, 0);
  for (int i = 0; i < paceLen; i++) {
    state = (state + 0x6D2B79F5) & 0xFFFFFFFF;
    int t = state;
    t = (t ^ (t >> 15)) & 0xFFFFFFFF;
    t = (t * (t | 1)) & 0xFFFFFFFF;
    t = (t ^ (t + ((t ^ (t >> 7)) * (t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF;
    t = (t ^ (t >> 14)) & 0xFFFFFFFF;
    pace[i] = t & 0xFF;
  }
  return pace;
}

final List<int> pace = spinPace();

List<int> mint(String plain) {
  final List<int> raw = plain.codeUnits;
  final List<int> out = List<int>.filled(raw.length, 0);
  for (int i = 0; i < raw.length; i++) {
    out[i] = (raw[i] ^ pace[i % paceLen] ^ ((i * 5 + 11) & 0xFF)) & 0xFF;
  }
  return out;
}

void emit(String label, String plain) {
  if (plain.isEmpty) {
    print('// $label — (empty, awaiting manager credentials)');
    print('const List<int> _$label = <int>[];\n');
    return;
  }
  final List<int> minted = mint(plain);
  print('// $label  <=  "$plain"');
  print('const List<int> _$label = <int>[${minted.join(', ')}];\n');
}

void main() {
  const String wireHatch = 'https://volcanodaash.com/config.php';
  const String gcdBase = 'https://gcdsdk.appsflyer.com/install_data/v4.0/';
  // Chrome major 149, unique build/patch per project (7500–7900 / 10–250).
  const String chromeVer = '149.0.7827.163';
  const String webkitVer = '537.36';
  const String tapKey = 'Sfcm2ddNuqykg3WCW5KLke';
  const String bellProject = '753145170393';

  print('=== Volcano Dash — mint_press output ===\n');
  emit('wireHatch', wireHatch);
  emit('gcdBase', gcdBase);
  emit('chromeVer', chromeVer);
  emit('webkitVer', webkitVer);
  emit('tapKey', tapKey);
  emit('bellProject', bellProject);
}
