import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_rule.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';

// Fixed Android reference: legado-jingshiro ae1c1622, AnalyzeRule.kt
// setBaseUrl:110-115 and setRedirectUrl:117-128 keep separate identities;
// getString:363-368 uses redirectUrl for nonempty links; JS bindings:836
// exposes the original baseUrl. Empty URL fallback remains PARSE-019 partial
// and is intentionally not expanded by these HTTP redirect tests.
void main() {
  const originalUrl = 'http://entry.example/catalog/entry.html';
  const finalUrl = 'https://cdn.example/books/42/index.html';
  const html = '<a href="../chapter.html">Chapter</a>';
  final hasJsRuntime = _canRunJsRuntime();

  group('AnalyzeRule original and redirect URL contexts', () {
    test('uses the original base when no response URL was supplied', () {
      final rule = AnalyzeRule(baseUrl: originalUrl)..setContent(html);

      expect(
        rule.getString('a@href', isUrl: true),
        'http://entry.example/chapter.html',
      );
    });

    test('resolves nonempty links against the final response URL', () {
      final rule = AnalyzeRule(baseUrl: originalUrl, redirectUrl: finalUrl)
        ..setContent(html);

      expect(
        rule.getString('a@href', isUrl: true),
        'https://cdn.example/books/chapter.html',
      );
      expect(rule.getString('a@href'), '../chapter.html');
    });

    test('data and invalid redirect values retain the last valid page', () {
      final rule = AnalyzeRule(baseUrl: originalUrl, redirectUrl: finalUrl)
        ..setContent(html);

      for (final invalid in [
        'data:text/html,<a href="wrong">payload</a>',
        'not a URL',
        'http://',
        'http://[invalid',
        '',
      ]) {
        rule.setRedirectUrl(invalid);
        expect(
          rule.getString('a@href', isUrl: true),
          'https://cdn.example/books/chapter.html',
          reason: invalid,
        );
      }
    });

    test(
      'content changes retain redirect context until explicitly replaced',
      () {
        final rule = AnalyzeRule(baseUrl: originalUrl, redirectUrl: finalUrl)
          ..setContent(html);

        rule.setContent('<a href="next.html">Next</a>');
        expect(
          rule.getString('a@href', isUrl: true),
          'https://cdn.example/books/42/next.html',
        );
        rule.setContent(html, baseUrl: 'http://other.example/new/entry.html');
        expect(
          rule.getString('a@href', isUrl: true),
          'https://cdn.example/books/chapter.html',
        );
        rule.setRedirectUrl('https://second.example/edition/page.html');
        expect(
          rule.getString('a@href', isUrl: true),
          'https://second.example/chapter.html',
        );
      },
    );

    test(
      'JS keeps original baseUrl while java.getString resolves final links',
      () {
        final rule = AnalyzeRule(baseUrl: originalUrl, redirectUrl: finalUrl)
          ..setContent(html);

        expect(rule.evalJS('baseUrl'), originalUrl);
        expect(
          rule.evalJS('java.getString("a@href", true)'),
          'https://cdn.example/books/chapter.html',
        );
        expect(
          rule.getString('@js:return java.getString("a@href", true);'),
          'https://cdn.example/books/chapter.html',
        );
        expect(
          rule.evalJS('''
java.setContent('<a href="next.html">Next</a>', 'http://other.example/new/entry.html');
java.getString('a@href', true);
'''),
          'https://cdn.example/books/42/next.html',
        );
      },
      skip: !hasJsRuntime ? 'Native JavaScript runtime unavailable' : false,
    );
  });
}

bool _canRunJsRuntime() {
  JsRuntime? runtime;
  try {
    runtime = JsRuntime.acquire();
    return runtime.evaluate('1 + 1').toString() == '2';
  } catch (_) {
    return false;
  } finally {
    if (runtime != null) JsRuntime.release(runtime);
  }
}
