import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';

void main() {
  tearDown(() {
    SourceCookieStore.replaceAll({});
    SourceCookieStore.clearPersistence();
  });

  test('returns exact host cookie', () {
    SourceCookieStore.save('example.com', 'sid=1');

    expect(SourceCookieStore.cookieForUrl('https://example.com/book'), 'sid=1');
  });

  test('returns parent domain cookie for subdomain', () {
    SourceCookieStore.save('.example.com', 'sid=1');

    expect(
      SourceCookieStore.cookieForUrl('https://m.example.com/book'),
      'sid=1',
    );
  });

  test('ignores empty cookie values', () {
    SourceCookieStore.save('example.com', '  ');

    expect(SourceCookieStore.cookieForUrl('https://example.com/book'), isNull);
  });

  test('gets and puts cookie by url and key', () {
    SourceCookieStore.save('example.com', 'sid=1; theme=dark');

    expect(SourceCookieStore.getCookie('https://example.com/book', 'sid'), '1');

    SourceCookieStore.putCookie('https://example.com/book', 'token', 'abc');

    expect(
      SourceCookieStore.cookieForUrl('https://example.com/book'),
      'sid=1; theme=dark; token=abc',
    );
    expect(
      SourceCookieStore.getCookie('https://m.example.com/book', 'token'),
      'abc',
    );
  });

  test('removes cookie key when value is empty', () {
    SourceCookieStore.save('example.com', 'sid=1; token=abc');

    SourceCookieStore.putCookie('https://example.com/book', 'token', '');

    expect(SourceCookieStore.cookieForUrl('https://example.com/book'), 'sid=1');
  });

  test('persists saved and removed cookies through callbacks', () async {
    final saved = <String, String>{};
    final deleted = <String>[];
    SourceCookieStore.attachPersistence(
      save: (host, cookie) async {
        saved[host] = cookie;
      },
      delete: (host) async {
        deleted.add(host);
      },
    );

    SourceCookieStore.save('https://example.com', 'sid=1');
    SourceCookieStore.putCookie('https://example.com/book', 'token', 'abc');
    SourceCookieStore.putCookie('https://example.com/book', 'sid', '');
    SourceCookieStore.putCookie('https://example.com/book', 'token', '');
    await Future<void>.delayed(Duration.zero);

    expect(saved['example.com'], 'token=abc');
    expect(deleted, contains('example.com'));
    expect(SourceCookieStore.cookieForUrl('https://example.com/book'), isNull);
  });
}
