import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/book_chapter_list.dart';
import 'package:legado_windows/model/book_content.dart';
import 'package:legado_windows/model/book_info.dart';
import 'package:legado_windows/model/explore_url_item.dart';
import 'package:legado_windows/model/web_book.dart';

const _runLiveSourceTests = bool.fromEnvironment('RUN_LIVE_SOURCE_TESTS');

void main() {
  test(
    'Kanman dynamic category, explore, detail, toc, and content chain',
    () async {
      final source = _kanmanSource();
      final categories = ExploreUrlItem.parse(
        source.exploreUrl,
        source.bookSourceUrl,
      );
      final completed = categories.firstWhere(
        (item) => item.url.contains('comic_sort=wanjie'),
      );
      expect(completed.url, contains('page={{page}}'));

      final books = await WebBook.exploreBooks(
        source: source,
        exploreUrl: completed.url,
      );
      expect(books, isNotEmpty);

      final secondPageBooks = await WebBook.exploreBooks(
        source: source,
        exploreUrl: completed.url,
        page: 2,
      );
      expect(secondPageBooks, isNotEmpty);
      expect(
        secondPageBooks.any(
          (book) => !books.any(
            (firstPageBook) => firstPageBook.bookUrl == book.bookUrl,
          ),
        ),
        isTrue,
        reason: '第 2 页应替换 {{page}} 并返回至少一本不同的漫画',
      );

      final searchBook = books.firstWhere(
        (book) => book.bookUrl.endsWith('/5754/'),
        orElse: () => books.first,
      );
      expect(searchBook.name, isNotEmpty);
      expect(searchBook.bookUrl, startsWith('https://www.kanman.com/'));

      final detailBook = await BookInfoService.getBookInfoFromSearchBook(
        source: source,
        searchBook: searchBook,
      );
      expect(detailBook, isNotNull);
      final book = detailBook!;
      expect(book.name, isNotEmpty);
      expect(book.coverUrl, isNotNull);

      final chapters = await BookChapterListService.getChapterList(
        source: source,
        book: book,
        forceRefresh: true,
      );
      expect(chapters, isNotEmpty);
      expect(chapters.first.title, isNotEmpty);
      expect(chapters.first.url, startsWith('https://www.kanman.com/'));

      final imageUrls = await BookContentService.getChapterImages(
        source: source,
        book: book,
        chapter: chapters.first,
        forceRefresh: true,
      );
      expect(imageUrls, isNotEmpty);
      expect(imageUrls.first, startsWith('https://'));
    },
    skip: _runLiveSourceTests
        ? false
        : 'Set RUN_LIVE_SOURCE_TESTS=true to run live source regression.',
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

BookSource _kanmanSource() {
  return BookSource(
    bookSourceUrl: 'https://www.kanman.com',
    bookSourceName: 'Kanman',
    bookSourceType: 2,
    enabledCookieJar: false,
    header: jsonEncode({
      'User-Agent':
          'Mozilla/5.0 (X11; Linux x86_64; rv:149.0) Gecko/20100101 Firefox/149.0',
    }),
    exploreUrl: r'''
@js:
var result = [];
var push = (title, url, size) => result.push({
  title: title,
  url: url,
  style: {
    layout_flexGrow: 1,
    layout_flexBasisPercent: size
  }
});
push("Categories", null, 1);
const cats = [
  ["Completed", "comic_sort=wanjie"],
  ["Ongoing", "comic_sort=lianzai"]
];
cats.forEach(c => push(
  c[0],
  "/api/getsortlist?" + c[1] + "&page={{page}}&size=20",
  0.25
));
JSON.stringify(result);
''',
    ruleExplore: jsonEncode({
      'bookList': r'$.data||$.data.data[*]||$.data[*]',
      'bookUrl': r'https://www.kanman.com/{{$.comic_id}}/',
      'coverUrl': r'https://image.yqmh.com/mh/{{$.comic_id}}.jpg',
      'intro': r'$.cartoon_desc',
      'kind': r'$.comic_type_name',
      'lastChapter': r'$.last_chapter_name',
      'name': r'$.comic_name',
      'author': r'$.cartoon_author_list_name',
    }),
    ruleBookInfo: jsonEncode({
      'author': 'meta[property="og:novel:author"]@content',
      'coverUrl': 'meta[property="og:image"]@content',
      'intro': 'class.intro@text || class.j-desc@text || id.detail-desc@text',
      'kind': 'meta[property="og:novel:category"]@content',
      'lastChapter': 'meta[property="og:novel:latest_chapter_name"]@content',
      'name': 'meta[property="og:novel:book_name"]@content',
    }),
    ruleToc: jsonEncode({
      'chapterList': 'id.j_chapter_list@li',
      'chapterName': 'class.name@text',
      'chapterUrl': 'a@href',
    }),
    ruleContent: jsonEncode({
      'content': r'''@js:
var res = "";
try {
  var match = result.match(/window\.comicInfo\s*=\s*(.*?)(?:,window\.hideguide|;|<\/script>)/);
  if (match) {
    var json = eval('(' + match[1] + ')');
    var images = json.current_chapter.chapter_img_list;
    var html = [];
    for (var i = 0; i < images.length; i++) {
      var imgUrl = String(images[i]).replace(/^\/\//, 'https://');
      html.push('<img src="' + imgUrl + '">');
    }
    res = html.join('\n');
  } else {
    res = "parse failed";
  }
} catch (e) {
  res = "parse error: " + e.message;
}
res;''',
    }),
  );
}
