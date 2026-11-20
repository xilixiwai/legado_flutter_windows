import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_by_jsonpath.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/rule/explore_rule.dart';
import 'package:legado_windows/model/web_book.dart';

void main() {
  // PARSE-138: AnalyzeByJSonPath.kt getString/getStringList, fixed
  // ae1c1622. Expected values also checked with Jayway 2.10.0's default
  // json-smart provider in reference-probe.json (not an Android device run).
  group('Android JSONPath string values', () {
    test('a definite array produces its entries, not Dart list notation', () {
      final parser = AnalyzeByJSonPath({
        'names': ['A', 'B'],
      });
      expect(parser.getString(r'$.names'), 'A\nB');
      expect(parser.getStringList(r'$.names'), ['A', 'B']);
    });

    test('root arrays and the existing explicit root alias agree', () {
      final parser = AnalyzeByJSonPath('["A","B"]');
      expect(parser.getString(r'$'), 'A\nB');
      expect(parser.getStringList(r'$'), ['A', 'B']);
      expect(parser.getStringList(r'$._root'), ['A', 'B']);
    });

    test('empty arrays stay empty and permit a rule fallback', () {
      final parser = AnalyzeByJSonPath({'names': [], 'other': 'Fallback'});
      expect(parser.getString(r'$.names'), '');
      expect(parser.getStringList(r'$.names'), isEmpty);
      expect(parser.getStringList(r'$.names||$.other'), ['Fallback']);
    });

    test('nested objects and arrays use compact JSON', () {
      final parser = AnalyzeByJSonPath({
        'values': [
          {'title': 'A', 'enabled': true},
          ['B', 'C'],
        ],
      });
      expect(parser.getStringList(r'$.values'), [
        '{"title":"A","enabled":true}',
        '["B","C"]',
      ]);
      expect(parser.getString(r'$.values[0]'), '{"title":"A","enabled":true}');
    });

    test('a wildcard matching one array must not flatten it again', () {
      final parser = AnalyzeByJSonPath({
        'groups': [
          {
            'names': ['A', 'B'],
          },
        ],
      });
      expect(parser.getStringList(r'$.groups[*].names'), ['["A","B"]']);
      expect(parser.getString(r'$.groups[*].names'), '["A","B"]');
    });

    test('multiple wildcard matches retain their nested arrays', () {
      final parser = AnalyzeByJSonPath({
        'groups': [
          {
            'names': ['A', 'B'],
          },
          {
            'names': ['C'],
          },
        ],
      });
      expect(parser.getStringList(r'$.groups[*].names'), [
        '["A","B"]',
        '["C"]',
      ]);
      expect(parser.getString(r'$.groups[*].names'), '["A","B"]\n["C"]');
    });

    test(
      'filter and recursive selection are indefinite even for one match',
      () {
        final parser = AnalyzeByJSonPath({
          'groups': [
            {
              'id': 1,
              'names': ['A', 'B'],
            },
          ],
        });
        expect(parser.getStringList(r'$.groups[?(@.id == 1)].names'), [
          '["A","B"]',
        ]);
        expect(parser.getStringList(r'$..names'), ['["A","B"]']);
      },
    );

    test('operators inside quoted property names do not imply a wildcard', () {
      final parser = AnalyzeByJSonPath({
        'a*?,..': ['A', 'B'],
        "quote'[*]": ['C', 'D'],
      });
      expect(parser.getStringList(r"$['a*?,..']"), ['A', 'B']);
      expect(parser.getStringList(r'''$["quote'[*]"]'''), ['C', 'D']);
    });

    test('direct null is empty while a null array entry is stringified', () {
      final parser = AnalyzeByJSonPath({
        'value': null,
        'values': [null, true],
      });
      // Kotlin's read<Any> non-null check throws for the direct null; list
      // entries take nullable Any?.toString(). See kotlin-null-probe.json.
      expect(parser.getString(r'$.value'), '');
      expect(parser.getStringList(r'$.value'), isEmpty);
      expect(parser.getStringList(r'$.values'), ['null', 'true']);
      expect(parser.getStringList(r'$.absent'), isEmpty);
    });

    test('existing nested-path recovery uses the effective path semantics', () {
      final parser = AnalyzeByJSonPath({
        'data': {
          'names': ['A', 'B'],
        },
      });
      expect(parser.getStringList(r'$.names'), ['A', 'B']);
    });
  });

  test(
    'production explore parsing consumes array fields and resolves URLs',
    () {
      final books = WebBook.parseExploreBooksForTest(
        content: '''{"books":[{"names":["Title"],"links":["/book/1"],
        "authors":["A","B"],"tags":["Fantasy","Serial"]}]}''',
        source: const BookSource(
          bookSourceUrl: 'https://example.com',
          bookSourceName: 'JSON array fields',
        ),
        exploreRule: const ExploreRule(
          bookList: r'$.books[*]',
          name: r'$.names',
          bookUrl: r'$.links',
          author: r'$.authors',
          kind: r'$.tags',
        ),
      );
      expect(books, hasLength(1));
      expect(books.single.name, 'Title');
      expect(books.single.bookUrl, 'https://example.com/book/1');
      expect(books.single.author, 'A\nB');
      expect(books.single.kind, 'Fantasy\nSerial');
    },
  );
}
