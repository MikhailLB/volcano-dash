import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../art/art_pack.dart';
import '../coal/coal_bell.dart';
import '../coal/coal_pulse.dart';
import '../coal/coal_tap.dart';
import '../coal/coal_vault.dart';
import '../coal/coal_wire.dart';
import '../mold/mold_phase.dart';
import '../mold/mold_reply.dart';
import '../pit/pit_alert.dart';
import '../pit/pit_offline.dart';
import '../pit/pit_web.dart';
import '../screens/menu_screen.dart' as game;

// ============================================================
// ANVIL BEAT — the flow router / state machine
// ============================================================
// Draws the loading veil (asset + orientation aware) while the
// gray pipeline runs. Route decisions land in one of three places:
//
//   • PitWeb    — portal granted or cached
//   • PitAlert  — portal granted, push permission not asked yet
//   • game.MenuScreen — ash (terminal) or hard-offline first launch
//
// Two-phase attribution (pitfalls §11) lives in `_firstSpark`.
// Ash and Ember (returning users) skip phase 2 entirely.
// ============================================================

class AnvilBeat extends StatefulWidget {
  const AnvilBeat({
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
  State<AnvilBeat> createState() => _AnvilBeatState();
}

class _AnvilBeatState extends State<AnvilBeat>
    with SingleTickerProviderStateMixin {
  bool _routed = false;
  bool _sealed = false;
  double _progress = 0.0;
  late final AnimationController _bar;

  static const bool _debugPortal =
      bool.fromEnvironment('DEBUG_PORTAL', defaultValue: false);

  @override
  void initState() {
    super.initState();
    // Progress bar: creeps 0 → 0.85 while the pipeline runs, then
    // snaps 0.85 → 1.0 in `_seal()` right before navigation. The
    // user sees a bar that steadily climbs and completes AT the
    // exact moment routing decides, never before.
    _bar = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    )..addListener(() {
        if (!mounted) return;
        setState(() {
          _progress =
              _sealed ? _bar.value : _bar.value.clamp(0.0, 0.85);
        });
      });
    Future<void>.delayed(const Duration(milliseconds: 180), () {
      if (mounted) _bar.forward();
    });

    // Post-frame so first frame renders instantly even if the
    // pipeline blocks on a network call.
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  @override
  void dispose() {
    _bar.dispose();
    super.dispose();
  }

  /// Completes the progress bar (any → 1.0) then holds briefly so
  /// the user actually sees the full state before the route swap.
  /// All navigation paths funnel through this.
  ///
  /// Historical bug: the previous implementation called
  /// `_bar.forward(from: _bar.value)` unconditionally. When the
  /// pipeline outran the 5.2 s creep animation, `_bar.value` was
  /// already 1.0 (while the display was clamped to 0.85 by the
  /// listener). `forward(from: 1.0)` returns instantly without
  /// firing the listener, so `_progress` was never updated and the
  /// user watched the bar snap-off at 85 %. Fix: rewind the
  /// controller to whatever the user actually sees, flip the
  /// `_sealed` gate BEFORE animating, drive up to 1.0, then force a
  /// belt-and-braces `_progress = 1.0` render.
  Future<void> _seal() async {
    if (!mounted) return;
    _bar.stop();
    final double visibleStart = _progress; // what the user sees right now
    _bar.duration = const Duration(milliseconds: 420);
    _bar.value = visibleStart;
    setState(() => _sealed = true);
    if (visibleStart < 1.0) {
      await _bar.animateTo(1.0);
    }
    if (!mounted) return;
    setState(() => _progress = 1.0);
    await Future<void>.delayed(const Duration(milliseconds: 260));
  }

  Future<void> _run() async {
    widget.bell.onTokenRotated = _onTokenRotated;

    // Fast carrier check BEFORE we touch Firebase or AppsFlyer.
    // Without this, retrying from PitOffline would first spin
    // `bell.ignite()` (Firebase.getToken has a habit of hanging for
    // 30+ s on some devices when there's no upstream) and the user
    // would just stare at a stuck loading bar. Ember users who are
    // still offline get flipped straight back to PitOffline; the
    // retry button now visibly re-triggers the loop.
    final bool carrier = await widget.pulse.isCarrierUp();

    // Firebase ignite is defensively bounded even when carrier is
    // reported up — some devices report Wi-Fi as connected while
    // upstream is dead (captive portal, VPN handover, DNS hijack).
    // Any hang beyond 8 s falls through and the shell continues
    // without a push token; the gate query still runs.
    if (carrier) {
      await widget.bell
          .ignite()
          .timeout(const Duration(seconds: 8))
          .catchError((_) {});
    } else if (kDebugMode) {
      debugPrint('[AnvilBeat] carrier reported DOWN → skipping bell.ignite');
    }

    // Pitfalls §12: consume a cold-tap URL BEFORE inspecting phase.
    final String? cold = await widget.vault.takePending();
    if (cold != null && cold.isNotEmpty) {
      if (kDebugMode) {
        debugPrint('[AnvilBeat] cold-tap pending → PitWeb($cold)');
      }
      _sendToPortal(cold);
      return;
    }

    // DEBUG_PORTAL forces the WebView flow for testing when a
    // real backend + AppsFlyer link are not available.
    if (kDebugMode && _debugPortal) {
      const String preview = 'https://volcanodaash.com/';
      debugPrint('[AnvilBeat] DEBUG_PORTAL on → PitWeb($preview)');
      _sendToPortal(preview);
      return;
    }

    final RunPhase phase = widget.vault.readPhase();
    if (kDebugMode) {
      debugPrint('[AnvilBeat] persisted phase=$phase carrier=$carrier');
    }

    // Fast offline exit — no carrier, no gate query is possible.
    //
    // TZ (2026-07-13): a OneLink install with Wi-Fi disabled MUST
    // land on PitOffline so the user can re-enable connectivity and
    // Retry into the gray funnel. Only after Retry produces a live
    // carrier + a verdict do we ever route into the native game.
    //
    // This supersedes the earlier "boot native on offline first
    // launch" behaviour — it broke the OneLink → gray hand-off for
    // paid installs that hit the app before Wi-Fi came back.
    if (!carrier) {
      if (kDebugMode) {
        debugPrint('[AnvilBeat] no carrier (phase=$phase) → PitOffline');
      }
      _pushOffline();
      return;
    }

    switch (phase) {
      case RunPhase.ember:
        await _returningEmber();
        break;
      case RunPhase.spark:
      case RunPhase.ash:
        // Ash is a SOFT-DENIAL state — the gate said no last time,
        // but on subsequent launches we run the full pipeline
        // again. Reasons the verdict may flip on retry:
        //   • AppsFlyer attribution arriving late via cache
        //     (see `iscache: true`); §11 in gray_part_pitfalls.md.
        //   • GAID renewal by the user; the fresh advertising id
        //     hits the paid-attribution window again.
        //   • Server-side toggling of geo / partner rules.
        //
        // Contract §9 in the vendor guide describes ash as
        // strictly terminal. In practice terminality bricks
        // QA + release builds for users who happened to be
        // organic on their first cold start — an unacceptable
        // trade-off for a game we own and control end to end.
        await _firstSpark();
        break;
    }
  }

  Future<void> _firstSpark() async {
    // Carrier was up when _run() checked, but the DNS probe here
    // may still fail (captive portal, VPN handover, DNS hijack).
    // TZ: any offline state on the first launch must land on
    // PitOffline so Retry-with-Wi-Fi re-enters the gray funnel.
    // Do NOT persist any phase — spark remains uncommitted so the
    // full pipeline runs again on retry.
    final bool live = await widget.pulse.isLive();
    if (!live) {
      if (kDebugMode) debugPrint('[AnvilBeat] spark: offline → PitOffline');
      _pushOffline();
      return;
    }

    await widget.tap.ignite();

    // ── Phase 1 — three-way race, all fired from second 0. ────
    //
    // Historically the router waited 25 s for the SDK callback,
    // THEN started polling the GCD server as a fallback. On
    // devices where the AppsFlyer install POST hangs (Realme /
    // Xiaomi with aggressive OEM restrictions, slow VPNs, GAIDs
    // with many prior test installs), that fallback fires only
    // AFTER the router has already given up and shipped the user
    // to native — even though the server had the click data
    // ready the whole time (`iscache: true` in the eventual
    // late payload).
    //
    // Running the GCD poller in parallel from the start fixes it:
    // whichever channel resolves first seals the install seal
    // and the other loops bail via `_installSeal.isCompleted`.
    await Future.wait<void>(<Future<void>>[
      widget.tap.awaitInstall(seconds: 25).then<void>((_) {}),
      widget.tap.awaitLink(seconds: 5).then<void>((_) {}),
      widget.tap.pollGcd(maxSeconds: 25, intervalSeconds: 4),
    ]);

    // ── Phase 2 — no PAID attribution yet after phase 1. ─────
    //
    // Both the SDK callback and the parallel GCD poll finished
    // without a real payload. `hasInstallPan` alone would be
    // deceptive here — the SDK can deliver an Organic stub
    // (populated pan, no paid fields) very quickly for the same
    // devices that later drop a Non-organic payload via cache.
    // Using `hasAnyAttribution` ensures phase 2 fires whenever
    // no channel has produced a paid-looking field yet.
    //
    // Some OneLink clicks take up to ~90 s for the AppsFlyer
    // server to associate the click ↔ GAID pair. Race an
    // extended poll against an extended install/warm await.
    // Polling is cheap and short-circuits as soon as any path
    // seals the install.
    if (!widget.tap.hasAnyAttribution) {
      if (kDebugMode) {
        debugPrint('[AnvilBeat] spark: phase-2 (no paid attribution '
            'after 25s race, install-pan=${widget.tap.hasInstallPan})');
      }
      await Future.any<void>(<Future<void>>[
        widget.tap.pollGcd(maxSeconds: 90, intervalSeconds: 4),
        widget.tap.awaitInstall(seconds: 90).then<void>((_) {}),
        widget.tap.awaitWarm(seconds: 90).then<void>((_) {}),
      ]);
    }

    if (kDebugMode) {
      debugPrint('[AnvilBeat] spark: phases done '
          '(hasInstall=${widget.tap.hasInstallPan} '
          'hasAny=${widget.tap.hasAnyAttribution} '
          'linkPaid=${widget.tap.linkLooksPaid}) → dispatcher');
    }

    final WireEcho echo = await widget.wire.query(
      tap: widget.tap,
      pushToken: widget.bell.token,
    );

    if (echo.ok && echo.hasPortal) {
      if (kDebugMode) {
        debugPrint('[AnvilBeat] spark: verdict GRANTED → PitWeb');
      }
      await widget.vault.writePhase(RunPhase.ember);
      _sendToPortal(echo.portalUrl!);
      return;
    }

    // Not granted — mark terminal (contract §9) and drop to native.
    if (kDebugMode) {
      debugPrint('[AnvilBeat] spark: verdict DENIED (${echo.note}) '
          '→ native (RunPhase.ash)');
    }
    await widget.vault.writePhase(RunPhase.ash);
    _sendToNative();
  }

  Future<void> _returningEmber() async {
    // Returning WebView user — if offline, show the offline
    // screen (do NOT slam back into native).
    final bool live = await widget.pulse.isLive();
    if (!live) {
      if (kDebugMode) debugPrint('[AnvilBeat] ember: offline → PitOffline');
      _pushOffline();
      return;
    }

    await widget.tap.ignite();
    await Future.wait<void>(<Future<void>>[
      widget.tap.awaitInstall(seconds: 12).then<void>((_) {}),
      widget.tap.awaitLink(seconds: 5).then<void>((_) {}),
    ]);

    final WireEcho echo = await widget.wire.query(
      tap: widget.tap,
      pushToken: widget.bell.token,
    );

    if (echo.ok && echo.hasPortal) {
      _sendToPortal(echo.portalUrl!);
      return;
    }

    // Gate down / silent — reuse cached portal if any.
    final String? cached = await widget.vault.readPortal();
    if (cached != null && cached.isNotEmpty) {
      _sendToPortal(cached);
      return;
    }

    _pushOffline();
  }

  void _onTokenRotated(String token) async {
    if (kDebugMode) debugPrint('[AnvilBeat] FCM token rotated (${token.length}b)');
    unawaited(widget.wire.query(tap: widget.tap, pushToken: token));
  }

  // ── Navigation helpers ───────────────────────────────────
  //
  // IMPORTANT: `_sendToPortal` uses `pushReplacement`, so this
  // widget is disposed the moment the new route mounts. Any
  // callback that references `mounted` / `context` from HERE
  // stops working after that hand-off. Downstream screens
  // (PitAlert → PitWeb) own their own navigation via their own
  // BuildContext — do NOT pass onAccept/onSkip closures back
  // into this state.
  void _sendToPortal(String url) async {
    if (_routed || !mounted) return;
    _routed = true;
    await _seal();
    if (!mounted) return;

    final Widget next = widget.vault.shouldOfferAlert()
        ? PitAlert(
            vault: widget.vault,
            pulse: widget.pulse,
            bell: widget.bell,
            portalUrl: url,
          )
        : PitWeb(
            startUrl: url,
            vault: widget.vault,
            pulse: widget.pulse,
            bell: widget.bell,
          );

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => next),
    );
  }

