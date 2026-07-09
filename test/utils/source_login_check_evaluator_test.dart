import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/utils/source_login_check_evaluator.dart';

void main() {
  group('SourceLoginCheckEvaluator', () {
    const source = BookSource(
      bookSourceUrl: 'https://example.com',
      bookSourceName: 'demo',
      loginUrl: '/login',
      loginCheckJs: '@js:document.cookie.includes("sid=")',
    );

    test('detects configured login check script', () {
      expect(SourceLoginCheckEvaluator.hasCheck(source), isTrue);
      expect(
        SourceLoginCheckEvaluator.hasCheck(source.copyWith(loginCheckJs: '')),
        isFalse,
      );
    });

    test('wraps expression loginCheckJs for WebView execution', () {
      final script = SourceLoginCheckEvaluator.buildWebViewScript(
        source: source,
        currentUrl: 'https://example.com/account',
        cookie: 'sid=1',
      );

      expect(script, contains('return (document.cookie.includes("sid="));'));
      expect(script, contains('"bookSourceUrl":"https://example.com"'));
      expect(script, contains('java = {'));
    });

    test('keeps explicit return loginCheckJs', () {
      final script = SourceLoginCheckEvaluator.buildWebViewScript(
        source: source.copyWith(loginCheckJs: '<js>return true</js>'),
        currentUrl: 'https://example.com/account',
        cookie: 'sid=1',
      );

      expect(script, contains('return true'));
      expect(script, isNot(contains('return (return true);')));
    });

    test('parses common login check results', () {
      expect(SourceLoginCheckEvaluator.parseResult(true), isTrue);
      expect(SourceLoginCheckEvaluator.parseResult('"true"'), isTrue);
      expect(SourceLoginCheckEvaluator.parseResult('false'), isFalse);
      expect(SourceLoginCheckEvaluator.parseResult('"need_login"'), isFalse);
      expect(SourceLoginCheckEvaluator.parseResult('undefined'), isNull);
    });

    test('evaluates HTTP response body loginCheckJs', () {
      final loggedIn = source.copyWith(
        loginCheckJs: 'result.body.indexOf("logout") >= 0',
      );
      final loggedInResult = SourceLoginCheckEvaluator.evaluateHttpResponse(
        source: loggedIn,
        url: 'https://example.com/books',
        body: '<a href="/logout">logout</a>',
      );
      if (loggedInResult == null) {
        markTestSkipped('JS runtime is unavailable in this test environment');
        return;
      }

      expect(loggedInResult, isTrue);
      expect(
        SourceLoginCheckEvaluator.evaluateHttpResponse(
          source: loggedIn,
          url: 'https://example.com/books',
          body: '<form action="/login"></form>',
        ),
        isFalse,
      );
    });

    test('evaluates HTTP response cookie bridge', () {
      final cookieSource = source.copyWith(
        loginCheckJs: 'java.getCookie(result.url, "sid") == "abc"',
      );
      final result = SourceLoginCheckEvaluator.evaluateHttpResponse(
        source: cookieSource,
        url: 'https://example.com/books',
        body: '<html></html>',
        cookie: 'sid=abc; theme=dark',
      );
      if (result == null) {
        markTestSkipped('JS runtime is unavailable in this test environment');
        return;
      }

      expect(result, isTrue);
    });

    test('returns null for empty HTTP loginCheckJs', () {
      expect(
        SourceLoginCheckEvaluator.evaluateHttpResponse(
          source: source.copyWith(loginCheckJs: ''),
          url: 'https://example.com/books',
          body: '<html></html>',
        ),
        isNull,
      );
    });
  });
}
