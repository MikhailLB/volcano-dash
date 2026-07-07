import 'package:flutter/material.dart';

class VDColors {
  static const Color deepBlack = Color(0xFF0B0511);
  static const Color obsidian = Color(0xFF1B0F1E);
  static const Color emberOrange = Color(0xFFFF7A18);
  static const Color hotOrange = Color(0xFFFF4A00);
  static const Color lavaRed = Color(0xFFE21A1A);
  static const Color goldGlow = Color(0xFFFFC24A);
  static const Color coolBlue = Color(0xFF3EC7FF);
  static const Color magicPurple = Color(0xFF9B4BFF);
  static const Color textBone = Color(0xFFF5EAD8);
  static const Color textMuted = Color(0xFFB39BAB);

  static const LinearGradient forgeGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF2A0A22), Color(0xFF120510)],
  );

  static const LinearGradient hotBar = LinearGradient(
    colors: [Color(0xFFFFE466), Color(0xFFFF7A18), Color(0xFFE21A1A)],
  );
}

class VDText {
  static TextStyle title({double size = 32, Color? color}) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w900,
        color: color ?? VDColors.textBone,
        letterSpacing: 1.6,
        height: 1.05,
        shadows: const [
          Shadow(color: Colors.black87, blurRadius: 6, offset: Offset(0, 2)),
          Shadow(color: Color(0xAAFF7A18), blurRadius: 18),
        ],
      );

  static TextStyle body({double size = 15, Color? color, FontWeight? w}) =>
      TextStyle(
        fontSize: size,
        fontWeight: w ?? FontWeight.w500,
        color: color ?? VDColors.textBone,
        letterSpacing: 0.6,
      );

  static TextStyle mono({double size = 14, Color? color}) => TextStyle(
        fontSize: size,
        fontFeatures: const [FontFeature.tabularFigures()],
        fontWeight: FontWeight.w700,
        color: color ?? VDColors.goldGlow,
        letterSpacing: 1.0,
        shadows: const [
          Shadow(color: Colors.black87, blurRadius: 4, offset: Offset(0, 1)),
        ],
      );
}
