import 'package:flutter/widgets.dart';

export 'patch_icons_data.dart';

/// Draws a Material icon from path data instead of the MaterialIcons font.
///
/// Why: a release build keeps only the icon glyphs its code uses (Flutter
/// tree-shakes the font), and a Shorebird patch cannot change fonts or other
/// assets. An icon that is new in a patch therefore has no glyph on phones
/// running the release and would show as an empty box. [PatchIcons] holds
/// those icons as outlines taken from the same font, so they look identical.
///
/// Add one: run `python3 tool/gen_patch_icons.py <all the names>` (it
/// rewrites `patch_icons_data.dart`), then use `PatchIcon(PatchIcons.x)`.
/// Check which glyphs a release has with the steps in docs/OTA_UPDATES.md.
/// After a store release ships, these can go back to plain `Icon(Icons.x)`.
class PatchIconData {
  const PatchIconData(this.ops);

  /// Commands in a 24x24 box: 0 move (x y), 1 line (x y), 2 cubic
  /// (x1 y1 x2 y2 x y), 3 quadratic (x1 y1 x y), 4 close.
  final List<double> ops;

  Path path(double scale) {
    final p = Path();
    var i = 0;
    double v() => ops[i++] * scale;
    while (i < ops.length) {
      switch (ops[i++].toInt()) {
        case 0:
          p.moveTo(v(), v());
        case 1:
          p.lineTo(v(), v());
        case 2:
          p.cubicTo(v(), v(), v(), v(), v(), v());
        case 3:
          p.quadraticBezierTo(v(), v(), v(), v());
        default:
          p.close();
      }
    }
    return p;
  }
}

/// Like [Icon], for a [PatchIconData]: same size, colour and opacity rules
/// from the surrounding [IconTheme], so it works inside [IconButton] too.
class PatchIcon extends StatelessWidget {
  const PatchIcon(this.icon, {super.key, this.size, this.color});

  final PatchIconData icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final size = this.size ?? theme.size ?? 24;
    var color = this.color ?? theme.color ?? const Color(0xFF000000);
    final opacity = theme.opacity;
    if (opacity != null && opacity != 1) {
      color = color.withValues(alpha: color.a * opacity);
    }
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _PatchIconPainter(icon, color)),
      ),
    );
  }
}

class _PatchIconPainter extends CustomPainter {
  _PatchIconPainter(this.icon, this.color);

  final PatchIconData icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      icon.path(size.width / 24),
      Paint()
        ..color = color
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_PatchIconPainter old) =>
      old.icon != icon || old.color != color;
}
