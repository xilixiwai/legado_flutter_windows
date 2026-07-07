import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';

void main() {
  group('ReadConfig', () {
    test('copyWith can clear background image path', () {
      const config = ReadConfig(backgroundImagePath: 'D:\\books\\paper.png');

      final cleared = config.copyWith(backgroundImagePath: null);

      expect(cleared.backgroundImagePath, isNull);
    });

    test('copyWith can update background image opacity', () {
      const config = ReadConfig(backgroundImageOpacity: 0.86);

      final changed = config.copyWith(backgroundImageOpacity: 0.55);

      expect(changed.backgroundImageOpacity, 0.55);
    });

    test(
      'effective image opacity keeps text readable with background image',
      () {
        const config = ReadConfig(
          backgroundImagePath: 'D:\\books\\paper.png',
          backgroundImageOpacity: 0.86,
        );

        expect(config.effectiveBackgroundImageOpacity, 0.72);
      },
    );

    test('transparent background allows pure image background', () {
      const config = ReadConfig(
        backgroundColor: Color(0x00000000),
        backgroundImagePath: 'D:\\books\\paper.png',
        backgroundImageOpacity: 1,
      );

      expect(config.effectiveBackgroundImageOpacity, 1);
    });

    test('theme preset applies typography and colors', () {
      const config = ReadConfig(
        backgroundImagePath: 'D:\\books\\paper.png',
        backgroundImageOpacity: 0.72,
      );
      final preset = ReadThemePreset.presets.first;

      final themed = preset.applyTo(config);

      expect(themed.fontSize, preset.fontSize);
      expect(themed.lineHeight, preset.lineHeight);
      expect(themed.paragraphSpacing, preset.paragraphSpacing);
      expect(themed.letterSpacing, preset.letterSpacing);
      expect(themed.backgroundColor, preset.backgroundColor);
      expect(themed.textColor, preset.textColor);
      expect(themed.pagePaddingHorizontal, preset.pagePaddingHorizontal);
      expect(themed.pagePaddingVertical, preset.pagePaddingVertical);
      expect(themed.backgroundImagePath, config.backgroundImagePath);
      expect(themed.backgroundImageOpacity, config.backgroundImageOpacity);
      expect(themed.enableIndent, isTrue);
      expect(themed.enableJustify, isTrue);
    });
  });
}
