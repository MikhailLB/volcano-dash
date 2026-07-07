import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

class LoadingScreen extends StatefulWidget {
  final Widget next;
  const LoadingScreen({super.key, required this.next});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _fill;
  late final AnimationController _dots;
  Timer? _launchTimer;

  static const Duration _totalLoad = Duration(milliseconds: 3200);
  // The bar sits at ~10% until the very end. Only during the last _finalBurst
  // does it accelerate to fully 100% — right before the game screen opens.
  static const Duration _finalBurst = Duration(milliseconds: 500);
  static const double _restingProgress = 0.10;

  double _progress = _restingProgress;
  Timer? _wobbleTimer;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    _fill = AnimationController(vsync: this, duration: _finalBurst);
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();

    _wobbleTimer =
        Timer.periodic(const Duration(milliseconds: 260), (_) {
      if (!mounted) return;
      final base = _restingProgress;
      final wobble = 0.03 * (DateTime.now().millisecondsSinceEpoch % 1000) / 1000;
      setState(() => _progress = base + wobble);
    });

    _launchTimer =
        Timer(_totalLoad - _finalBurst, _startFinalBurst);
  }

  void _startFinalBurst() {
    if (!mounted) return;
    _wobbleTimer?.cancel();
    _fill.forward();
    _fill.addListener(() {
      if (!mounted) return;
      final t = _fill.value;
      setState(() {
        _progress = _restingProgress +
            (1.0 - _restingProgress) *
                Curves.easeInOutCubic.transform(t);
      });
    });
    _fill.addStatusListener((s) async {
      if (s == AnimationStatus.completed && mounted) {
        await SystemChrome.setPreferredOrientations(const [
          DeviceOrientation.portraitUp,
        ]);
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 450),
            pageBuilder: (_, __, ___) => widget.next,
            transitionsBuilder: (_, a, __, c) =>
                FadeTransition(opacity: a, child: c),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _wobbleTimer?.cancel();
    _launchTimer?.cancel();
    _fill.dispose();
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isPortrait = size.height >= size.width;
    final bg = isPortrait
        ? 'assets/Vertical_loading_screen.webp'
        : 'assets/Horizontal_loading_screen.webp';

    return Scaffold(
      backgroundColor: VDColors.deepBlack,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(bg, fit: BoxFit.cover),
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.transparent,
                  Color(0xAA0B0511),
                ],
                stops: [0.0, 0.55, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 12, 28, 34),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _LoadingText(controller: _dots),
                  const SizedBox(height: 14),
                  _ProgressBar(progress: _progress),
                  const SizedBox(height: 10),
                  _percentLabel(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _percentLabel() {
    final pct = (_progress * 100).clamp(0, 100).toInt();
    return Text(
      '$pct%',
      textAlign: TextAlign.center,
      style: VDText.mono(size: 13, color: VDColors.goldGlow.withValues(alpha: 0.9)),
    );
  }
}

class _LoadingText extends StatelessWidget {
  final Animation<double> controller;
  const _LoadingText({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        final n = (controller.value * 4).floor() % 4;
        final dots = '.' * n;
        return Center(
          child: Text(
            'Loading$dots',
            style: TextStyle(
              color: VDColors.textBone,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.2,
              shadows: const [
                Shadow(color: Colors.black, blurRadius: 6),
                Shadow(color: Color(0xCCFF7A18), blurRadius: 22),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final double progress;
  const _ProgressBar({required this.progress});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 22,
        decoration: BoxDecoration(
          color: const Color(0xCC000000),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: VDColors.goldGlow.withValues(alpha: 0.55),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: VDColors.hotOrange.withValues(alpha: 0.45),
              blurRadius: 18,
              spreadRadius: 1,
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth * progress.clamp(0.0, 1.0);
            return Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _BarBackdropPainter()),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: w,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xFFFFE466),
                        Color(0xFFFF7A18),
                        Color(0xFFE21A1A),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(color: Color(0xAAFF7A18), blurRadius: 14),
                    ],
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.22),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BarBackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x33FF7A18)
      ..strokeWidth = 1;
    const step = 8.0;
    for (double x = -size.height; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _) => false;
}
