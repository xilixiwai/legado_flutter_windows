import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_by_xpath.dart';

void main() {
  final html = '''
  <html>
  <body>
    <div id="content">
      <h1 class="title">Main Title</h1>
      <p class="text">First paragraph</p>
      <p class="text">Second paragraph</p>
      <ul>
        <li>Item 1</li>
        <li>Item 2</li>
        <li>Item 3</li>
      </ul>
      <a href="https://example.com">Link</a>
    </div>
    <div id="footer">
      <p>Footer text</p>
    </div>
  </body>
  </html>
  ''';

  group('AnalyzeByXPath', () {
    group('getStringList', () {
      test('simple xpath', () {
        final analyzer = AnalyzeByXPath(html);
        final result = analyzer.getStringList('//li/text()');
        expect(result.length, 3);
        expect(result[0], 'Item 1');
      });

      test('xpath with class', () {
        final analyzer = AnalyzeByXPath(html);
        final result = analyzer.getStringList('//p[@class="text"]/text()');
        expect(result.length, 2);
        expect(result[0], 'First paragraph');
      });

      test('xpath with id', () {
        final analyzer = AnalyzeByXPath(html);
        final result = analyzer.getStringList('//div[@id="content"]/h1/text()');
        expect(result, ['Main Title']);
      });

      test('empty rule returns empty', () {
        final analyzer = AnalyzeByXPath(html);
        expect(analyzer.getStringList(''), isEmpty);
      });

      test('invalid xpath returns empty', () {
        final analyzer = AnalyzeByXPath(html);
        expect(analyzer.getStringList('///invalid'), isEmpty);
      });
    });

    group('getStringFirst', () {
      test('returns first match', () {
        final analyzer = AnalyzeByXPath(html);
        expect(analyzer.getStringFirst('//li/text()'), 'Item 1');
      });

      test('returns empty for no match', () {
        final analyzer = AnalyzeByXPath(html);
        expect(analyzer.getStringFirst('//nonexistent'), '');
      });
    });

    group('getElements', () {
      test('returns element nodes', () {
        final analyzer = AnalyzeByXPath(html);
        final result = analyzer.getElements('//li');
        expect(result.length, 3);
      });

      test('returns empty for no match', () {
        final analyzer = AnalyzeByXPath(html);
        expect(analyzer.getElements('//nonexistent'), isEmpty);
      });
    });

    group('getElementHtmlList', () {
      test('preserves matched element structure for nested parsing', () {
        final analyzer = AnalyzeByXPath(html);
        final result = analyzer.getElementHtmlList('//div[@id="content"]');
        expect(result.length, 1);
        expect(result.first, contains('<h1 class="title">Main Title</h1>'));
        expect(
          result.first,
          contains('<a href="https://example.com">Link</a>'),
        );
      });
    });

    group('getElement', () {
      test('returns first element', () {
        final analyzer = AnalyzeByXPath(html);
        final result = analyzer.getElement('//li');
        expect(result, isNotNull);
      });

      test('returns null for no match', () {
        final analyzer = AnalyzeByXPath(html);
        expect(analyzer.getElement('//nonexistent'), isNull);
      });
    });

    group('getAttr', () {
      test('get href attribute', () {
        final analyzer = AnalyzeByXPath(html);
        final result = analyzer.getAttr('//a', 'href');
        expect(result, 'https://example.com');
      });

      test('get class attribute', () {
        final analyzer = AnalyzeByXPath(html);
        final result = analyzer.getAttr('//h1', 'class');
        expect(result, 'title');
      });

      test('returns empty for no match', () {
        final analyzer = AnalyzeByXPath(html);
        expect(analyzer.getAttr('//nonexistent', 'href'), '');
      });
    });

    group('getAttrList', () {
      test('get all href attributes', () {
        final analyzer = AnalyzeByXPath(html);
        final result = analyzer.getAttrList('//a', 'href');
        expect(result, ['https://example.com']);
      });

      test('returns empty for no match', () {
        final analyzer = AnalyzeByXPath(html);
        expect(analyzer.getAttrList('//nonexistent', 'href'), isEmpty);
      });
    });

    group('combination rules', () {
      test('&& combines results', () {
        final analyzer = AnalyzeByXPath(html);
        final result = analyzer.getStringList(
          '//h1/text()&&//p[@class="text"]/text()',
        );
        expect(result.length, 3);
        expect(result.contains('Main Title'), true);
        expect(result.contains('First paragraph'), true);
      });

      test('|| returns first non-empty', () {
        final analyzer = AnalyzeByXPath(html);
        final result = analyzer.getStringList('//nonexistent||//li/text()');
        expect(result.length, 3);
      });
    });

    group('advanced xpath', () {
      test('xpath with position', () {
        final analyzer = AnalyzeByXPath(html);
        final result = analyzer.getStringList('//li[1]/text()');
        expect(result, ['Item 1']);
      });

      test('xpath with contains', () {
        final analyzer = AnalyzeByXPath(html);
        final result = analyzer.getStringList(
          '//p[contains(@class, "text")]/text()',
        );
        expect(result.length, 2);
      });
    });
  });
}
