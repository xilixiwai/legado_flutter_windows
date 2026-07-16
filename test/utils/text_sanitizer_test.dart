import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/text_sanitizer.dart';

void main() {
  group('TextSanitizer.wellFormedUtf16', () {
    test('removes isolated high surrogate', () {
      final input = String.fromCharCodes([0x4E66, 0xD800, 0x6E90]);

      expect(TextSanitizer.wellFormedUtf16(input), '书源');
    });

    test('removes isolated low surrogate', () {
      final input = String.fromCharCodes([0x4E66, 0xDC00, 0x6E90]);

      expect(TextSanitizer.wellFormedUtf16(input), '书源');
    });

    test('keeps valid surrogate pair', () {
      final input = '悠久小说😀';

      expect(TextSanitizer.wellFormedUtf16(input), input);
    });
    test('displayText sanitizes nullable UI text', () {
      final input = String.fromCharCodes([0x0041, 0xD800, 0x0042]);

      expect(TextSanitizer.displayText(input), 'AB');
      expect(TextSanitizer.displayText(null, fallback: '-'), '-');
      expect(TextSanitizer.hasDisplayText(input), isTrue);
      expect(
        TextSanitizer.hasDisplayText(String.fromCharCode(0xD800)),
        isFalse,
      );
    });

    test('sourceDisplayText decodes html entities and sanitizes text', () {
      final input = '&#x7B2C;36&#x96C6;${String.fromCharCode(0xD800)}';

      expect(TextSanitizer.sourceDisplayText(input), '第36集');
      expect(TextSanitizer.sourceDisplayText(null, fallback: '-'), '-');
    });
  });
}
