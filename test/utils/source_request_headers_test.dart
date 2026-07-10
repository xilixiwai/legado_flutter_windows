import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';
import 'package:legado_windows/utils/source_request_headers.dart';

void main() {
  group('SourceRequestHeaders', () {
    setUp(() {
      SourceCookieStore.replaceAll({});
      SourceCookieStore.clearPersistence();
      SourceLoginHeaderStore.replaceAll({});
    });

    test('injects saved cookie regardless of cookie jar switch', () {
      SourceCookieStore.save('example.com', 'sid=1');

      expect(
        SourceRequestHeaders.withCookie(
          headers: const {},
          url: 'https://example.com/book',
        ),
        containsPair('Cookie', 'sid=1'),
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

    test('strips proxy metadata before sending HTTP headers', () {
      final headers = SourceRequestHeaders.withCookie(
        headers: const {'User-Agent': 'UA', 'proxy': 'http://127.0.0.1:7890'},
        url: 'https://example.com/book',
      );

      expect(headers['User-Agent'], 'UA');
      expect(headers.containsKey('proxy'), isFalse);
    });

    test(
      'extracts proxy metadata and strips it from direct request headers',
      () {
        const rawHeaders = {
          'User-Agent': 'UA',
          'proxy': 'http://127.0.0.1:7890',
        };

        final cleanHeaders = SourceRequestHeaders.withoutMetadata(rawHeaders);

        expect(
          SourceRequestHeaders.proxyFromMetadata(rawHeaders),
          'http://127.0.0.1:7890',
        );
        expect(cleanHeaders, {'User-Agent': 'UA'});
      },
    );

    test('injects saved login headers without overriding explicit headers', () {
      SourceLoginHeaderStore.saveInMemory('https://example.com', {
        'Authorization': 'Bearer saved',
        'X-Login-Token': 'saved-token',
      });

      final headers = SourceRequestHeaders.withCookie(
        headers: const {'Authorization': 'Bearer manual'},
        url: 'https://example.com/book',
      );

      expect(headers['Authorization'], 'Bearer manual');
      expect(headers['X-Login-Token'], 'saved-token');
    });
  });
}
