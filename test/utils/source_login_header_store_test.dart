import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

void main() {
  tearDown(() {
    SourceCookieStore.replaceAll({});
    SourceCookieStore.clearPersistence();
    SourceLoginHeaderStore.replaceAll({});
  });

  group('SourceLoginHeaderStore', () {
    test('parses JSON and JS object headers', () {
      expect(
        SourceLoginHeaderStore.parseHeaders('{"Authorization":"Bearer a"}'),
        {'Authorization': 'Bearer a'},
      );
      expect(
        SourceLoginHeaderStore.parseHeaders('{Cookie: sid=1, Token: abc}'),
        {'Cookie': 'sid=1', 'Token': 'abc'},
      );
    });

    test('parses plain header text', () {
      expect(SourceLoginHeaderStore.parseHeaders('Cookie: sid=1\nX-Test: ok'), {
        'Cookie': 'sid=1',
        'X-Test': 'ok',
      });
    });

    test('returns headers by source host and syncs cookie', () {
      SourceLoginHeaderStore.saveInMemory('https://example.com', {
        'Cookie': 'sid=1',
        'Authorization': 'Bearer a',
      });

      expect(
        SourceLoginHeaderStore.headersForUrl('https://m.example.com/book'),
        {'Cookie': 'sid=1', 'Authorization': 'Bearer a'},
      );
      expect(
        SourceCookieStore.cookieForUrl('https://example.com/book'),
        'sid=1',
      );
    });
  });
}
