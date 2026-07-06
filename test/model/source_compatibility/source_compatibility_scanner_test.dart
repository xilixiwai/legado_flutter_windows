import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/source_compatibility/source_compatibility_scanner.dart';

void main() {
  group('SourceCompatibilityScanner', () {
    const scanner = SourceCompatibilityScanner();

    SourceCompatibilityFinding? find(
      SourceCompatibilityReport report,
      String id,
    ) {
      return report.findings.where((finding) => finding.id == id).firstOrNull;
    }

    test('detects supported URL, bodyJs, HTTP and dynamic explore features', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'demo',
        enabledCookieJar: true,
        loginUrl: '<js>return getHostUrl(java, source)</js>',
        exploreUrl:
            '@js:java.pushUI(java.newTitle("Rank"));java.pushUI(java.newUrl("Hot","/top/{{page}}/"));',
        searchUrl:
            r'''/search?q={{key}},{"method":"POST","bodyJs":"return java.ajax('/token')","headers":{"X-Test":"1"},"webView":true}''',
      );

      final report = scanner.scan(source);

      expect(
        find(report, 'url_template')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'url_options')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'inline_js_url')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'body_js')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'js_http_bridge')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'dynamic_explore_ui')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'webview_option')?.status,
        SourceCompatibilityStatus.partial,
      );
      expect(
        find(report, 'cookie_jar')?.status,
        SourceCompatibilityStatus.partial,
      );
      expect(
        find(report, 'login_flow')?.status,
        SourceCompatibilityStatus.partial,
      );
      expect(report.hasRisk, isTrue);
    });

    test('marks webJs and source variable APIs as unsupported', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'needs bridge',
        searchUrl:
            '/api,{"webJs":"return document.body.innerText","bodyJs":"return getVariable("token")"}',
        ruleContent: '@js:java.putVariable("token", "1"); java.saveArgs("a")',
      );

      final report = scanner.scan(source);

      expect(
        find(report, 'web_js')?.status,
        SourceCompatibilityStatus.unsupported,
      );
      expect(
        find(report, 'variable_api')?.status,
        SourceCompatibilityStatus.unsupported,
      );
      expect(
        find(report, 'args_api')?.status,
        SourceCompatibilityStatus.unsupported,
      );
      expect(report.actionItemCount, greaterThanOrEqualTo(3));
    });

    test('reports unknown java APIs without flagging known bridges', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'unknown api',
        ruleSearch:
            '@js:java.ajax("/api"); java.startBrowser("https://example.com")',
      );

      final report = scanner.scan(source);
      final unknown = find(report, 'unknown_java_api');

      expect(unknown?.status, SourceCompatibilityStatus.unknown);
      expect(unknown?.detail, contains('java.startBrowser'));
      expect(unknown?.detail, isNot(contains('java.ajax,')));
    });

    test('does not emit login finding when source has no login fields', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'plain',
        searchUrl: '/search?q={{key}}',
      );

      final report = scanner.scan(source);

      expect(find(report, 'login_flow'), isNull);
      expect(find(report, 'url_template'), isNotNull);
    });
  });
}
