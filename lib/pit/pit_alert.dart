import 'package:flutter/material.dart';

import '../art/art_pack.dart';
import '../coal/coal_bell.dart';
import '../coal/coal_pulse.dart';
import '../coal/coal_vault.dart';
import '../forge/forge_dial.dart';
import 'pit_slug.dart';
import 'pit_web.dart';

// ============================================================
// PIT ALERT — push permission promo
// ============================================================
// This screen OWNS the navigation to PitWeb. Earlier revisions
// took `onAccept` / `onSkip` closures from the parent router;
// after the router `pushReplacement`s to PitAlert, the router
// state is disposed and any `mounted` guard inside those
// closures short-circuits → the user tapped Accept/Skip and
// nothing happened.
//
// LAYOUT: buttons anchored to the BOTTOM (not padded from top)
// so a `viewPadding.bottom` inset never overflows the viewport.
// ============================================================

class PitAlert extends StatefulWidget {
  const PitAlert({
    super.key,
    required this.vault,
    required this.pulse,
    required this.bell,
    required this.portalUrl,
  });

  final CoalVault vault;
  final CoalPulse pulse;
  final CoalBell bell;
  final String portalUrl;

  @override
  State<PitAlert> createState() => _PitAlertState();
}

class _PitAlertState extends State<PitAlert> {
  bool _tapped = false;

  Future<void> _onAccept() async {
    if (_tapped) return;
    _tapped = true;
    // Fire OS dialog and persist the result; CoalBell writes both
    // `alertGranted` and (on hard-deny) the `alertOsBlocked` flag.
    await widget.bell.askPermission();
    if (!mounted) return;
    _openPortal();
  }

  Future<void> _onSkip() async {
    if (_tapped) return;
    _tapped = true;
    final int until = DateTime.now().millisecondsSinceEpoch ~/ 1000 +
        ForgeDial.alertCooldownSeconds;
    await widget.vault.writeAlertCooldown(until);
    if (!mounted) return;
    _openPortal();
  }

  void _openPortal() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PitWeb(
          startUrl: widget.portalUrl,
          vault: widget.vault,
          pulse: widget.pulse,
          bell: widget.bell,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: OrientationBuilder(
        builder: (BuildContext ctx, Orientation orient) {
          final Size size = MediaQuery.of(ctx).size;
          final EdgeInsets viewPad = MediaQuery.of(ctx).viewPadding;
          final bool portrait = orient == Orientation.portrait;
          final String asset = portrait
              ? ArtPack.alertPortrait
              : ArtPack.alertLandscape;

          final double buttonWidth = portrait
              ? size.width * 0.62
              : size.width * 0.32;
          final double buttonHeight = portrait ? 48 : 42;
          final double gap = portrait ? 10 : 8;
          final double bottomInset = (portrait ? 32 : 18) + viewPad.bottom;

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(
                asset,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    Container(color: const Color(0xFF120400)),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: bottomInset,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    EmberSlug(
                      caption: 'ACCEPT',
                      width: buttonWidth,
                      height: buttonHeight,
                      onTap: _onAccept,
                    ),
                    SizedBox(height: gap),
                    SmokeSlug(
                      caption: 'SKIP',
                      width: buttonWidth,
                      height: buttonHeight,
                      onTap: _onSkip,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
