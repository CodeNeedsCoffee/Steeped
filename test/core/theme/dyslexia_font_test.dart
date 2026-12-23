import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steeped/core/theme/dyslexia_font.dart';
import 'package:steeped/core/theme/skin.dart';
import 'package:steeped/core/theme/skin_registry.dart';

void main() {
  test('every skin takes the dyslexia font', () {
    for (final skin in availableSkins) {
      final t = dyslexiaFont(skin.buildTheme(ThemeVariant.dark)).textTheme;
      expect(t.bodyMedium!.fontFamily, 'OpenDyslexic');
      expect(t.titleLarge!.fontFamily, 'OpenDyslexic');
    }
  });

  test('the font ships with its licence', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final face in ['Regular', 'Bold']) {
      final data = await rootBundle.load(
        'assets/fonts/OpenDyslexic-$face.otf',
      );
      expect(data.lengthInBytes, greaterThan(100000));
    }
    expect(
      await rootBundle.loadString('assets/fonts/OpenDyslexic-OFL.txt'),
      contains('SIL OPEN FONT LICENSE'),
    );
  });
}
