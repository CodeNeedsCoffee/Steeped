import 'dart:math' as math;
import 'dart:ui' show PointMode;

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
    // the middle stops are the line where polished metal catches the light
    stops: [0, 0.45, 0.55, 1],
    colors: [
      brassLight,
      Color(0xFFCFA251),
      Color(0xFFB98A3E),
      Color(0xFFD9B266),
    ],
  );
  static const brassEdge = Color(0xFF6B4A17);

  /// The cream of a page, darker where it curls to the spine and the edge.
  static const page = LinearGradient(
    begin: Alignment(-1, -0.2),
    end: Alignment(1, 0.2),
    stops: [0, 0.08, 0.92, 1],
    colors: [Color(0xFFE9D5A9), Color(0xFFF8ECCE), paper, Color(0xFFE6D0A0)],
  );
}

/// Upright walnut planks behind a page.
class BookcaseWall extends StatelessWidget {
  const BookcaseWall({required this.color, required this.child, super.key});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _PlankPainter(color),
    isComplex: true,
    // so scrolling a page never paints the planks again
    child: RepaintBoundary(child: child),
  );
}

/// Streaks of darker and lighter wood along [length], in a box [across] wide.
/// [line] turns a place across and along the grain into a point.
void _grain(
  Canvas canvas,
  math.Random random,
  double across,
  double length,
  Offset Function(double across, double along) line, {
  double density = 0.42,
}) {
  final streak = Paint()..style = PaintingStyle.stroke;
  for (var i = 0; i < across * density; i++) {
    final at = random.nextDouble() * across;
    final from = (random.nextDouble() * 1.3 - 0.3) * length;
    final to = from + (0.15 + random.nextDouble() * 0.6) * length;
    final sway = random.nextDouble() * 6 - 3;
    final dark = random.nextDouble() < 0.78;
    streak
      ..strokeWidth = 0.6 + random.nextDouble() * 1.8
      ..color = (dark ? const Color(0xFF140800) : const Color(0xFFFFDCAA))
          .withValues(alpha: (dark ? 0.26 : 0.05) * random.nextDouble());
    final a = line(at, from), z = line(at, to);
    final m = line(at + sway, (from + to) / 2);
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(m.dx, m.dy, z.dx, z.dy),
      streak,
    );
  }
}

class _PlankPainter extends CustomPainter {
  const _PlankPainter(this.color);

  final Color color;

  static const _plank = 96.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    // the same seed each time, so the grain doesn't shimmer on repaint
    final random = math.Random(7);
    for (var x = 0.0; x < size.width; x += _plank) {
      _grain(
        canvas,
        random,
        _plank,
        size.height,
        (across, along) => Offset(x + across, along),
      );
      if (x == 0) continue;
      // the seam between two planks, and the lit edge of the next
      canvas.drawRect(
        Rect.fromLTWH(x, 0, 2, size.height),
        Paint()..color = Colors.black.withValues(alpha: 0.5),
      );
      canvas.drawRect(
        Rect.fromLTWH(x + 2, 0, 1, size.height),
        Paint()..color = const Color(0x24FFDCAA),
      );
    }
  }

  @override
  bool shouldRepaint(_PlankPainter old) => old.color != color;
}

/// A thick board with its grain running across: the top bar and the shelves.
class BookcaseBoard extends StatelessWidget {
  const BookcaseBoard({this.rail = 0, this.child, super.key});

  /// The height of the brass rail along the bottom.
  final double rail;
  final Widget? child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _BoardPainter(rail), isComplex: true, child: child);
}

class _BoardPainter extends CustomPainter {
  const _BoardPainter(this.rail);

  final double rail;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.save();
    canvas.clipRect(box);
    canvas.drawRect(
      box,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF7A4A26), Color(0xFF4D2B15)],
        ).createShader(box),
    );
    _grain(
      canvas,
      math.Random(19),
      size.height,
      size.width,
      (across, along) => Offset(along, across),
      density: 1.1,
    );
    if (rail == 0) {
      // the lit front edge of a shelf
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, 3),
        Paint()..color = const Color(0xFFC2915A),
      );
    } else {
      final at = Rect.fromLTWH(0, size.height - rail, size.width, rail);
      canvas.drawRect(at, Paint()..color = const Color(0xFFB88A3F));
      canvas.drawRect(
        Rect.fromLTWH(0, at.top, size.width, 1),
        Paint()..color = const Color(0x66FFF0C8),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BoardPainter old) => old.rail != rail;
}

