import 'package:flutter/material.dart';

import '../coal/coal_bell.dart';
import '../coal/coal_pulse.dart';
import '../coal/coal_tap.dart';
import '../coal/coal_vault.dart';
import '../coal/coal_wire.dart';
import '../theme.dart';
import 'anvil_beat.dart';

// ============================================================
// ANVIL ROOT — MaterialApp shell
// ============================================================
// Owns the singleton bridges, exposes a navigatorKey so background
// isolates + tap handlers can push routes independently of the
// current context, and hosts a shell-level fallback for
// `bell.onBeam` — the fallback stays armed even after PitWeb tears
// down its own handler (pitfalls §12).
// ============================================================

class AnvilRoot extends StatefulWidget {
  const AnvilRoot({
    super.key,
    required this.vault,
    required this.pulse,
    required this.tap,
    required this.wire,
    required this.bell,
  });

  final CoalVault vault;
  final CoalPulse pulse;
  final CoalTap tap;
  final CoalWire wire;
  final CoalBell bell;

  @override
  State<AnvilRoot> createState() => _AnvilRootState();
}

class _AnvilRootState extends State<AnvilRoot> {
  static final GlobalKey<NavigatorState> _navKey =
      GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    // Shell-level fallback: any push URL delivered while the shell
    // is NOT inside PitWeb (native game, offline screen, alert,
    // loading veil) still routes to the portal.
    widget.bell.onBeam ??= _forceOpenPortal;
  }

  void _forceOpenPortal(String url) {
    _navKey.currentState?.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => AnvilBeat(
          vault: widget.vault,
          pulse: widget.pulse,
          tap: widget.tap,
          wire: widget.wire,
          bell: widget.bell,
        ),
      ),
    );
    // Stash the URL for takePending() on next AnvilBeat init.
    widget.vault.stashPending(url);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Volcano Dash',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navKey,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: VDColors.deepBlack,
        colorScheme: ColorScheme.fromSeed(
          seedColor: VDColors.hotOrange,
          brightness: Brightness.dark,
          surface: VDColors.obsidian,
        ),
        fontFamily: 'Roboto',
      ),
      home: AnvilBeat(
        vault: widget.vault,
        pulse: widget.pulse,
        tap: widget.tap,
        wire: widget.wire,
        bell: widget.bell,
      ),
    );
  }
}
