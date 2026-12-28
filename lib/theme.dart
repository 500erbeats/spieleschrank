import 'dart:math';
import 'package:flutter/material.dart';

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF7A4B2A),
    brightness: b,
  ).copyWith(
    primary: dark ? const Color(0xFFD9A867) : const Color(0xFF6B4226),
    onPrimary: dark ? const Color(0xFF2B211A) : Colors.white,
    secondary: const Color(0xFFC8963E),
    surface: dark ? const Color(0xFF2B211A) : const Color(0xFFF4EBDD),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF5A3A22),
      foregroundColor: Color(0xFFF4EBDD),
      iconTheme: IconThemeData(color: Color(0xFFF4EBDD)),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Color(0xFFC8963E),
      foregroundColor: Color(0xFF2B211A),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF3A2D24) : const Color(0xFFFBF6EC),
    ),
  );
}

/// Seitenabstand, der unten die Android-Navigationsleiste / den iPhone-Home-Balken
/// berücksichtigt, damit nichts darunter verschwindet.
EdgeInsets pagePadding(BuildContext context, {double extraBottom = 24}) =>
    EdgeInsets.fromLTRB(
        16, 16, 16, extraBottom + MediaQuery.viewPaddingOf(context).bottom);

/// Gemalte Holzmaserung, z. B. als AppBar-Hintergrund
class WoodBackground extends StatelessWidget {
  const WoodBackground({super.key});
  @override
  Widget build(BuildContext context) =>
      const SizedBox.expand(child: CustomPaint(painter: _WoodPainter()));
}

class _WoodPainter extends CustomPainter {
  const _WoodPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF6A4529), Color(0xFF55361F)],
        ).createShader(rect),
    );
    final rnd = Random(7);
    for (var i = 0; i < 28; i++) {
      final y = rnd.nextDouble() * size.height;
      final amp = 1 + rnd.nextDouble() * 3;
      final phase = rnd.nextDouble() * pi * 2;
      final path = Path()..moveTo(0, y);
      for (double x = 0; x <= size.width; x += 12) {
        path.lineTo(x, y + sin(x / 60 + phase) * amp);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6 + rnd.nextDouble() * 1.2
          ..color = (rnd.nextBool() ? Colors.black : Colors.white)
              .withValues(alpha: 0.05 + rnd.nextDouble() * 0.07),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
