import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_by_jsonpath.dart';
import 'package:legado_windows/analyzer/analyze_by_xpath.dart';
import 'package:legado_windows/analyzer/analyze_rule.dart';

void main() {
  group('Android XPath backend parity', () {
    const html = '''<div><a href="/book/1">First</a>
      <a href="/book/2">Second</a><p>ordinary <b>text</b></p></div>''';

    test('attribute queries return attribute values, not element labels', () {
      final analyzer = AnalyzeByXPath(html);
      expect(analyzer.getStringList('//a/@href'), ['/book/1', '/book/2']);
      expect(analyzer.getStringFirst('//a/@href'), '/book/1');
      expect(analyzer.getStringList('//a/@missing'), isEmpty);
      expect(analyzer.getStringList('//a/@missing||//a/@href'), [
        '/book/1',
        '/book/2',
      ]);
    });

    test('element-list attribute extraction preserves scalar values', () {
      final analyzer = AnalyzeByXPath(html);
      expect(analyzer.getElementHtmlList('//a/@href'), ['/book/1', '/book/2']);
    });

    test('ordinary element text and element HTML retain their contract', () {
      final analyzer = AnalyzeByXPath(html);
      expect(analyzer.getStringList('//a'), ['First', 'Second']);
      expect(analyzer.getStringList('//a/text()'), ['First', 'Second']);
      expect(
        analyzer.getElementHtmlList('//a').first,
        contains('href="/book/1"'),
      );
      expect(analyzer.getStringList('//p'), ['ordinary text']);
    });
  });

  group('Android JSONPath backend parity', () {
    const books = [
      {'name': 'First', 'url': '/book/1'},
      {'name': 'Second', 'url': '/book/2'},
    ];

    test('JSON array strings retain their actual root', () {
      final analyzer = AnalyzeByJSonPath(
        '[{"name":"First","url":"/book/1"},'
        '{"name":"Second","url":"/book/2"}]',
      );
      expect(analyzer.getString(r'$[0].name'), 'First');
      expect(analyzer.getStringList(r'$[*].name'), ['First', 'Second']);
      expect(analyzer.getObject(r'$'), books);
      expect(analyzer.getList(r'$[*]'), books);
    });

    test('typed array input retains map elements and indexes', () {
      final analyzer = AnalyzeByJSonPath(books);
      expect(analyzer.getString(r'$[1].url'), '/book/2');
      expect(analyzer.getObject(r'$[0]'), books.first);
      expect(analyzer.getStringList(r'$[*].name'), ['First', 'Second']);
    });

    test('root objects and actual _root properties are not reinterpreted', () {
      final analyzer = AnalyzeByJSonPath({
        'books': books,
        '_root': 'actual field',
      });
      expect(analyzer.getString(r'$.books[1].name'), 'Second');
      expect(analyzer.getList(r'$.books[*]'), books);
      expect(analyzer.getString(r'$._root'), 'actual field');
      expect(
        AnalyzeByJSonPath('{"name":"First"}').getString(r'$.name'),
        'First',
      );
    });

    test('legacy explicit _root array alias remains available', () {
      final analyzer = AnalyzeByJSonPath('[1,2,3]');
      expect(analyzer.getStringList(r'$._root[*]'), ['1', '2', '3']);
      expect(analyzer.getStringList(r'$[*]'), ['1', '2', '3']);
      expect(analyzer.getString(r'$[0]'), '1');
    });

    test('JSON scalar roots retain their actual values', () {
      expect(AnalyzeByJSonPath('42').getObject(r'$'), 42);
      expect(AnalyzeByJSonPath('true').getObject(r'$'), isTrue);
      expect(AnalyzeByJSonPath('"First"').getString(r'$'), 'First');
    });

    test('missing list paths do not block the next alternative', () {
      final analyzer = AnalyzeByJSonPath({'books': books});
      expect(analyzer.getList(r'$.missing'), isEmpty);
      expect(analyzer.getList(r'$.missing||$.books[*]'), books);
    });

    test('production element-list fallback skips missing JSON paths', () {
      final rule = AnalyzeRule()..setContent('{"books":[{"name":"First"}]}');
      expect(rule.getElementHtmlList(r'@json:$.missing||@json:$.books[*]'), [
        '{"name":"First"}',
      ]);
    });
  });
}
