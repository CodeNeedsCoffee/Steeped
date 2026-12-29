import 'package:flutter/material.dart';

/// A sign-in button for Apple or Google, with the company's mark.
class PercolateProviderButton extends StatelessWidget {
  const PercolateProviderButton({
    required this.provider,
    required this.label,
    required this.onPressed,
    super.key,
  });

  /// 'apple' or 'google'.
  final String provider;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.onSurface,
      minimumSize: const Size.fromHeight(48),
    ),
    onPressed: onPressed,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CustomPaint(
          size: const Size.square(18),
          painter: provider == 'apple'
              ? _AppleMark(Theme.of(context).colorScheme.onSurface)
              : const _GoogleMark(),
        ),
        const SizedBox(width: 12),
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    ),
  );
}

/// Google's four-colour G, drawn on its 48 by 48 grid.
class _GoogleMark extends CustomPainter {
  const _GoogleMark();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48, size.height / 48);
    void fill(int color, Path path) =>
        canvas.drawPath(path, Paint()..color = Color(color));

    fill(
      0xFF4285F4,
      Path()
        ..moveTo(46.98, 24.55)
        ..relativeCubicTo(0, -1.57, -.15, -3.09, -.38, -4.55)
        ..lineTo(24, 20)
        ..relativeLineTo(0, 9.02)
        ..relativeLineTo(12.94, 0)
        ..relativeCubicTo(-.58, 2.96, -2.26, 5.48, -4.78, 7.18)
        ..relativeLineTo(7.73, 6)
        ..relativeCubicTo(4.51, -4.18, 7.09, -10.36, 7.09, -17.65)
        ..close(),
    );
    fill(
      0xFFEA4335,
      Path()
        ..moveTo(24, 9.5)
        ..relativeCubicTo(3.54, 0, 6.71, 1.22, 9.21, 3.6)
        ..relativeLineTo(6.85, -6.85)
        ..cubicTo(35.9, 2.38, 30.47, 0, 24, 0)
        ..cubicTo(14.62, 0, 6.51, 5.38, 2.56, 13.22)
        ..relativeLineTo(7.98, 6.19)
        ..cubicTo(12.43, 13.72, 17.74, 9.5, 24, 9.5)
        ..close(),
    );
    fill(
      0xFFFBBC05,
      Path()
        ..moveTo(10.53, 28.59)
        ..relativeCubicTo(-.48, -1.45, -.76, -2.99, -.76, -4.59)
        ..cubicTo(9.77, 22.4, 10.04, 20.86, 10.53, 19.41)
        ..relativeLineTo(-7.98, -6.19)
        ..cubicTo(.92, 16.46, 0, 20.12, 0, 24)
        ..relativeCubicTo(0, 3.88, .92, 7.54, 2.56, 10.78)
        ..relativeLineTo(7.97, -6.19)
        ..close(),
    );
    fill(
      0xFF34A853,
      Path()
        ..moveTo(24, 48)
        ..relativeCubicTo(6.48, 0, 11.93, -2.13, 15.89, -5.81)
        ..relativeLineTo(-7.73, -6)
        ..relativeCubicTo(-2.15, 1.45, -4.92, 2.3, -8.16, 2.3)
        ..relativeCubicTo(-6.26, 0, -11.57, -4.22, -13.47, -9.91)
        ..relativeLineTo(-7.98, 6.19)
        ..cubicTo(6.51, 42.62, 14.62, 48, 24, 48)
        ..close(),
    );
  }

  @override
  bool shouldRepaint(_GoogleMark old) => false;
}

/// Apple's mark, drawn on a 24 by 24 grid. Painted rather than taken from the
/// icon font, which an updated app may not have it in.
class _AppleMark extends CustomPainter {
  const _AppleMark(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 24, size.height / 24)
      ..drawPath(
        Path()
          ..moveTo(12.152, 6.896)
          ..relativeCubicTo(-.948, 0, -2.415, -1.078, -3.96, -1.04)
          ..relativeCubicTo(-2.04, .027, -3.91, 1.183, -4.961, 3.014)
          ..relativeCubicTo(-2.117, 3.675, -.546, 9.103, 1.519, 12.09)
          ..relativeCubicTo(1.013, 1.454, 2.208, 3.09, 3.792, 3.039)
          ..relativeCubicTo(1.52, -.065, 2.09, -.987, 3.935, -.987)
          ..relativeCubicTo(1.831, 0, 2.35, .987, 3.96, .948)
          ..relativeCubicTo(1.637, -.026, 2.676, -1.48, 3.676, -2.948)
          ..relativeCubicTo(1.156, -1.688, 1.636, -3.325, 1.662, -3.415)
          ..relativeCubicTo(-.039, -.013, -3.182, -1.221, -3.22, -4.857)
          ..relativeCubicTo(-.026, -3.04, 2.48, -4.494, 2.597, -4.559)
          ..relativeCubicTo(-1.429, -2.09, -3.623, -2.324, -4.39, -2.376)
          ..relativeCubicTo(-2, -.156, -3.675, 1.09, -4.61, 1.09)
          ..close()
          ..moveTo(15.53, 3.83)
          ..relativeCubicTo(.843, -1.012, 1.4, -2.427, 1.245, -3.83)
          ..relativeCubicTo(-1.207, .052, -2.662, .805, -3.532, 1.818)
          ..relativeCubicTo(-.78, .896, -1.454, 2.338, -1.273, 3.714)
          ..relativeCubicTo(1.338, .104, 2.715, -.688, 3.559, -1.701)
          ..close(),
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(_AppleMark old) => old.color != color;
}
