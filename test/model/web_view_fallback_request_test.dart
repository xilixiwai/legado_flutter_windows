import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/loader/web_view_loader.dart';
import 'package:legado_windows/model/web_view_fallback_request.dart';

void main() {
  const url = 'https://example.com/57/57935/10707.html';

  setUp(WebViewLoader.clearChallengeBlocks);
  tearDown(WebViewLoader.clearChallengeBlocks);

  Future<String?> Function() responds(String? value, {List<String>? calls}) {
    return () async {
      calls?.add('called');
      return value;
    };
  }

  group('WebViewFallbackRequest.fetch', () {
    test('书源未要求 WebView 时只走普通请求', () async {
      final webViewCalls = <String>[];

      final result = await WebViewFallbackRequest.fetch(
        useWebView: false,
        url: url,
        webViewAttempt: responds('<html>webview</html>', calls: webViewCalls),
        plainAttempt: responds('<html>plain</html>'),
      );

      expect(result, '<html>plain</html>');
      expect(webViewCalls, isEmpty);
    });

    test('WebView 取到内容时不再发普通请求', () async {
      final plainCalls = <String>[];

      final result = await WebViewFallbackRequest.fetch(
        useWebView: true,
        url: url,
        webViewAttempt: responds('<html>webview</html>'),
        plainAttempt: responds('<html>plain</html>', calls: plainCalls),
      );

      expect(result, '<html>webview</html>');
      expect(plainCalls, isEmpty);
    });

    test('WebView 返回 null 时回退普通请求', () async {
      final result = await WebViewFallbackRequest.fetch(
        useWebView: true,
        url: url,
        webViewAttempt: responds(null),
        plainAttempt: responds('<html>plain</html>'),
      );

      expect(result, '<html>plain</html>');
    });

    test('WebView 返回空串时回退普通请求', () async {
      final result = await WebViewFallbackRequest.fetch(
        useWebView: true,
        url: url,
        webViewAttempt: responds(''),
        plainAttempt: responds('<html>plain</html>'),
      );

      expect(result, '<html>plain</html>');
    });

    test('站点已知过不了无头安全验证时跳过 WebView 探测', () async {
      final webViewCalls = <String>[];
      WebViewLoader.markChallengeBlockedForTest(url);

      final result = await WebViewFallbackRequest.fetch(
        useWebView: true,
        url: 'https://example.com/57/57935/10708.html',
        webViewAttempt: responds('<html>webview</html>', calls: webViewCalls),
        plainAttempt: responds('<html>plain</html>'),
      );

      expect(result, '<html>plain</html>');
      expect(webViewCalls, isEmpty, reason: '同一站点不应再付探测代价');
    });

    test('用户中途退出导致取消时不回退普通请求', () async {
      final plainCalls = <String>[];

      final result = await WebViewFallbackRequest.fetch(
        useWebView: true,
        url: url,
        webViewAttempt: () async {
          WebViewLoader.cancelAll();
          return null;
        },
        plainAttempt: responds('<html>plain</html>', calls: plainCalls),
      );

      expect(result, isNull);
      expect(plainCalls, isEmpty, reason: '取消是用户主动放弃，不应重新联网');
    });
  });

  group('WebViewLoader.isChallengeBlocked', () {
    test('未标记的站点不被拦截', () {
      expect(WebViewLoader.isChallengeBlocked(url), isFalse);
    });

    test('标记后同主机的其他章节地址同样被拦截', () {
      WebViewLoader.markChallengeBlockedForTest(url);

      expect(
        WebViewLoader.isChallengeBlocked('https://example.com/29/29565/1.html'),
        isTrue,
      );
    });

    test('标记不影响其他主机', () {
      WebViewLoader.markChallengeBlockedForTest(url);

      expect(
        WebViewLoader.isChallengeBlocked('https://other.com/29/29565/1.html'),
        isFalse,
      );
    });

    test('非 HTTP 地址不会被误标记', () {
      WebViewLoader.markChallengeBlockedForTest('not a url');

      expect(WebViewLoader.isChallengeBlocked('not a url'), isFalse);
    });
  });
}
