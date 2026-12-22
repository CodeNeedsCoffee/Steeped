import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The Bookshelf theme's materials, drawn in code so no image files or
/// licences are needed: walnut planks, paper, brass and stitched leather.
abstract final class Bookcase {
  static const wallLight = Color(0xFF5A361C);
  static const wallDark = Color(0xFF321C0E);
  static const wallBlack = Color(0xFF120A04);
  static const onWall = Color(0xFFFDF0D8);
  static const onWallSecondary = Color(0xFFECD6B0);
  static const paper = Color(0xFFF5E6C3);
  static const onPaper = Color(0xFF2B1A09);
  static const onPaperSecondary = Color(0xFF5D4426);
  static const paperLink = Color(0xFF7B4210);
  static const brassLight = Color(0xFFF7DD9C);
  static const brassDark = Color(0xFFA87C33);
  static const onBrass = Color(0xFF1F1103);
  static const leather = Color(0xFF5A1F1A);
  static const onLeather = Color(0xFFF7E3C4);
  static const ribbon = Color(0xFFA3202A);

  static const brass = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [brassLight, Color(0xFFD9B566), brassDark],
  );
}

/// Upright walnut planks behind a page.
class BookcaseWall extends StatelessWidget {
  const BookcaseWall({required this.color, required this.child, super.key});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _PlankPainter(color), child: child);
}

class _PlankPainter extends CustomPainter {
  const _PlankPainter(this.color);

  final Color color;

  static const _plank = 92.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    // the same seed each time, so the grain doesn't shimmer on repaint
    final random = math.Random(7);
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += _plank) {
      for (var i = 0; i < 6; i++) {
        final at = x + 8 + random.nextDouble() * (_plank - 16);
        final sway = random.nextDouble() * 10 - 5;
        grain.color = (i.isEven ? Colors.black : Colors.white).withValues(
          alpha: i.isEven ? 0.12 : 0.035,
        );
        canvas.drawPath(
          Path()
            ..moveTo(at, 0)
            ..cubicTo(
              at + sway,
              size.height * 0.33,
              at - sway,
              size.height * 0.66,
              at + sway / 2,
              size.height,
            ),
          grain,
        );
      }
      // the seam between two planks
      canvas.drawRect(
        Rect.fromLTWH(x, 0, 2, size.height),
        Paint()..color = Colors.black.withValues(alpha: 0.35),
      );
    }
  }

  @override
  bool shouldRepaint(_PlankPainter old) => old.color != color;
}

/// Gives every page its own wall, so one never shows through another while
/// they slide over each other.
class BookcaseTransitions extends PageTransitionsBuilder {
  const BookcaseTransitions(this.color, this.inner);

  final Color color;
  final PageTransitionsBuilder inner;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => inner.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    BookcaseWall(color: color, child: child),
  );
}

/// A sheet of cream paper with its own dark ink, for lists and text.
class BookcasePaper extends StatelessWidget {
  const BookcasePaper({required this.child, super.key});

  final Widget child;

  static ThemeData ink(ThemeData around) {
    final scheme = ColorScheme.fromSeed(seedColor: Bookcase.brassDark).copyWith(
      primary: Bookcase.paperLink,
      onPrimary: Bookcase.paper,
      surface: Bookcase.paper,
      onSurface: Bookcase.onPaper,
      onSurfaceVariant: Bookcase.onPaperSecondary,
      surfaceContainerHighest: const Color(0xFFE8D4A8),
      outline: Bookcase.onPaperSecondary,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: around.textTheme.bodyMedium?.fontFamily,
      extensions: around.extensions.values,
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(8),
    child: Theme(
      data: ink(Theme.of(context)),
      child: Material(
        color: Bookcase.paper,
        elevation: 4,
        borderRadius: BorderRadius.circular(4),
        clipBehavior: Clip.antiAlias,
        child: DecoratedBox(
          // the shadow by the spine
          position: DecorationPosition.foreground,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              stops: [0, 0.04],
              colors: [Color(0x332B1A09), Color(0x002B1A09)],
            ),
          ),
          child: child,
        ),
      ),
    ),
  );
}
