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
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'login_flow')?.status,
        SourceCompatibilityStatus.partial,
      );
      expect(report.hasRisk, isTrue);
    });

    test('marks webJs partial and source state APIs supported', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'needs bridge',
        exploreUrl:
            '@js:infoMap.put("token", "1"); infoMap.save(); java.pushUI(java.newUrl("A", "/a"))',
        searchUrl:
            '/api,{"webJs":"return document.body.innerText","bodyJs":"return getVariable("token")"}',
        ruleContent:
            '@js:java.putVariable("token", "1"); java.saveArgs("a"); java.putCookie(source.bookSourceUrl, "sid", "1")',
      );

      final report = scanner.scan(source);

      expect(find(report, 'web_js')?.status, SourceCompatibilityStatus.partial);
      expect(
        find(report, 'variable_api')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'args_api')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'info_map')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'js_cookie_api')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(report.actionItemCount, greaterThanOrEqualTo(2));
    });

    test('detects source-project toc and content rule gaps precisely', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'advanced rules',
        loginCheckJs: 'return result.body.indexOf("login") < 0',
        ruleToc:
            '{"chapterList":".item","chapterName":"a@text","chapterUrl":"a@href","preUpdateJs":"book.putVariable(\\"x\\",\\"1\\")","formatJs":"title + index","isVolume":".volume@text"}',
        ruleContent:
            '{"title":"h1@text","content":"#content@html","replaceRegex":"##广告##","sourceRegex":"videoUrl=(.*?)&","payAction":"login"}',
      );

      final report = scanner.scan(source);

      expect(
        find(report, 'login_check_runtime')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'toc_pre_update_js')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'toc_format_js')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'toc_volume_rule')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'content_source_regex')?.status,
        SourceCompatibilityStatus.partial,
      );
      expect(
        find(report, 'content_replace_regex')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'content_title_rule')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'content_pay_action')?.status,
        SourceCompatibilityStatus.partial,
      );
    });

    test('detects JSoup selector syntax gaps before runtime parsing', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'selector edge cases',
        ruleSearch:
            '{"bookList":".book-list.1@li","name":"tag.a!0@text","bookUrl":"tag.a[0,2,-1]@href"}',
        ruleToc:
            '{"chapterList":"[0]@li","chapterName":"tag.a:0:3@text","chapterUrl":"a@href"}',
        ruleContent:
            '{"content":"#content@html","imageDecode":"java.base64Decode(result)"}',
        coverDecodeJs: 'return result;',
      );

      final report = scanner.scan(source);

      expect(
        find(report, 'jsoup_legacy_dot_index')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'jsoup_legacy_exclude_index')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'jsoup_legacy_colon_index')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'jsoup_bracket_multi_index')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'jsoup_root_index_selector')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'content_image_decode')?.status,
        SourceCompatibilityStatus.partial,
      );
      expect(
        find(report, 'cover_decode_js')?.status,
        SourceCompatibilityStatus.supported,
      );
    });

    test('detects documented dynamic header and rule variable risks', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'dynamic metadata',
        header:
            '{"User-Agent":"{{java.get(\\"ua\\")}}","proxy":"http://127.0.0.1:7890"}',
        ruleBookInfo:
            '@put:{"token":"#token@text"}\n.name@text##@get:{token}##',
      );

      final report = scanner.scan(source);

      expect(
        find(report, 'header_js_rule')?.status,
        SourceCompatibilityStatus.supported,
      );
      expect(
        find(report, 'header_proxy_option')?.status,
        SourceCompatibilityStatus.partial,
      );
      expect(
        find(report, 'rule_put_get')?.status,
        SourceCompatibilityStatus.supported,
      );
    });

    test('reports browser bridge without flagging known java APIs', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'unknown api',
        ruleSearch:
            '@js:java.ajax("/api"); java.startBrowser("https://example.com")',
      );

      final report = scanner.scan(source);
      final unknown = find(report, 'unknown_java_api');

      expect(
        find(report, 'browser_bridge')?.status,
        SourceCompatibilityStatus.partial,
      );
      expect(unknown, isNull);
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
