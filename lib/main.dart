import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'anvil/anvil_root.dart';
import 'coal/coal_bell.dart';
import 'coal/coal_husk.dart';
import 'coal/coal_pulse.dart';
import 'coal/coal_tap.dart';
import 'coal/coal_vault.dart';
import 'coal/coal_wire.dart';
import 'models/game_state.dart';

// ============================================================
// MAIN — Gray-flow bootstrap
// ============================================================
// Bring-up order (each step must finish before the next; the
// shell breaks unexpectedly otherwise):
//
//   1. WidgetsFlutterBinding.ensureInitialized()
//   2. System UI (edge-to-edge, immersive-ready)
//   3. Firebase core + App Check
//   4. UA forge (CoalHusk) — MUST run before any HTTP call so the
//      first GCD probe / gate POST already carries the forged UA
//   5. CoalVault (SharedPreferences + secure storage)
//   6. White-part GameState (native game requires this preloaded)
//   7. Build bridges (CoalPulse, CoalTap, CoalWire, CoalBell)
//   8. runApp(AnvilRoot)
//
// The bell (Firebase Messaging) ignites lazily inside AnvilBeat so
// a Firebase-less debug build still opens the loading screen.
// ============================================================

final GameState gameState = GameState();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0B0511),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Firebase Core — safe if google-services.json is present. On
  // failure (Play Services missing, dev build) the bell degrades
  // gracefully; the shell still runs.
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    await FirebaseAppCheck.instance.activate(
      androidProvider: kDebugMode
          ? AndroidProvider.debug
          : AndroidProvider.playIntegrity,
    );
  } catch (_) {}

  await pitHttp.ignite();
  final CoalVault vault = CoalVault();
  await vault.ignite();

  await gameState.load();

  final CoalPulse pulse = CoalPulse();
  final CoalTap tap = CoalTap();
  final CoalWire wire = CoalWire(vault);
  final CoalBell bell = CoalBell(vault);

  runApp(AnvilRoot(
    vault: vault,
    pulse: pulse,
    tap: tap,
    wire: wire,
    bell: bell,
  ));
}
