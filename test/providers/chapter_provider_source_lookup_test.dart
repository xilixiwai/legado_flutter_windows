import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/providers/chapter_provider.dart';

void main() {
  group('ChapterProvider source lookup', () {
    test('normalizes Legado custom suffix when matching source url', () {
      expect(
        ChapterProvider.normalizeSourceLookupUrlForTest(
          ' http://wap.ujxsw.org/##@鱼 ',
        ),
        'http://wap.ujxsw.org',
      );
      expect(
        ChapterProvider.normalizeSourceLookupUrlForTest(
          'http://wap.ujxsw.org/',
        ),
        'http://wap.ujxsw.org',
      );
    });
  });
}
