import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/subscription/subscription_content_document.dart';

void main() {
  group('SubscriptionContentDocument', () {
    test('blacklist takes precedence over whitelist for article resources', () {
      final html = SubscriptionContentDocument.sanitizeHtml(
        content:
            '''<p>正文</p><img src="/keep.jpg"><img src="https://cdn.example.com/ad.jpg">''',
        baseUrl: 'https://example.com/article/1',
        contentWhitelist: 'https://example.com',
        contentBlacklist: '.*ad\\.jpg',
      );

      expect(html, contains('keep.jpg'));
      expect(html, isNot(contains('ad.jpg')));
    });

    test('whitelist removes resources outside allowed URL patterns', () {
      final html = SubscriptionContentDocument.sanitizeHtml(
        content:
            '''<img src="/keep.jpg"><iframe src="https://other.example/embed"></iframe>''',
        baseUrl: 'https://example.com/article/1',
        contentWhitelist: 'https://example.com',
      );

      expect(html, contains('keep.jpg'));
      expect(html, isNot(contains('other.example')));
    });

    test('builds a local document with source style and relative URL base', () {
      final document = SubscriptionContentDocument.build(
        content: '<p>正文</p>',
        baseUrl: 'https://example.com/article/1',
        style: 'p { color: red; }',
      );

      expect(document, contains('<base href="'));
      expect(document, contains('example.com'));
      expect(document, contains('p { color: red; }'));
      expect(document, contains('<p>正文</p>'));
    });
  });
}
