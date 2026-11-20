import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/rule/explore_rule.dart';
import 'package:legado_windows/model/web_book.dart';

void main() {
  const source = BookSource(
    bookSourceUrl: 'https://example.com',
    bookSourceName: 'Rule pipeline fixture',
  );

  test('explore consumes sequential tagged JS list and field stages', () {
    final books = WebBook.parseExploreBooksForTest(
      source: source,
      content: '<main>response</main>',
      exploreRule: const ExploreRule(
        bookList:
            '<js>return [{name:"seed", url:"/book/1"}];</js>'
            '<js>return result.map(function(book) { '
            'book.name += "!"; return book; });</js>',
        name: r'$.name<js>return result.toUpperCase();</js>',
        bookUrl: r'$.url',
      ),
    );
    expect(books, hasLength(1));
    expect(books.single.name, 'SEED!');
    expect(books.single.bookUrl, 'https://example.com/book/1');
  });

  test('explore field parsing continues CSS after a tagged JS transform', () {
    final books = WebBook.parseExploreBooksForTest(
      source: source,
      content: '<div class="book"><a href="/book/2">Title</a></div>',
      exploreRule: const ExploreRule(
        bookList: 'div.book',
        name: 'a@text<js>return "<b>" + result + "</b>";</js>b@text',
        bookUrl: 'a@href',
      ),
    );
    expect(books, hasLength(1));
    expect(books.single.name, 'Title');
    expect(books.single.bookUrl, 'https://example.com/book/2');
  });
}
