import 'dart:typed_data';

// ============================================================
// CIPHER MINT — keystream string hider
// ============================================================
// Sensitive strings (config endpoint, AppsFlyer dev key, Firebase
// project number, User-Agent fragments) live as encoded byte lists
// in the shipped binary — plaintext must NEVER appear as a literal.
//
// Scheme (Mulberry32 PRNG, project-unique):
//   1. Seed phrase feeds a DJB2 32-bit hash.
//   2. That hash seeds Mulberry32 which emits [_paceLen] bytes as
//      the keystream. Mulberry32 is deliberately different from the
//      LCG / xorshift32 families other gray-flow variants used —
//      the compiled instruction sequence differs across projects
//      even when the plaintext values happen to overlap.
//   3. Each output byte = plaintext ^ pace[i % len] ^ ((i*5 + 11) & 0xFF).
//      The positional XOR breaks byte repeats: identical plaintext
//      bytes encode differently at different offsets.
//
// The transform is symmetric — the same routine encodes (see
// `tool/mint_press.dart`) and decodes (here).
//
// ─────────────────────────────────────────────────────────────
// [FINGERPRINT] Per-project uniqueness — mandatory
// ─────────────────────────────────────────────────────────────
// Every new project MUST change BOTH:
//
//   a) `_forgeSignet` — a fresh 8–20 char opaque ASCII token
//      unrelated to the project theme. Prefer random-looking
//      mixed-case + digits + punctuation (e.g. `Kx7#pQ2!L9jVn`).
//      Do NOT reuse a signet from a prior project, even if the
//      plaintext values change — the byte arrays would still be
//      byte-different, but keeping a fresh signet also perturbs
//      the Mulberry32 output stream.
//
//   b) `_paceLen` — vary between 16 and 48. Different from every
//      prior project's cycle length. Changes the keystream period.
//
// After changing either value:
//   1. Re-run `dart run tool/mint_press.dart` (uses the same
//      signet + length from this file — keep them in sync).
//   2. Paste the printed arrays into `lib/forge/forge_seal.dart`.
//   3. Old arrays no longer decode — delete stale ones.
// ============================================================

// [FINGERPRINT] Fresh opaque token for this project only.
const String _forgeSignet = 'Kx7#pQ2!L9jVn';

// [FINGERPRINT] Fresh keystream cycle length (16–48). 33 for this project.
const int _paceLen = 33;

Uint8List _spinPace() {
  // DJB2 hash of the signet.
  int hash = 5381;
  for (final int c in _forgeSignet.codeUnits) {
    hash = ((hash << 5) + hash + c) & 0xFFFFFFFF;
  }
  // Mulberry32 emits one 32-bit sample per iteration; take the low byte.
  int state = hash == 0 ? 0xB5297A4D : hash;
  final Uint8List pace = Uint8List(_paceLen);
  for (int i = 0; i < _paceLen; i++) {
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

final Uint8List _pace = _spinPace();

/// Symmetric decode. Empty in → empty out — the shell can degrade
/// safely when arrays have not been packed yet (fresh checkout).
String pluck(List<int> minted) {
  if (minted.isEmpty) return '';
  final Uint8List out = Uint8List(minted.length);
  for (int i = 0; i < minted.length; i++) {
    out[i] = (minted[i] ^ _pace[i % _paceLen] ^ ((i * 5 + 11) & 0xFF)) & 0xFF;
  }
  return String.fromCharCodes(out);
}