/// Dark red leather with a line of stitching just inside its edge.
class BookcaseLeather extends StatelessWidget {
  const BookcaseLeather({this.stitched = true, this.child, super.key});

  final bool stitched;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _LeatherPainter(stitched: stitched),
    isComplex: true,
    child: child,
  );
}

class _LeatherPainter extends CustomPainter {
  const _LeatherPainter({required this.stitched});

  final bool stitched;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRect(
      box,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Bookcase.leather, Color(0xFF3A120F)],
        ).createShader(box),
    );
    // pores
    final random = math.Random(5);
    final pores = [
      for (var i = 0; i < size.width * size.height / 26; i++)
        Offset(
          random.nextDouble() * size.width,
          random.nextDouble() * size.height,
        ),
    ];
    canvas.drawPoints(
      PointMode.points,
      pores,
      Paint()
        ..color = const Color(0x40000000)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.6,
    );
    if (!stitched) return;
    final thread = Paint()
      ..color = const Color(0x73FFD696)
      ..strokeWidth = 1;
    final seam = box.deflate(5);
    void stitch(Offset from, Offset to) {
      final length = (to - from).distance;
      final step = (to - from) / length;
      for (var d = 0.0; d < length; d += 6) {
        canvas.drawLine(
          from + step * d,
          from + step * math.min(d + 3.5, length),
          thread,
        );
      }
    }

    stitch(seam.topLeft, seam.topRight);
    stitch(seam.bottomLeft, seam.bottomRight);
    stitch(seam.topLeft, seam.bottomLeft);
    stitch(seam.topRight, seam.bottomRight);
  }

  @override
  bool shouldRepaint(_LeatherPainter old) => old.stitched != stitched;
}

/// A brass nameplate held by two screws.
class BookcasePlate extends StatelessWidget {
  const BookcasePlate({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: Bookcase.brass,
      borderRadius: BorderRadius.circular(4),
      boxShadow: const [
        BoxShadow(
          color: Color(0x80000000),
          offset: Offset(0, 3),
          blurRadius: 6,
        ),
      ],
    ),
    child: CustomPaint(
      painter: const _ScrewPainter(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Bookcase.onBrass),
          child: IconTheme.merge(
            data: const IconThemeData(color: Bookcase.onBrass),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class _ScrewPainter extends CustomPainter {
  const _ScrewPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final screw = Paint()..color = Bookcase.brassEdge;
    canvas
      ..drawCircle(Offset(8, size.height / 2), 2, screw)
      ..drawCircle(Offset(size.width - 8, size.height / 2), 2, screw);
  }

  @override
  bool shouldRepaint(_ScrewPainter old) => false;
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
  const BookcasePaper({
    required this.child,
    this.margin = const EdgeInsets.all(8),
    super.key,
  });

  final Widget child;
  final EdgeInsets margin;

  /// Tight at the spine, rounder at the edge that is turned.
  static const shape = BorderRadius.horizontal(
    left: Radius.circular(3),
    right: Radius.circular(8),
  );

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
      fontFamilyFallback: around.textTheme.bodyMedium?.fontFamilyFallback,
      extensions: around.extensions.values,
      filledButtonTheme: around.filledButtonTheme,
      // otherwise the cursor keeps the brass of the page around, unseen here
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: Bookcase.paperLink,
        selectionColor: Bookcase.paperLink.withValues(alpha: 0.3),
        selectionHandleColor: Bookcase.paperLink,
      ),
      dividerTheme: const DividerThemeData(color: Color(0x4D5A3410)),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: margin,
    child: Theme(
      data: ink(Theme.of(context)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: Bookcase.page,
          borderRadius: shape,
          boxShadow: const [
            BoxShadow(
              color: Color(0x8C000000),
              offset: Offset(0, 6),
              blurRadius: 12,
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: shape,
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
      ),
    ),
  );
}
