import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_by_jsoup.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/web_book.dart';

void main() {
  // Mixed tags and text deliberately distinguish type position from child index.
  const html = '''
    <div class="shelf">
      text <h2>Heading</h2>
      <p id="p1" class="book">one <a href="/1">A</a></p>
      <i>separator</i>
      <p id="p2">two <a href="/2">B</a><a href="/extra">extra</a></p>
      <p id="p3" class="book">three</p>
      <i>separator</i><p id="p4" class="book">four</p>
    </div>
    <div class="shelf"><p id="other">other</p></div>
  ''';

  group('CSS type positions in source rules', () {
    test(
      'counts same-tag siblings, not text, class matches, or all children',
      () {
        final rule = AnalyzeByJSoup(html);
        expect(rule.getStringList('.shelf > p:nth-of-type(2)@id'), ['p2']);
        expect(rule.getStringList('p.book:nth-of-type(2)@id'), isEmpty);
        expect(rule.getStringList('p:nth-of-type(0)@id'), isEmpty);
        expect(rule.getStringList('p:nth-of-type(-1)@id'), isEmpty);
      },
    );

    test('supports An+B, odd/even, reverse positions and type edges', () {
      final rule = AnalyzeByJSoup(html);
      expect(rule.getStringList('p:nth-of-type(2n + 1)@id'), [
        'p1',
        'p3',
        'other',
      ]);
      expect(rule.getStringList('p:nth-of-type(even)@id'), ['p2', 'p4']);
      expect(rule.getStringList('p:nth-of-type(0n+2)@id'), ['p2']);
      expect(rule.getStringList('p:nth-of-type(-n+2)@id'), [
        'p1',
        'p2',
        'other',
      ]);
      expect(rule.getStringList('p:nth-last-of-type(2)@id'), ['p3']);
      expect(rule.getStringList('p:first-of-type@id'), ['p1', 'other']);
      expect(rule.getStringList('p:last-of-type@id'), ['p4', 'other']);
      expect(rule.getStringList('p:only-of-type@id'), ['other']);
    });

    test(
      'preserves combinators, selector groups, ordering and de-duplication',
      () {
        final rule = AnalyzeByJSoup(html);
        expect(rule.getStringList('p:nth-of-type(2) > a:nth-of-type(1)@href'), [
          '/2',
        ]);
        expect(rule.getStringList('p:nth-of-type(1) ~ p:nth-of-type(3)@id'), [
          'p3',
        ]);
        expect(rule.getStringList('p:nth-of-type(2) + p@id'), ['p3']);
        expect(
          rule.getStringList('.shelf:nth-of-type(1) a:nth-of-type(2)@href'),
          ['/extra'],
        );
        expect(rule.getStringList('#p3, p:nth-of-type(1), #p1@id'), [
          'p1',
          'p3',
          'other',
        ]);
      },
    );

    test('works in chained element, indexed CSS and attribute selectors', () {
      final rule = AnalyzeByJSoup(html);
      expect(rule.getStringList('.shelf@p:nth-of-type(2)@id'), ['p2']);
      expect(rule.getStringList('p:nth-of-type(odd)[-1]@id'), ['other']);
      expect(rule.getStringList('p[id="p2"]:nth-of-type(2)@id'), ['p2']);
      expect(rule.getStringList('p:not(:nth-of-type(2))@id'), [
        'p1',
        'p3',
        'p4',
        'other',
      ]);
      final before = rule.getElementHtmlList('.shelf');
      rule.getElementHtmlList('p:nth-of-type(2)');
      expect(rule.getElementHtmlList('.shelf'), before);
    });

    test(
      'keeps literal pseudo text in attributes and rejects invalid formulas',
      () {
        final rule = AnalyzeByJSoup('<p title=":nth-of-type(2)">literal</p>');
        expect(rule.getStringList('p[title=":nth-of-type(2)"]@text'), [
          'literal',
        ]);
        expect(rule.getStringList('p:nth-of-type(2n+bad)@text'), isEmpty);
        expect(rule.getStringList('p:nth-of-type(2n 1)@text'), isEmpty);
        expect(rule.getStringList('p:not(:nth-of-type(bad))@text'), isEmpty);
      },
    );

    test('backtracks to an earlier ancestor when the closest one fails', () {
      final rule = AnalyzeByJSoup('''
        <div id="outer"><section><section><p id="match">text</p>
        </section></section></div>''');
      expect(rule.getStringList('#outer > section p:nth-of-type(1)@id'), [
        'match',
      ]);
    });
  });

  test('table fragments retain their own attributes and child cells', () {
    final row = AnalyzeByJSoup(
      '<tr id="row"><td>type</td><td><a href="/book/1">book</a></td></tr>',
    );
    expect(row.getStringFirst('@id'), 'row');
    expect(row.getStringList('tr@children@text'), ['type', 'book']);
    expect(row.getStringFirst('td:nth-of-type(2) > a@href'), '/book/1');
    final cell = AnalyzeByJSoup(
      '<td id="cell"><a href="/book/2">book</a></td>',
    );
    expect(cell.getStringFirst('@id'), 'cell');
    expect(cell.getStringFirst('td > a@href'), '/book/2');
  });

  test(
    'real quduwx explore rules yield books through the production parser',
    () {
      final source = BookSource(
        bookSourceUrl: 'http://www.quduwx.net',
        ruleExplore: jsonEncode({
          'bookList': '@css:.grid tr',
          'name': '@css:td:nth-of-type(2) > a:nth-of-type(1)@text',
          'bookUrl': '@css:td:nth-of-type(2) > a:nth-of-type(1)@href',
        }),
      );
      final books = WebBook.parseExploreBooksForTest(
        content: '''<table class="grid"><tr><th>分类</th><th>书名</th></tr>
        <tr><td>分类</td><td><a href="/book/1.html">第一本</a>
          <a href="/chapter/1.html">最新章</a></td></tr>
        <tr><td>分类</td><td><a href="/book/2.html">第二本</a></td></tr>
        </table>''',
        source: source,
        exploreRule: source.effectiveExploreRule!,
      );
      expect(books.map((book) => book.name), ['第一本', '第二本']);
      expect(books.map((book) => book.bookUrl), [
        'http://www.quduwx.net/book/1.html',
        'http://www.quduwx.net/book/2.html',
      ]);
    },
  );
}
