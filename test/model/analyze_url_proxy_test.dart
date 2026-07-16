import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/analyze_url.dart';
import 'package:legado_windows/model/dio_helper.dart';

void main() {
  group('AnalyzeUrl proxy option', () {
    test('strips proxy from header map and keeps proxy metadata', () {
      final analyzeUrl = AnalyzeUrl(
        rawUrl: 'https://example.com/book',
        headerMap: const {'User-Agent': 'UA', 'proxy': 'http://127.0.0.1:7890'},
      );

      expect(analyzeUrl.headers.containsKey('proxy'), isFalse);
      expect(analyzeUrl.proxy, 'http://127.0.0.1:7890');
    });

    test('reads proxy from URL options without sending it as a header', () {
      final analyzeUrl = AnalyzeUrl(
        rawUrl:
            'https://example.com/book,{"proxy":"127.0.0.1:7890","headers":{"X-Test":"ok"}}',
      );

      expect(analyzeUrl.headers['X-Test'], 'ok');
      expect(analyzeUrl.headers.containsKey('proxy'), isFalse);
      expect(analyzeUrl.proxy, '127.0.0.1:7890');
    });

    test('normalizes HTTP proxy config for Dio', () {
      expect(
        DioHelper.proxyConfigForTest('http://127.0.0.1:7890'),
        'PROXY 127.0.0.1:7890',
      );
      expect(
        DioHelper.proxyConfigForTest('127.0.0.1:7890'),
        'PROXY 127.0.0.1:7890',
      );
      expect(DioHelper.proxyConfigForTest('direct'), 'DIRECT');
      expect(DioHelper.proxyConfigForTest('socks5://127.0.0.1:7890'), isNull);
    });
  });
}
