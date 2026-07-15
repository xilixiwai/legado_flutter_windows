import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/rule/explore_rule.dart';
import 'package:legado_windows/data/entities/rule/search_rule.dart';
import 'package:legado_windows/model/web_book.dart';

void main() {
  group('Comic source explore chain', () {
    test('search uses the same fallback JSONPath candidates', () {
      const content = r'''
{"data":{"data":[{"comic_id":5754,"comic_name":"Comic One"}]}}
''';
      const source = BookSource(
        bookSourceUrl: 'https://www.kanman.com',
        bookSourceName: 'Kanman',
        bookSourceType: 2,
      );
      const searchRule = SearchRule(
        bookList: r'$.data||$.data.data[*]||$.data[*]',
        bookUrl: r'https://www.kanman.com/{{$.comic_id}}/',
        name: r'$.comic_name',
      );

      final books = WebBook.parseSearchBooksForTest(
        content: content,
        source: source,
        searchRule: searchRule,
      );

      expect(books, hasLength(1));
      expect(books.single.name, 'Comic One');
      expect(books.single.bookUrl, 'https://www.kanman.com/5754/');
    });

    test('keeps logical OR inside dynamic search and explore list rules', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'Dynamic source',
      );
      const dynamicListRule =
          r'@js:var enabled = false || true; [{name: "JS Book", href: "/book/js"}]';

      final searchBooks = WebBook.parseSearchBooksForTest(
        content: '<html></html>',
        source: source,
        searchRule: const SearchRule(
          bookList: dynamicListRule,
          name: 'name',
          bookUrl: 'href',
        ),
      );
      final exploreBooks = WebBook.parseExploreBooksForTest(
        content: '<html></html>',
        source: source,
        exploreRule: const ExploreRule(
          bookList: dynamicListRule,
          name: 'name',
          bookUrl: 'href',
        ),
      );

      expect(searchBooks.single.name, 'JS Book');
      expect(searchBooks.single.bookUrl, 'https://example.com/book/js');
      expect(exploreBooks.single.name, 'JS Book');
      expect(exploreBooks.single.bookUrl, 'https://example.com/book/js');
    });

    test('parses a comic list from fallback JSONPath candidates', () {
      const content = r'''
{
  "data": {
    "page": {"current_page": 1},
    "data": [
      {
        "comic_id": 5754,
        "comic_name": "Comic One",
        "last_chapter_name": "Final Chapter",
        "comic_author": "Author One",
        "cartoon_desc": "First comic introduction.",
        "cover_img": "https://img.example.com/5754.jpg"
      },
      {
        "comic_id": 6001,
        "comic_name": "Comic Two",
        "last_chapter_name": "Chapter 20",
        "comic_author": "Author Two",
        "cartoon_desc": "Second comic introduction.",
        "cover_img": "https://img.example.com/6001.jpg"
      }
    ]
  }
}
''';
      const source = BookSource(
        bookSourceUrl: 'https://www.kanman.com',
        bookSourceName: 'Kanman',
        bookSourceType: 2,
      );
      const exploreRule = ExploreRule(
        bookList: r'$.data||$.data.data[*]||$.data[*]',
        bookUrl: r'https://www.kanman.com/{{$.comic_id}}/',
        coverUrl: r'https://image.yqmh.com/mh/{{$.comic_id}}.jpg',
        intro: r'$.cartoon_desc',
        kind: r'$.comic_type_name',
        lastChapter: r'$.last_chapter_name',
        name: r'$.comic_name',
        author: r'$.cartoon_author_list_name',
      );

      final books = WebBook.parseExploreBooksForTest(
        content: content,
        source: source,
        exploreRule: exploreRule,
      );

      expect(books, hasLength(2));
      expect(books.first.name, 'Comic One');
      expect(books.first.bookUrl, 'https://www.kanman.com/5754/');
      expect(books.first.coverUrl, 'https://image.yqmh.com/mh/5754.jpg');
      expect(books.first.intro, 'First comic introduction.');
      expect(books.first.latestChapterTitle, 'Final Chapter');
      expect(books.first.originName, 'Kanman');
    });
  });
}
