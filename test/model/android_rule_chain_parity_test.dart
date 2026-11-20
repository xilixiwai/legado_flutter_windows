import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/web_book.dart';

void main() {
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
}
