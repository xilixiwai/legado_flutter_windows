import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/chapter_preloader.dart';

void main() {
  group('ChapterPreloader', () {
    test('loads expensive chapter preloads one at a time', () async {
      var activeLoads = 0;
      var maxActiveLoads = 0;
      final loadedIndexes = <int>[];
      final preloader = ChapterPreloader((
        source,
        book,
        chapter,
        cacheDao,
        nextChapterUrl,
      ) async {
        activeLoads++;
        maxActiveLoads = activeLoads > maxActiveLoads
            ? activeLoads
            : maxActiveLoads;
        loadedIndexes.add(chapter.index);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        activeLoads--;
        return 'content ${chapter.index}';
      });
      preloader.configure(source: _source, book: _book, preloadCount: 3);

      await preloader.preloadNextChapters(_chapters(4), 0);

      expect(loadedIndexes, [1, 2, 3]);
      expect(maxActiveLoads, 1);
      expect(preloader.cacheSize, 3);
    });

    test('allows a reader setting of zero to disable preloading', () async {
      final loadedIndexes = <int>[];
      final preloader = ChapterPreloader((
        source,
        book,
        chapter,
        cacheDao,
        nextChapterUrl,
      ) async {
        loadedIndexes.add(chapter.index);
        return 'content ${chapter.index}';
      });
      preloader.configure(source: _source, book: _book, preloadCount: 0);

      await preloader.preloadNextChapters(_chapters(4), 0);

      expect(loadedIndexes, isEmpty);
      expect(preloader.cacheSize, 0);
    });

    test('configured loader overrides ordinary source preloading', () async {
      final sourceLoads = <int>[];
      final webServiceLoads = <int>[];
      final preloader = ChapterPreloader((
        source,
        book,
        chapter,
        cacheDao,
        nextChapterUrl,
      ) async {
        sourceLoads.add(chapter.index);
        return 'source ${chapter.index}';
      });
      preloader.configure(
        source: _source,
        book: _book,
        preloadCount: 2,
        contentLoader: (source, book, chapter, cacheDao, nextChapterUrl) async {
          webServiceLoads.add(chapter.index);
          return 'web service ${chapter.index}';
        },
      );

      await preloader.preloadNextChapters(_chapters(3), 0);

      expect(sourceLoads, isEmpty);
      expect(webServiceLoads, [1, 2]);
      expect(preloader.getCachedContent(_chapters(3)[1]), 'web service 1');
    });

    test(
      'drops stale queued chapters after the reading position changes',
      () async {
        final firstStarted = Completer<void>();
        final releaseFirst = Completer<void>();
        final loadedIndexes = <int>[];
        final preloader = ChapterPreloader((
          source,
          book,
          chapter,
          cacheDao,
          nextChapterUrl,
        ) async {
          loadedIndexes.add(chapter.index);
          if (chapter.index == 1) {
            firstStarted.complete();
            await releaseFirst.future;
          }
          return 'content ${chapter.index}';
        });
        preloader.configure(source: _source, book: _book, preloadCount: 3);
        final chapters = _chapters(5);

        final oldTask = preloader.preloadNextChapters(chapters, 0);
        await firstStarted.future;
        final latestTask = preloader.preloadNextChapters(chapters, 2);
        releaseFirst.complete();
        await Future.wait([oldTask, latestTask]);

        expect(loadedIndexes, [1, 3, 4]);
        expect(loadedIndexes, isNot(contains(2)));
      },
    );
  });
}

const _source = BookSource(
  bookSourceUrl: 'https://example.com',
  bookSourceName: 'Preload source',
  ruleContent: '{"content":"#content@text"}',
);

const _book = Book(
  bookUrl: 'https://example.com/book/1',
  origin: 'https://example.com',
  originName: 'Preload source',
  name: 'Preload book',
);

List<BookChapter> _chapters(int count) {
  return List.generate(
    count,
    (index) => BookChapter(
      url: 'https://example.com/chapter/$index',
      title: 'Chapter $index',
      baseUrl: _book.bookUrl,
      bookUrl: _book.bookUrl,
      index: index,
    ),
  );
}
