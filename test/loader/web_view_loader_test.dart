import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/loader/web_view_loader.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:webview_windows/webview_windows.dart';

void main() {
  group('WebViewLoader usable content detection', () {
    test('accepts text content with residual challenge scripts', () {
      final html = '''
        <html>
          <body>
            <div class="page-content">
              <p>This is already the real chapter body. It has enough readable
              text for the parser, even though the page still keeps a residual
              Cloudflare script after the content.</p>
            </div>
            <script src="/cdn-cgi/challenge-platform/h/b/orchestrate/jsch/v1"></script>
          </body>
        </html>
      ''';

      expect(WebViewLoader.hasUsablePageContentForTest(html), isTrue);
    });

    test('accepts image chapter content', () {
      final html = '''
        <html>
          <body>
            <div class="page-content">
              <img src="/toimg/data/2026/07/09/chapter-1.png">
            </div>
          </body>
        </html>
      ''';

      expect(WebViewLoader.hasUsablePageContentForTest(html), isTrue);
    });

    test('rejects pure challenge pages', () {
      final html = '''
        <html>
          <body>
            <script src="/cdn-cgi/challenge-platform/h/b/orchestrate/jsch/v1"></script>
            <p>Enable JavaScript and cookies to continue</p>
          </body>
        </html>
      ''';

      expect(WebViewLoader.hasUsablePageContentForTest(html), isFalse);
    });
  });

  group('WebViewLoader request cookie synchronization', () {
    tearDown(() {
      SourceCookieStore.remove('example.com', persist: false);
    });

    test('prefers the request Cookie header over the shared cookie store', () {
      SourceCookieStore.save(
        'example.com',
        'cf_clearance=stale',
        persist: false,
      );

      expect(
        WebViewLoader.requestCookieForTest({
          'cookie': 'cf_clearance=fresh; session=abc',
        }, 'https://example.com/chapter/1'),
        'cf_clearance=fresh; session=abc',
      );
    });

    test('falls back to the shared cookie store when no header is present', () {
      SourceCookieStore.save(
        'example.com',
        'cf_clearance=saved',
        persist: false,
      );

      expect(
        WebViewLoader.requestCookieForTest(
          const {},
          'https://www.example.com/chapter/1',
        ),
        'cf_clearance=saved',
      );
    });

    test('builds WebView2 cookie parameters without truncating values', () {
      expect(
        webviewCookieParamsForTest(
          'https://example.com/chapter/1',
          'cf_clearance=token==; session=abc; invalid',
        ),
        {
          'cookies': [
            {
              'name': 'cf_clearance',
              'value': 'token==',
              'url': 'https://example.com/chapter/1',
              'path': '/',
              'secure': true,
            },
            {
              'name': 'session',
              'value': 'abc',
              'url': 'https://example.com/chapter/1',
              'path': '/',
              'secure': true,
            },
          ],
        },
      );
    });
  });

  group('WebViewLoader resource hints', () {
    test('normalizes and filters collected resource urls', () {
      final urls = WebViewLoader.normalizeResourceUrlResultForTest([
        'https://cdn.example.com/video/1.m3u8',
        ' https://cdn.example.com/video/1.m3u8 ',
        '/images/page-1.webp?token=1',
        'javascript:void(0)',
        'https://cdn.example.com/app.js',
        'data:image/png;base64,AAAA',
      ]);

      expect(urls, [
        'https://cdn.example.com/video/1.m3u8',
        '/images/page-1.webp?token=1',
        'data:image/png;base64,AAAA',
      ]);
    });

    test('normalizes JSON string resource results', () {
      final urls = WebViewLoader.normalizeResourceUrlResultForTest(
        '["//cdn.example.com/a.mp4","../image/002.avif"]',
      );

      expect(urls, ['//cdn.example.com/a.mp4', '../image/002.avif']);
    });

    test('normalizes object resource entries from collector', () {
      final urls = WebViewLoader.normalizeResourceUrlResultForTest([
        {
          'name': 'https://media.example.com/play?id=1&format=m3u8',
          'initiatorType': 'fetch',
        },
        {
          'url': 'https://api.example.com/chapter?id=1',
          'initiatorType': 'fetch',
        },
        {'src': '//img.example.com/image?id=1&type=webp', 'tagName': 'img'},
      ]);

      expect(urls, [
        'https://media.example.com/play?id=1&format=m3u8',
        '//img.example.com/image?id=1&type=webp',
      ]);
    });

    test('accepts extensionless media URLs and filters unrelated APIs', () {
      final urls = WebViewLoader.normalizeResourceUrlResultForTest([
        'https://vod.example.com/play?id=9',
        'https://img.example.com/toimg?id=8',
        'https://api.example.com/user?id=7',
        'https://example.com/read/chapter.html',
      ]);

      expect(urls, [
        'https://vod.example.com/play?id=9',
        'https://img.example.com/toimg?id=8',
      ]);
    });

    test('appends resource hints as invisible html comment', () {
      final content = WebViewLoader.appendResourceHintsForTest(
        '<html><body><p>正文</p></body></html>',
        ['https://cdn.example.com/video/1.m3u8'],
      );

      expect(content, contains('LEGADO_WEBVIEW_RESOURCES'));
      expect(content, contains('https://cdn.example.com/video/1.m3u8'));
      expect(content, contains('<p>正文</p>'));
    });

    test('normalizes injected request sniffer entries', () {
      final urls = WebViewLoader.normalizeResourceUrlResultForTest([
        {'url': 'https://cdn.example.com/hls/play?id=1', 'type': 'fetch'},
        {
          'url': 'https://api.example.com/profile?id=1',
          'type': 'xmlhttprequest',
        },
        {'url': 'https://img.example.com/toimg/001', 'type': 'image'},
      ]);

      expect(urls, [
        'https://cdn.example.com/hls/play?id=1',
        'https://img.example.com/toimg/001',
      ]);
    });
  });

  group('WebViewLoader proxy arguments', () {
    test('builds safe WebView2 proxy arguments', () {
      expect(
        WebViewLoader.proxyArgumentsForTest('127.0.0.1:7890'),
        '--proxy-server=http://127.0.0.1:7890',
      );
      expect(
        WebViewLoader.proxyArgumentsForTest('socks5://127.0.0.1:1080'),
        '--proxy-server=socks5://127.0.0.1:1080',
      );
      expect(
        WebViewLoader.proxyArgumentsForTest('direct'),
        '--no-proxy-server',
      );
    });

    test('rejects unsafe or unsupported proxy arguments', () {
      expect(
        WebViewLoader.proxyArgumentsForTest(
          '127.0.0.1:7890 --disable-web-security',
        ),
        isNull,
      );
      expect(WebViewLoader.proxyArgumentsForTest('ftp://127.0.0.1:21'), isNull);
      expect(
        WebViewLoader.proxyArgumentsForTest('http://user@127.0.0.1:7890'),
        isNull,
      );
    });
  });

  group('WebViewLoader webJs settling', () {
    test('clamps post-webJs DOM settling timeout', () {
      expect(
        WebViewLoader.postWebJsSettleTimeoutForTest(
          const Duration(milliseconds: 100),
        ),
        const Duration(milliseconds: 1500),
      );
      expect(
        WebViewLoader.postWebJsSettleTimeoutForTest(
          const Duration(seconds: 10),
        ),
        const Duration(seconds: 5),
      );
      expect(
        WebViewLoader.postWebJsSettleTimeoutForTest(
          const Duration(milliseconds: 2600),
        ),
        const Duration(milliseconds: 2600),
      );
    });

    test('keeps a minimum DOM observation window', () {
      expect(
        WebViewLoader.minDomObserveDurationForTest(
          const Duration(milliseconds: 100),
        ),
        const Duration(milliseconds: 500),
      );
      expect(
        WebViewLoader.minDomObserveDurationForTest(const Duration(seconds: 5)),
        const Duration(seconds: 1),
      );
    });

    test('wraps webJs with promise-aware result capture', () {
      final script = WebViewLoader.wrapWebJsForTest(
        "return Promise.resolve('<main>正文</main>')",
      );

      expect(script, contains('__legadoWebJsResult'));
      expect(script, contains('typeof value.then'));
      expect(script, contains('value.then(function(resolved)'));
      expect(script, contains('.catch(function(error)'));
      expect(script, contains("return Promise.resolve('<main>正文</main>')"));
    });

    test('clamps webJs promise wait timeout', () {
      expect(
        WebViewLoader.webJsExecutionTimeoutForTest(
          const Duration(milliseconds: 100),
        ),
        const Duration(seconds: 3),
      );
      expect(
        WebViewLoader.webJsExecutionTimeoutForTest(const Duration(seconds: 20)),
        const Duration(seconds: 8),
      );
      expect(
        WebViewLoader.webJsExecutionTimeoutForTest(const Duration(seconds: 5)),
        const Duration(seconds: 5),
      );
    });

    test('decodes webJs async result state from script response', () {
      final state = WebViewLoader.decodeWebJsResultStateForTest(
        r'"{\"done\":true,\"value\":\"<p>正文</p>\",\"error\":null}"',
      );

      expect(state.done, isTrue);
      expect(state.value, '<p>正文</p>');
      expect(state.error, isNull);
    });

    test('falls back to raw value when webJs state is not JSON', () {
      final state = WebViewLoader.decodeWebJsResultStateForTest('plain text');

      expect(state.done, isTrue);
      expect(state.value, 'plain text');
    });
  });

  group('WebViewLoader 浏览器错误页识别', () {
    test('识别 Edge/Chromium 网络错误页', () {
      const html = '''
        <body>
          <div id="content">
            <div id="main-frame-error" class="interstitial-wrapper ">
              <div class="icon icon-elixir-thinking"></div>
              <div class="error-code">ERR_CONNECTION_CLOSED</div>
            </div>
          </div>
          <script>var loadTimeDataRaw = {"errorCode":"ERR_CONNECTION_CLOSED"};</script>
        </body>
      ''';

      expect(WebViewLoader.isBrowserErrorPageForTest(html), isTrue);
    });

    test('识别子框架错误页', () {
      const html = '''
        <body>
          <div id="sub-frame-error">
            <div id="sub-frame-error-details">关闭了连接。</div>
          </div>
          <script>var loadTimeDataRaw = {"errorCode":"ERR_FAILED"};</script>
        </body>
      ''';

      expect(WebViewLoader.isBrowserErrorPageForTest(html), isTrue);
    });

    test('正常正文页不会被误判', () {
      const html = '''
        <html><body>
          <div class="page-content">
            <p>这是真正的正文内容，足够长以便解析器判定可用。</p>
          </div>
          <div class="chapterPages"><a href="/read/1_2.html">下一页</a></div>
        </body></html>
      ''';

      expect(WebViewLoader.isBrowserErrorPageForTest(html), isFalse);
    });

    test('仅出现 interstitial-wrapper 不足以判定', () {
      const html = '''
        <html><body>
          <div class="interstitial-wrapper">站点自己的排版容器</div>
          <div class="page-content"><p>正文</p></div>
        </body></html>
      ''';

      expect(WebViewLoader.isBrowserErrorPageForTest(html), isFalse);
    });
  });
}
