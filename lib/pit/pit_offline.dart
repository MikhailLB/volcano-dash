import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../art/art_pack.dart';
import '../coal/coal_pulse.dart';
import 'pit_slug.dart';

// ============================================================
// PIT OFFLINE — no-internet screen
// ============================================================
// Full-bleed asset background (orientation-aware). One EmberSlug
// ("RETRY") anchored near the bottom.
//
// The retry button DOES NOT blindly push the next screen. It first
// asks the OS whether a carrier is attached (fast, DNS-free, ≤2 s
// timeout) and only navigates if the answer is yes. When the
// answer is no, the screen stays put and the button gives a short
// horizontal shake + haptic tick so the user sees the tap
// registered. This kills the "flash of previous screen" bug where
// tapping Retry with no Wi-Fi briefly showed the loading veil
// before falling back to nowifi.
//
// PitOffline owns its Navigator call via ITS own BuildContext.
// Legacy `onRetry` callbacks captured the caller's context and
// silently died after `pushReplacement`. Never bring that pattern
// back.
// ============================================================

class PitOffline extends StatefulWidget {
  /// Router-owned constructor — PitOffline probes carrier state,
  /// then calls `next` under its own Navigator once the probe
  /// passes.
  const PitOffline({
    super.key,
    required CoalPulse this.pulse,
    required WidgetBuilder this.next,
  }) : onRetry = null;

  /// Legacy plain-callback constructor. Retained for tests /
  /// standalone previews; does NOT probe connectivity.
  const PitOffline.callback({super.key, required VoidCallback this.onRetry})
      : pulse = null,
        next = null;

  final CoalPulse? pulse;
  final WidgetBuilder? next;
  final VoidCallback? onRetry;

  @override
  State<PitOffline> createState() => _PitOfflineState();
}

class _PitOfflineState extends State<PitOffline>
    with SingleTickerProviderStateMixin {
  bool _busy = false;
  late final AnimationController _shake;

  @override
  void initState() {
    super.initState();
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  Future<void> _onTap() async {
    if (_busy) return;
    setState(() => _busy = true);

    // Legacy callback path — no connectivity probe, just fire.
    if (widget.onRetry != null) {
      widget.onRetry!();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _busy = false);
      });
      return;
    }

    // Router path — probe the OS. `isCarrierUp` is capped at 2 s.
    final bool carrier = await widget.pulse!.isCarrierUp();
    if (!mounted) return;

    if (!carrier) {
      // Still offline — stay put, give the user a felt & seen tick.
      HapticFeedback.selectionClick();
      _shake.forward(from: 0);
      setState(() => _busy = false);
      return;
    }

    // Carrier is up — hand off to the next screen. The builder
    // captured its dependencies via closure, so it does not depend
    // on the caller's (soon-to-be-disposed) context.
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.next!),
    );
  }

  /// Damped sine shake: 4 oscillations over the animation window,
  /// peak amplitude 10 dp, decays to zero at t = 1.
  double _shakeOffset(double t) {
    if (t == 0) return 0;
    const double amplitude = 10;
    const double cycles = 4;
    final double angle = t * cycles * 2 * math.pi;
    return (1 - t) * amplitude * math.sin(angle);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: OrientationBuilder(
        builder: (BuildContext ctx, Orientation orient) {
          final Size size = MediaQuery.of(ctx).size;
          final bool portrait = orient == Orientation.portrait;
          final String asset = portrait
              ? ArtPack.offlinePortrait
              : ArtPack.offlineLandscape;

          final EdgeInsets viewPad = MediaQuery.of(ctx).viewPadding;
          final double buttonWidth = portrait
              ? size.width * 0.55
              : size.width * 0.28;
          final double buttonHeight = portrait ? 48 : 42;
          final double bottomInset =
              (portrait ? 56 : 30) + viewPad.bottom;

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
                child: Center(
                  child: AnimatedBuilder(
                    animation: _shake,
                    builder: (BuildContext _, Widget? child) {
                      return Transform.translate(
                        offset: Offset(_shakeOffset(_shake.value), 0),
                        child: child,
                      );
                    },
                    child: EmberSlug(
                      caption: 'RETRY',
                      width: buttonWidth,
                      height: buttonHeight,
                      onTap: _onTap,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
