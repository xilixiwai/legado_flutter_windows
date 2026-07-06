import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/url_utils.dart';

void main() {
  group('UrlUtils.absolute', () {
    test('resolves normal relative urls', () {
      expect(
        UrlUtils.absolute('/book/1', 'https://example.com/list/index.html'),
        'https://example.com/book/1',
      );
      expect(
        UrlUtils.absolute(
          'chapter.html',
          'https://example.com/book/index.html',
        ),
        'https://example.com/book/chapter.html',
      );
    });

    test('keeps template markers readable', () {
      expect(
        UrlUtils.absolute('/top/allvisit_{{page}}/', 'https://example.com'),
        'https://example.com/top/allvisit_{{page}}/',
      );
    });

    test('keeps Legado url options outside resolved relative path', () {
      const rule =
          '/api/cate/,{"method":"POST","body":"{\\"page\\":{{page}}}"}';

      expect(
        UrlUtils.absolute(rule, 'https://example.com/root/index.html'),
        'https://example.com/api/cate/,{"method":"POST","body":"{\\"page\\":{{page}}}"}',
      );
    });

    test('resolves protocol-relative urls with base scheme', () {
      expect(
        UrlUtils.absolute('//cdn.example.com/a.jpg', 'http://example.com'),
        'http://cdn.example.com/a.jpg',
      );
    });

    test('preserves dynamic script rules and special schemes', () {
      const values = [
        '@js:return "/book"',
        'js:return "/book"',
        '<js>return "/book"</js>',
        'javascript:void(0)',
        'data:image/png;base64,abc',
        'yuedu://booksource/importonline?src=https://example.com/s.json',
        'legado://booksource/importonline?src=https://example.com/s.json',
      ];

      for (final value in values) {
        expect(UrlUtils.absolute(value, 'https://example.com'), value);
      }
    });
  });
}
