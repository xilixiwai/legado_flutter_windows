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

  group('merge', () {
    test('浏览器 jar 的子集视图不会冲掉书源登录 cookie', () {
      SourceCookieStore.save(
        'example.com',
        'PHPSESSID=login-session; cf_clearance=old',
        persist: false,
      );

      // 无头 WebView 新建后只知道站点刚下发的验证 cookie。
      SourceCookieStore.merge(
        'example.com',
        'cf_clearance=fresh',
        persist: false,
      );

      final cookie = SourceCookieStore.cookieForUrl('https://example.com/x');
      expect(cookie, contains('PHPSESSID=login-session'));
      expect(cookie, contains('cf_clearance=fresh'));
    });

    test('同名 cookie 以新观测到的值为准', () {
      SourceCookieStore.save('example.com', 'sid=old', persist: false);
      SourceCookieStore.merge('example.com', 'sid=new', persist: false);

      expect(SourceCookieStore.cookieForUrl('https://example.com'), 'sid=new');
    });

    test('合并会修掉此前存下的重复同名 cookie', () {
      SourceCookieStore.save(
        'example.com',
        'cf_clearance=a; sid=1; cf_clearance=a',
        persist: false,
      );

      SourceCookieStore.merge('example.com', 'sid=1', persist: false);

      final cookie =
          SourceCookieStore.cookieForUrl('https://example.com') ?? '';
      expect('cf_clearance='.allMatches(cookie).length, 1);
      expect(cookie, contains('sid=1'));
    });

    test('空 cookie 不清空已存内容', () {
      SourceCookieStore.save('example.com', 'sid=1', persist: false);
      SourceCookieStore.merge('example.com', '   ', persist: false);

      expect(SourceCookieStore.cookieForUrl('https://example.com'), 'sid=1');
    });

    test('合并结果会被持久化', () async {
      final saved = <String, String>{};
      SourceCookieStore.attachPersistence(
        save: (host, cookie) async {
          saved[host] = cookie;
        },
      );

      SourceCookieStore.save('example.com', 'PHPSESSID=x', persist: false);
      SourceCookieStore.merge('example.com', 'cf_clearance=y');
      await Future<void>.delayed(Duration.zero);

      expect(saved['example.com'], contains('PHPSESSID=x'));
      expect(saved['example.com'], contains('cf_clearance=y'));
    });
  });

  group('mergeCookieStrings', () {
    test('第二个参数按名覆盖第一个', () {
      expect(
        SourceCookieStore.mergeCookieStrings('a=1; b=2', 'b=3; c=4'),
        'a=1; b=3; c=4',
      );
    });

    test('允许任一侧为空', () {
      expect(SourceCookieStore.mergeCookieStrings(null, 'a=1'), 'a=1');
      expect(SourceCookieStore.mergeCookieStrings('a=1', null), 'a=1');
      expect(SourceCookieStore.mergeCookieStrings(null, null), '');
    });
  });
}
