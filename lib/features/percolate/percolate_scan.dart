import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Reads the barcode on a book without this app asking for the camera: on
/// Android a scanner of Google Play services shows itself and hands back only
/// the number, on iPhone the keyboard's own Scan Text fills in the field.
abstract final class PercolateScan {
  static const _channel = MethodChannel('steeped/scan');

  static Future<bool> available() async {
    try {
      if (Platform.isAndroid) {
        return await _channel.invokeMethod<bool>('available') ?? false;
      }
      return Platform.isIOS && await LiveText.isLiveTextInputAvailable();
    } on PlatformException {
      return false;
    } on MissingPluginException {
      // released before there was a scanner
      return false;
    }
  }

  /// The number read; null when it was called off, or when it goes into the
  /// field that has the focus.
  static Future<String?> isbn() async {
    if (Platform.isIOS) {
      await LiveText.startLiveTextInput();
      return null;
    }
    return _channel.invokeMethod<String>('isbn');
  }
}

/// A barcode, drawn: the released icon font has none.
class PercolateBarcode extends StatelessWidget {
  const PercolateBarcode({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(24),
    painter: _Bars(IconTheme.of(context).color ?? Colors.grey),
  );
}

class _Bars extends CustomPainter {
  const _Bars(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 24, paint = Paint()..color = color;
    for (final (x, w) in const [
      (3, 2),
      (6, 1),
      (8, 3),
      (12, 1),
      (14, 2),
      (17, 1),
      (19, 2),
    ]) {
      canvas.drawRect(
        Rect.fromLTWH(x * unit, 5 * unit, w * unit, 14 * unit),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Bars old) => old.color != color;
}
