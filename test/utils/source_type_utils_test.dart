import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/utils/source_type_utils.dart';

void main() {
  group('SourceTypeUtils', () {
    test('detects default source that uses startBrowser as video source', () {
      const source = BookSource(
        bookSourceUrl: 'https://manwaqu.cc',
        bookSourceName: 'video',
        ruleContent: '{"content":"@js:java.startBrowser(result.url)"}',
      );
      const book = Book(bookUrl: 'https://manwaqu.cc/detail/1');

      expect(SourceTypeUtils.isVideoBook(book: book, source: source), isTrue);
    });

    test('detects video chapter url even when source rule is plain text', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'plain',
      );
      const book = Book(bookUrl: 'https://example.com/detail/1');
      const chapter = BookChapter(
        url: 'https://example.com/video/1',
        baseUrl: 'https://example.com',
        bookUrl: 'https://example.com/detail/1',
        index: 0,
      );

      expect(
        SourceTypeUtils.isVideoBook(
          book: book,
          source: source,
          chapter: chapter,
        ),
        isTrue,
      );
    });

    test('does not classify audio and image sources as video', () {
      const audioSource = BookSource(
        bookSourceUrl: 'https://audio.example.com',
        bookSourceType: SourceTypeUtils.bookSourceTypeAudio,
        ruleContent: '{"content":"@js:java.startBrowser(result.url)"}',
      );
      const imageSource = BookSource(
        bookSourceUrl: 'https://image.example.com',
        bookSourceType: SourceTypeUtils.bookSourceTypeImage,
        ruleContent: '{"content":"@js:java.startBrowser(result.url)"}',
      );
      const book = Book(bookUrl: 'https://example.com/book/1');

      expect(
        SourceTypeUtils.isVideoBook(book: book, source: audioSource),
        isFalse,
      );
      expect(
        SourceTypeUtils.isVideoBook(book: book, source: imageSource),
        isFalse,
      );
    });

    test('extracts playable video urls from text', () {
      final urls = SourceTypeUtils.extractVideoUrls(
        '视频地址：https://cdn.example.com/a/index.m3u8?token=1\n'
        '普通链接：https://example.com/book/1',
      );

      expect(urls, ['https://cdn.example.com/a/index.m3u8?token=1']);
    });
  });
}
