import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/utils/source_url_utils.dart';

void main() {
  group('SourceUrlUtils', () {
    test('normalizes Legado custom suffix and trailing slash', () {
      expect(
        SourceUrlUtils.normalizeSourceLookupUrl(' http://wap.ujxsw.org/##@鱼 '),
        'http://wap.ujxsw.org',
      );
      expect(
        SourceUrlUtils.normalizeSourceLookupUrl('HTTP://wap.ujxsw.org/'),
        'http://wap.ujxsw.org',
      );
    });

    test('prefers exact match before normalized fallback', () {
      final sources = [
        const BookSource(
          bookSourceUrl: 'http://wap.ujxsw.org/',
          bookSourceName: 'base',
        ),
        const BookSource(
          bookSourceUrl: 'http://wap.ujxsw.org/##@鱼',
          bookSourceName: 'suffixed',
        ),
      ];

      final source = SourceUrlUtils.findByOrigin(
        sources,
        'http://wap.ujxsw.org/##@鱼',
        (source) => source.bookSourceUrl,
      );

      expect(source?.bookSourceName, 'suffixed');
    });

    test('falls back to normalized match when origin has suffix', () {
      final sources = [
        const BookSource(
          bookSourceUrl: 'http://wap.ujxsw.org/',
          bookSourceName: 'base',
        ),
      ];

      final source = SourceUrlUtils.findByOrigin(
        sources,
        'http://wap.ujxsw.org/##@鱼',
        (source) => source.bookSourceUrl,
      );

      expect(source?.bookSourceName, 'base');
    });

    test('returns null when no source matches', () {
      final source = SourceUrlUtils.findByOrigin(
        [
          const BookSource(
            bookSourceUrl: 'https://example.com',
            bookSourceName: 'example',
          ),
        ],
        'http://wap.ujxsw.org/##@鱼',
        (source) => source.bookSourceUrl,
      );

      expect(source, isNull);
    });

    test('matches a single same-host source after exact checks', () {
      final source = SourceUrlUtils.findByOrigin(
        [
          const BookSource(
            bookSourceUrl: 'https://example.com/source',
            bookSourceName: 'example',
          ),
        ],
        'https://example.com/old-source',
        (source) => source.bookSourceUrl,
      );

      expect(source?.bookSourceName, 'example');
    });

    test('does not guess when multiple same-host sources exist', () {
      final source = SourceUrlUtils.findByOrigin(
        [
          const BookSource(bookSourceUrl: 'https://example.com/a'),
          const BookSource(bookSourceUrl: 'https://example.com/b'),
        ],
        'https://example.com/old-source',
        (source) => source.bookSourceUrl,
      );

      expect(source, isNull);
    });
  });
}
