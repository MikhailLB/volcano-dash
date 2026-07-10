import 'package:flutter/material.dart';

// ============================================================
// PIT SLUG — button widgets used by veil screens (offline/alert)
// ============================================================
// Two button variants with intentionally different visual styles so
// primary and secondary actions are easy to tell apart at a glance,
// but IDENTICAL dimensions so the two share footprint and pair
// neatly under a Column.
//
// EmberSlug — solid amber-to-red gradient, embossed shadow. Used
//             for the primary CTA (Retry, Accept).
// SmokeSlug — glass-morphism outline, faint interior tint. Used
//             for the secondary CTA (Skip).
//
// Explicit width/height params let callers force identical
// dimensions on both slugs from the same rect measurement.
// ============================================================

class EmberSlug extends StatefulWidget {
  const EmberSlug({
    super.key,
    required this.caption,
    required this.onTap,
    this.width,
    this.height = 62,
  });

  final String caption;
  final VoidCallback onTap;
  final double? width;
  final double height;

  @override
  State<EmberSlug> createState() => _EmberSlugState();
}

class _EmberSlugState extends State<EmberSlug> {
  bool _held = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _held = true),
      onTapCancel: () => setState(() => _held = false),
      onTapUp: (_) {
        setState(() => _held = false);
        widget.onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        width: widget.width,
        height: widget.height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _held
                ? const <Color>[Color(0xFFB2380B), Color(0xFF5C1500)]
                : const <Color>[Color(0xFFFF7A2A), Color(0xFF9A1F00)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFFFFCF80),
            width: 1.4,
          ),
          boxShadow: _held
              ? const <BoxShadow>[]
              : const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x99FF6A1A),
                    blurRadius: 22,
                    spreadRadius: -2,
                    offset: Offset(0, 6),
                  ),
                ],
        ),
        child: Text(
          widget.caption,
          style: TextStyle(
            color: Colors.white,
            fontSize: widget.height < 52 ? 16 : 20,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            shadows: const <Shadow>[
              Shadow(
                color: Color(0xCC000000),
                offset: Offset(0, 2),
                blurRadius: 3,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SmokeSlug extends StatefulWidget {
  const SmokeSlug({
    super.key,
    required this.caption,
    required this.onTap,
    this.width,
    this.height = 62,
  });

  final String caption;
  final VoidCallback onTap;
  final double? width;
  final double height;

  @override
  State<SmokeSlug> createState() => _SmokeSlugState();
}

class _SmokeSlugState extends State<SmokeSlug> {
  bool _held = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _held = true),
      onTapCancel: () => setState(() => _held = false),
      onTapUp: (_) {
        setState(() => _held = false);
        widget.onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        width: widget.width,
        height: widget.height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _held
              ? const Color(0x66000000)
              : const Color(0x33101010),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: _held ? 0.55 : 0.85),
            width: 1.3,
          ),
        ),
        child: Text(
          widget.caption,
          style: TextStyle(
            color: Colors.white.withValues(alpha: _held ? 0.75 : 1),
            fontSize: widget.height < 52 ? 16 : 20,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ),
    );
  }
}