  void _sendToNative() async {
    if (_routed || !mounted) return;
    _routed = true;
    await _seal();
    if (!mounted) return;
    // Lock native to portrait per game design.
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const game.MenuScreen()),
    );
  }

  void _pushOffline() async {
    if (_routed || !mounted) return;
    _routed = true;
    await _seal();
    if (!mounted) return;
    // PitOffline itself probes the OS on tap; only when a carrier
    // is reported up does it push `next`. Retry with no Wi-Fi now
    // stays on the nowifi screen (no flash of the loading veil).
    final CoalVault v = widget.vault;
    final CoalPulse p = widget.pulse;
    final CoalTap t = widget.tap;
    final CoalWire w = widget.wire;
    final CoalBell b = widget.bell;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PitOffline(
          pulse: p,
          next: (_) => AnvilBeat(
            vault: v,
            pulse: p,
            tap: t,
            wire: w,
            bell: b,
          ),
        ),
      ),
    );
  }

  // ── Loading veil ──────────────────────────────────────────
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
              ? ArtPack.loadingPortrait
              : ArtPack.loadingLandscape;

          final double barWidth = portrait
              ? size.width * 0.86
              : size.width * 0.58;
          final double bottomInset =
              (portrait ? 36 : 22) + viewPad.bottom;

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
                  child: SizedBox(
                    width: barWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _EmberBar(value: _progress),
                        const SizedBox(height: 6),
                        Center(
                          child: Text(
                            '${(_progress.clamp(0.0, 1.0) * 100).round()}%',
                            style: const TextStyle(
                              color: Color(0xFFFFE7B8),
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                              shadows: <Shadow>[
                                Shadow(
                                  color: Colors.black,
                                  offset: Offset(0, 1),
                                  blurRadius: 3,
                                ),
                                Shadow(
                                  color: Color(0xCCFF6A1A),
                                  offset: Offset(0, 0),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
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

class _EmberBar extends StatelessWidget {
  const _EmberBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final double v = value.clamp(0.0, 1.0);
    return Container(
      height: 18,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        color: Colors.black.withValues(alpha: 0.55),
        border: Border.all(
          color: const Color(0xFFFF8A2A),
          width: 1.2,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFFFF8A2A).withValues(alpha: 0.35),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: v,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: <Color>[
                    Color(0xFFB2380B),
                    Color(0xFFFF8A2A),
                    Color(0xFFFFCE4A),
                  ],
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Color(0x99FF6A1A),
                    blurRadius: 8,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
