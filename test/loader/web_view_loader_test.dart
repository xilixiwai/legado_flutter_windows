import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/loader/web_view_loader.dart';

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
}
