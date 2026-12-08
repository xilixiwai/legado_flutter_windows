import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/rule/explore_rule.dart';
import 'package:legado_windows/data/entities/rule/search_rule.dart';
import 'package:legado_windows/model/web_book.dart';

void main() {
  group('multi-link book entries', () {
    for (final entry in ['search', 'explore']) {
      for (final address in const {
        'https://books.example/book/26/': 'https://books.example/book/26/',
        '../book/26/': 'https://rules.example/book/26/',
        '/book/26/': 'https://rules.example/book/26/',
        '//books.example/book/26/': 'https://books.example/book/26/',
      }.entries) {
        test('$entry selects only the first book URL (${address.key})', () {
          // 悠久小说 uses a@href on a .bookbox with four links. An empty
          // explore rule inherits these same fields from the search rule.
          final source = BookSource(
            bookSourceUrl: 'https://rules.example/list/',
            ruleSearch: jsonEncode({
              'bookList': '.bookbox',
              'bookUrl': 'a@href',
              'name': '.name@text',
              'author': '.author@text',
              'intro': '.intro@text',
              // Cover rules retain multi-values for a subsequent JS stage.
              'coverUrl': r'img@src<js>result.split("\n")[1]</js>',
            }),
            ruleExplore: '{}',
          );
          final content =
              '''
<div class="bookbox">
  <a href="${address.key}"><span class="name">书名上</span></a>
  <a href="/book/27/"><span class="name">书名下</span></a>
  <a href="/author/one"><span class="author">作者上</span></a>
  <a href="/read/26/last.html"><span class="author">作者下</span></a>
  <p class="intro">简介上</p><p class="intro">简介下</p>
  <img src="/covers/first.jpg"><img src="/covers/selected.jpg">
</div>
''';
          final books = entry == 'search'
              ? WebBook.parseSearchBooksForTest(
                  content: content,
                  source: source,
                  searchRule: source.searchRule!,
                )
              : WebBook.parseExploreBooksForTest(
                  content: content,
                  source: source,
                  exploreRule: source.effectiveExploreRule!,
                );

          expect(books, hasLength(1));
          final book = books.single;
          expect(book.bookUrl, address.value);
          expect(book.bookUrl, isNot(contains('\n')));
          expect(Uri.parse(book.bookUrl).isAbsolute, isTrue);
          expect(book.name, '书名上\n书名下');
          expect(book.author, '作者上\n作者下');
          expect(book.intro, '简介上\n简介下');
          expect(book.coverUrl, 'https://rules.example/covers/selected.jpg');
        });
      }

      test('$entry does not turn a missing book URL into the base URL', () {
        final source = BookSource(
          bookSourceUrl: 'https://rules.example/list/',
          ruleSearch: jsonEncode({
            'bookList': '.bookbox',
            'bookUrl': 'a@href',
            'name': '.name@text',
          }),
          ruleExplore: '{}',
        );
        const content = '<div class="bookbox"><p class="name">书名</p></div>';
        final books = entry == 'search'
            ? WebBook.parseSearchBooksForTest(
                content: content,
                source: source,
                searchRule: source.searchRule!,
              )
            : WebBook.parseExploreBooksForTest(
                content: content,
                source: source,
                exploreRule: source.effectiveExploreRule!,
              );

        expect(books, isEmpty);
      });
    }
  });

  test('search and explore preserve logical AND in whole JS list rules', () {
    const source = BookSource(bookSourceUrl: 'https://rules.example');
    const content = '{"books":[{"name":"A","url":"/a"}]}';
    const listRule = '@JS:true && JSON.parse(result).books';
    final search = WebBook.parseSearchBooksForTest(
      content: content,
      source: source,
      searchRule: const SearchRule(
        bookList: listRule,
        name: r'$.name',
        bookUrl: r'$.url',
      ),
    );
    final explore = WebBook.parseExploreBooksForTest(
      content: content,
      source: source,
      exploreRule: const ExploreRule(
        bookList: listRule,
        name: r'$.name',
        bookUrl: r'$.url',
      ),
    );
    for (final books in [search, explore]) {
      expect(books.map((book) => book.name), ['A']);
      expect(books.single.bookUrl, 'https://rules.example/a');
    }
  });

  for (final first in [
    r':(A)\|(\w+)\|(/\w+)',
    ':missing%%:(A)\\|(\\w+)\\|(/\\w+)',
  ]) {
    test('search and explore interleave unequal regex lists ($first)', () {
      const source = BookSource(bookSourceUrl: 'https://rules.example');
      const content = 'A|Alpha|/a B|Beta|/b B|Tail|/tail';
      final listRule = '$first%%:(B)\\|(\\w+)\\|(/\\w+)';
      final search = WebBook.parseSearchBooksForTest(
        content: content,
        source: source,
        searchRule: SearchRule(
          bookList: listRule,
          name: r'$2',
          author: r'$1',
          bookUrl: r'$3',
        ),
      );
      final explore = WebBook.parseExploreBooksForTest(
        content: content,
        source: source,
        exploreRule: ExploreRule(
          bookList: listRule,
          name: r'$2',
          author: r'$1',
          bookUrl: r'$3',
        ),
      );
      for (final books in [search, explore]) {
        expect(books.map((book) => book.name), ['Alpha', 'Beta']);
        expect(books.map((book) => book.author), ['A', 'B']);
        expect(books.map((book) => book.bookUrl), [
          'https://rules.example/a',
          'https://rules.example/b',
        ]);
      }
    });
  }

  test('explore consumes a root JSON array with a missing-list fallback', () {
    final source = BookSource(
      bookSourceUrl: 'https://rules.example',
      ruleExplore: jsonEncode({
        'bookList': r'@json:$.missing||@json:$[*]',
        'name': r'$.name',
        'bookUrl': r'$.url',
      }),
    );
    final books = WebBook.parseExploreBooksForTest(
      content:
          '[{"name":"第一本","url":"/one"},'
          '{"name":"第二本","url":"/two"}]',
      source: source,
      exploreRule: source.effectiveExploreRule!,
    );
    expect(books.map((b) => b.name), ['第一本', '第二本']);
    expect(books.map((b) => b.bookUrl), [
      'https://rules.example/one',
      'https://rules.example/two',
    ]);
  });

  test(
    'explore consumes XPath attribute URLs inside selected book elements',
    () {
      final source = BookSource(
        bookSourceUrl: 'https://rules.example',
        ruleExplore: jsonEncode({
          'bookList': '//article',
          'name': '//a/text()',
          'bookUrl': '//a/@href',
        }),
      );
      final books = WebBook.parseExploreBooksForTest(
        content:
            '<main><article><a href="/one">第一本</a></article>'
            '<article><a href="/two">第二本</a></article></main>',
        source: source,
        exploreRule: source.effectiveExploreRule!,
      );
      expect(books.map((b) => b.name), ['第一本', '第二本']);
      expect(books.map((b) => b.bookUrl), [
        'https://rules.example/one',
        'https://rules.example/two',
      ]);
    },
  );

  test('explore field JS reaches the registered UTF-8 codec bridge', () {
    final source = BookSource(
      bookSourceUrl: 'https://rules.example',
      ruleExplore: jsonEncode({
        'bookList': r'$[*]',
        'name': '@js:java.base64Decode(JSON.parse(result).encoded)',
        'bookUrl': r'$.url',
      }),
    );
    final books = WebBook.parseExploreBooksForTest(
      content: jsonEncode([
        {'encoded': base64Encode(utf8.encode('中文书名📚')), 'url': '/one'},
      ]),
      source: source,
      exploreRule: source.effectiveExploreRule!,
    );
    expect(books.single.name, '中文书名📚');
    expect(books.single.bookUrl, 'https://rules.example/one');
  });

  test('search and explore fields use captures from each matched row', () {
    const content = 'A|Alpha|/book/a\nB|Beta|/book/b';
    const source = BookSource(
      bookSourceUrl: 'https://rules.example',
      bookSourceName: 'regex capture source',
    );

    final searchBooks = WebBook.parseSearchBooksForTest(
      content: content,
      source: source,
      searchRule: const SearchRule(
        bookList: r':([A-Z])\|([^|]+)\|([^\n]+)',
        name: r'$2',
        author: r'$1',
        bookUrl: r'$3',
      ),
    );
    final exploreBooks = WebBook.parseExploreBooksForTest(
      content: content,
      source: source,
      exploreRule: const ExploreRule(
        bookList: r':([A-Z])\|([^|]+)\|([^\n]+)',
        name: r'$2',
        author: r'$1',
        bookUrl: r'$3',
      ),
    );

    for (final books in [searchBooks, exploreBooks]) {
      expect(books.map((book) => book.name), ['Alpha', 'Beta']);
      expect(books.map((book) => book.author), ['A', 'B']);
      expect(books.map((book) => book.bookUrl), [
        'https://rules.example/book/a',
        'https://rules.example/book/b',
      ]);
    }
  });
}
