import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'percolate_api.dart';

/// Reads the barcode on a book. On Android a scanner of Google Play services
/// shows itself and hands back only the number, so this app never asks for the
/// camera; on iPhone the app shows the camera itself and has to ask.
abstract final class PercolateScan {
  static const _channel = MethodChannel('steeped/scan');

  static Future<bool> available() async {
    if (!Platform.isAndroid && !Platform.isIOS) return false;
    try {
      return await _channel.invokeMethod<bool>('available') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      // released before there was a scanner
      return false;
    }
  }

  /// The number read; null when it was called off. [hint] and [cancel] are the
  /// words on the iPhone's camera screen, and [denied] what is said when the
  /// camera was turned down.
  static Future<String?> isbn({
    required String hint,
    required String cancel,
    required String denied,
  }) async {
    try {
      return await _channel.invokeMethod<String>('isbn', {
        'hint': hint,
        'cancel': cancel,
      });
    } on PlatformException catch (e) {
      if (e.code != 'denied') rethrow;
      throw PercolateException(denied);
    }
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
