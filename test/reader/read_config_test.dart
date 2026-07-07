import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';

void main() {
  group('ReadConfig', () {
    test('copyWith can clear background image path', () {
      const config = ReadConfig(backgroundImagePath: 'D:\\books\\paper.png');

      final cleared = config.copyWith(backgroundImagePath: null);

      expect(cleared.backgroundImagePath, isNull);
    });

    test('theme preset applies typography and colors', () {
      const config = ReadConfig(backgroundImagePath: 'D:\\books\\paper.png');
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
      expect(themed.enableIndent, isTrue);
      expect(themed.enableJustify, isTrue);
    });
  });
}
