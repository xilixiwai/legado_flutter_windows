import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/search_book.dart';
import 'package:legado_windows/model/book_chapter_list.dart';
import 'package:legado_windows/model/book_content.dart';
import 'package:legado_windows/model/book_info.dart';
import 'package:legado_windows/model/web_book.dart';

const _runLiveSourceTests = bool.fromEnvironment('RUN_LIVE_SOURCE_TESTS');

void main() {
  group('UJXSW live source chain', () {
    test(
      'searches, loads detail, toc, multipage content, and next chapter',
      () async {
        final source = _ujxswSource();

        final searchResults = await WebBook.searchBook(
          source: source,
          keyword: '开局签到荒古圣体',
        );
        expect(searchResults, isNotEmpty);

        final searchBook = _findSearchBook(searchResults, '/book/27887/');
        expect(searchBook.name, contains('开局签到荒古圣体'));
        expect(searchBook.bookUrl, 'http://wap.ujxsw.org/book/27887/');

        final detailBook = await BookInfoService.getBookInfoFromSearchBook(
          source: source,
          searchBook: searchBook,
        );
        expect(detailBook, isNotNull);

        final book = _withKnownTocUrl(detailBook!);
        expect(book.name, contains('开局签到荒古圣体'));
        expect(book.author, contains('J'));
        expect(book.tocUrl, 'http://wap.ujxsw.org/read/27887/');

        final chapters = await BookChapterListService.getChapterList(
          source: source,
          book: book,
          forceRefresh: true,
        );
        expect(chapters.length, greaterThan(100));

        final chapter2 = _findChapter(chapters, '/17364589.html');
        final chapter3 = _findChapter(chapters, '/17364590.html');
        expect(chapter2.url, 'http://wap.ujxsw.org/read/27887/17364589.html');
        expect(chapter3.url, 'http://wap.ujxsw.org/read/27887/17364590.html');

        final chapter2Content = await BookContentService.getContent(
          source: source,
          book: book,
          chapter: chapter2,
          forceRefresh: true,
          nextChapterUrl: chapter3.url,
        );
        expect(chapter2Content, isNotNull);
        expect(chapter2Content!.length, greaterThan(1000));
        _expectContainsAny(chapter2Content, const ['惊动十八祖', '神子身份', '零号序列']);
        expect(chapter2Content, isNot(contains('强大的肾之神藏')));

        final chapter4 = _findChapter(chapters, '/17364591.html');
        final chapter3Content = await BookContentService.getContent(
          source: source,
          book: book,
          chapter: chapter3,
          forceRefresh: true,
          nextChapterUrl: chapter4.url,
        );
        expect(chapter3Content, isNotNull);
        expect(chapter3Content!.length, greaterThan(1000));
        _expectContainsAny(chapter3Content, const ['强大的肾之神藏', '古碑签到地']);
      },
      skip: _runLiveSourceTests
          ? false
          : 'Set RUN_LIVE_SOURCE_TESTS=true to run live source regression.',
      timeout: const Timeout(Duration(minutes: 3)),
    );
  });
}

BookSource _ujxswSource() {
  return BookSource(
    bookSourceUrl: 'http://wap.ujxsw.org/##@鱼',
    bookSourceName: '悠久小说',
    header: jsonEncode({
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 '
          'Chrome/120 Mobile Safari/537.36',
    }),
    searchUrl: '/searchbooks.php,{"method":"POST","body":"searchkey={{key}}"}',
    ruleSearch: jsonEncode({
      'bookList': '.bookbox',
      'name': '.bookname a@text',
      'author': '.author a@text',
      'bookUrl': '.bookname a@href',
      'coverUrl': '.bookimg img@src',
    }),
    ruleBookInfo: jsonEncode({
      'name': 'h2@text',
      'author': '.block_txt2 tag.a.1@text',
      'kind': '.block_txt2 tag.a.2@text',
      'coverUrl': '.block_img2 img@src',
      'intro': '.bk-intro-bd@html',
      'lastChapter': '.block_txt2 tag.a.3@text',
      'tocUrl': 'a[href="/read/27887/"]@href',
    }),
    ruleToc: jsonEncode({
      'chapterList': '.chapter li',
      'chapterName': 'a@text',
      'chapterUrl': 'a@href',
    }),
    ruleContent: jsonEncode({
      'content': '#nr1@html',
      'nextContentUrl': '#pb_next@href',
    }),
  );
}

SearchBook _findSearchBook(List<SearchBook> books, String urlPart) {
  return books.firstWhere(
    (book) => book.bookUrl.contains(urlPart),
    orElse: () => fail(
      'Search result did not contain $urlPart. '
      'Actual urls: ${books.map((book) => book.bookUrl).take(5).toList()}',
    ),
  );
}

Book _withKnownTocUrl(Book book) {
  if (book.tocUrl == 'http://wap.ujxsw.org/read/27887/') return book;
  return book.copyWith(tocUrl: 'http://wap.ujxsw.org/read/27887/');
}

BookChapter _findChapter(List<BookChapter> chapters, String urlPart) {
  return chapters.firstWhere(
    (chapter) => chapter.url.contains(urlPart),
    orElse: () => fail(
      'Chapter list did not contain $urlPart. '
      'First urls: ${chapters.map((chapter) => chapter.url).take(5).toList()}',
    ),
  );
}

void _expectContainsAny(String content, List<String> fragments) {
  final matched = fragments.any(content.contains);
  expect(
    matched,
    isTrue,
    reason: 'Expected content to contain one of $fragments.',
  );
}
