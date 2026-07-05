import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';

void main() {
  tearDown(() {
    SourceCookieStore.replaceAll({});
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
}
