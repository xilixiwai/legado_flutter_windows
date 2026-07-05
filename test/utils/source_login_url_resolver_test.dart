import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/source_login_url_resolver.dart';

void main() {
  group('SourceLoginUrlResolver', () {
    const sourceUrl = 'https://bz888888888.com/path/index.html';

    test('keeps absolute login url', () {
      expect(
        SourceLoginUrlResolver.resolve(
          loginUrl: 'https://example.com/login',
          sourceUrl: sourceUrl,
        ),
        'https://example.com/login',
      );
    });

    test('resolves relative login url against source url', () {
      expect(
        SourceLoginUrlResolver.resolve(
          loginUrl: '/login',
          sourceUrl: sourceUrl,
        ),
        'https://bz888888888.com/login',
      );
    });

    test('resolves getHostUrl login script to source host', () {
      const loginJs = '''
const login = () => {
  return getHostUrl(java,source)
}
''';

      expect(
        SourceLoginUrlResolver.resolve(loginUrl: loginJs, sourceUrl: sourceUrl),
        'https://bz888888888.com',
      );
    });

    test('resolves returned url from login script', () {
      expect(
        SourceLoginUrlResolver.resolve(
          loginUrl: "@js:function login(){ return '/account/login' }",
          sourceUrl: sourceUrl,
        ),
        'https://bz888888888.com/account/login',
      );
    });

    test('does not turn unsupported scripts into relative urls', () {
      expect(
        SourceLoginUrlResolver.resolve(
          loginUrl: 'const login = () => source.login()',
          sourceUrl: sourceUrl,
        ),
        isNull,
      );
    });
  });
}
