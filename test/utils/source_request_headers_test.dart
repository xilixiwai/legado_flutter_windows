import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_request_headers.dart';

void main() {
  group('SourceRequestHeaders', () {
    setUp(() {
      SourceCookieStore.replaceAll({});
    });

    test('injects cookie only when cookie jar is enabled', () {
      SourceCookieStore.save('example.com', 'sid=1');

      expect(
        SourceRequestHeaders.withCookie(
          headers: const {},
          url: 'https://example.com/book',
        ),
        isNot(containsPair('Cookie', 'sid=1')),
      );

      expect(
        SourceRequestHeaders.withCookie(
          headers: const {},
          url: 'https://example.com/book',
          enabledCookieJar: true,
        ),
        containsPair('Cookie', 'sid=1'),
      );
    });

    test('does not override explicit cookie header', () {
      SourceCookieStore.save('example.com', 'sid=1');

      final headers = SourceRequestHeaders.withCookie(
        headers: const {'cookie': 'manual=1'},
        url: 'https://example.com/book',
        enabledCookieJar: true,
      );

      expect(headers['cookie'], 'manual=1');
      expect(headers.containsKey('Cookie'), isFalse);
    });

    test('matches request url host instead of unrelated source host', () {
      SourceCookieStore.save('source.example', 'source=1');
      SourceCookieStore.save('api.example', 'api=1');

      final headers = SourceRequestHeaders.withCookie(
        headers: const {},
        url: 'https://api.example/list',
        enabledCookieJar: true,
      );

      expect(headers['Cookie'], 'api=1');
    });
  });
}
