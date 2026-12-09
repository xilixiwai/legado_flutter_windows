import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    hide Book, BookSource;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/book_content.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/loader/web_view_loader.dart';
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

    test('skips WebView chapters during automatic preloading', () async {
      WebViewLoader.clearChallengeBlocks();
      addTearDown(WebViewLoader.clearChallengeBlocks);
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
      preloader.configure(source: _source, book: _book, preloadCount: 3);
      final chapters = _chapters(4);
      chapters[1] = chapters[1].copyWith(
        url: 'https://example.com/chapter/1,{"webView":true}',
      );

      await preloader.preloadNextChapters(chapters, 0);

      expect(loadedIndexes, [2, 3]);
      expect(preloader.cacheSize, 2);
    });

    test(
      'preloads WebView chapters whose host cannot pass the headless challenge',
      () async {
        // 主机被判定过不了无头验证后，这类章节直接走普通请求，不再排进
        // WebView 队列，也就堵不到前台阅读，跳过它只是白丢预加载。
        WebViewLoader.clearChallengeBlocks();
        addTearDown(WebViewLoader.clearChallengeBlocks);
        WebViewLoader.markChallengeBlockedForTest('https://example.com/');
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
        preloader.configure(source: _source, book: _book, preloadCount: 3);
        final chapters = _chapters(4);
        chapters[1] = chapters[1].copyWith(
          url: 'https://example.com/chapter/1,{"webView":true}',
        );

        await preloader.preloadNextChapters(chapters, 0);

        expect(loadedIndexes, [1, 2, 3]);
        expect(preloader.cacheSize, 3);
      },
    );

    test('gives up on a chapter after three failed preloads', () async {
      final attempts = <int>[];
      final preloader = ChapterPreloader((
        source,
        book,
        chapter,
        cacheDao,
        nextChapterUrl,
      ) async {
        attempts.add(chapter.index);
        return null;
      });
      preloader.configure(source: _source, book: _book, preloadCount: 1);
      final chapters = _chapters(2);

      for (var round = 0; round < 5; round++) {
        await preloader.preloadNextChapters(chapters, 0);
      }

      expect(attempts, [1, 1, 1]);
    });

    test('a successful preload clears earlier failures', () async {
      var failuresLeft = 2;
      final attempts = <int>[];
      final preloader = ChapterPreloader((
        source,
        book,
        chapter,
        cacheDao,
        nextChapterUrl,
      ) async {
        attempts.add(chapter.index);
        if (failuresLeft > 0) {
          failuresLeft--;
          return null;
        }
        return 'content ${chapter.index}';
      });
      preloader.configure(source: _source, book: _book, preloadCount: 1);
      final chapters = _chapters(2);

      // 两次失败后成功一次，计数归零；再次失败也不会立刻触到上限。
      for (var round = 0; round < 3; round++) {
        await preloader.preloadNextChapters(chapters, 0);
      }
      preloader.invalidate(chapters[1]);
      failuresLeft = 1;
      await preloader.preloadNextChapters(chapters, 0);

      expect(attempts, [1, 1, 1, 1]);
      expect(preloader.isCached(chapters[1]), isFalse);
    });

    test('a cancelled preload does not count as a failure', () async {
      final firstStarted = Completer<void>();
      final releaseFirst = Completer<void>();
      final attempts = <int>[];
      final preloader = ChapterPreloader((
        source,
        book,
        chapter,
        cacheDao,
        nextChapterUrl,
      ) async {
        attempts.add(chapter.index);
        if (attempts.length == 1) {
          firstStarted.complete();
          await releaseFirst.future;
          return null;
        }
        return 'content ${chapter.index}';
      });
      preloader.configure(source: _source, book: _book, preloadCount: 1);
      final chapters = _chapters(3);

      final stale = preloader.preloadNextChapters(chapters, 0);
      await firstStarted.future;
      final latest = preloader.preloadNextChapters(chapters, 1);
      releaseFirst.complete();
      await Future.wait([stale, latest]);

      // 章节 1 在被取代的那一轮返回了空，但那是我们主动放弃，不该记账。
      await preloader.preloadNextChapters(chapters, 0);

      expect(attempts, [1, 2, 1]);
      expect(preloader.isCached(chapters[1]), isTrue);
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
      'remote preload needs no native source and keeps raw indices',
      () async {
        final remoteLoads = <int>[];
        final preloader = ChapterPreloader();
        final chapters = _chapters(3);
        chapters[1] = chapters[1].copyWith(index: 17);
        chapters[2] = chapters[2].copyWith(index: 23, isVolume: true);
        preloader.configure(
          book: _book,
          preloadCount: 2,
          remoteContentLoader: (book, chapter, cacheDao, nextUrl) async {
            remoteLoads.add(chapter.index);
            return 'phone ${chapter.index}';
          },
        );

        await preloader.preloadNextChapters(chapters, 0);

        expect(remoteLoads, [17]);
        expect(preloader.getCachedContent(chapters[1]), 'phone 17');
        expect(preloader.isCached(chapters[2]), isFalse);
        preloader.clearCache();
      },
    );

    test('remote miss falls back once to the ordinary source', () async {
      final loads = <String>[];
      final preloader = ChapterPreloader((
        source,
        book,
        chapter,
        dao,
        next,
      ) async {
        loads.add('source:${chapter.index}');
        return 'source body';
      });
      preloader.configure(
        source: _source,
        book: _book,
        remoteContentLoader: (book, chapter, dao, next) async {
          loads.add('phone:${chapter.index}');
          return null;
        },
      );

      expect(await preloader.getContent(_chapters(1).first), 'source body');
      expect(loads, ['phone:0', 'source:0']);
      preloader.clearCache();
    });

    test('remote hit bypasses the ordinary source loader', () async {
      var sourceLoads = 0;
      final preloader = ChapterPreloader((
        source,
        book,
        chapter,
        dao,
        next,
      ) async {
        sourceLoads++;
        return 'source body';
      });
      preloader.configure(
        source: _source,
        book: _book,
        remoteContentLoader: (book, chapter, dao, next) async => 'phone body',
      );

      expect(await preloader.getContent(_chapters(1).first), 'phone body');
      expect(sourceLoads, 0);
      preloader.clearCache();
    });

    for (final withSource in [false, true]) {
      test(
        'remote batch cache uses scoped presence and raw indices source=$withSource',
        () async {
          final database = AppDatabase.forTesting(NativeDatabase.memory());
          addTearDown(database.close);
          final cache = CacheDao(database);
          final chapters = _chapters(3);
          chapters[0] = chapters[0].copyWith(index: 17);
          chapters[1] = chapters[1].copyWith(index: 23);
          chapters[2] = chapters[2].copyWith(isVolume: true);
          final loads = <int>[];
          var sourceLoads = 0;
          final preloader = ChapterPreloader((
            source,
            book,
            chapter,
            dao,
            next,
          ) async {
            sourceLoads++;
            return 'ordinary source';
          });
          addTearDown(preloader.clearCache);
          await cache.saveCache(
            BookContentService.contentCacheKey(_book.bookUrl, chapters[0].url),
            'ordinary body must not skip the phone',
            0,
          );
          await cache.saveCache('phone:23', 'scoped cached body', 0);
          preloader.configure(
            source: withSource ? _source : null,
            book: _book,
            contentCacheKey: (chapter) => 'phone:${chapter.index}',
            remoteContentLoader: (book, chapter, dao, next) async {
              loads.add(chapter.index);
              return 'phone body ${chapter.index}';
            },
          );
          final result = await preloader.batchCache(
            chapters: chapters,
            start: 0,
            end: 2,
            cacheDao: cache,
          );
          expect(result.total, 3);
          expect(result.processed, 3);
          expect(result.downloaded, 1);
          expect(result.skipped, 2);
          expect(result.failed, 0);
          expect(loads, [17]);
          expect(sourceLoads, 0);
          expect(preloader.getCachedContent(chapters[0]), 'phone body 17');
        },
      );
    }

    test('remote batch miss falls back once when a source exists', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final loads = <String>[];
      final preloader = ChapterPreloader((
        source,
        book,
        chapter,
        dao,
        next,
      ) async {
        loads.add('source');
        return 'ordinary fallback';
      });
      addTearDown(preloader.clearCache);
      preloader.configure(
        source: _source,
        book: _book,
        remoteContentLoader: (book, chapter, dao, next) async {
          loads.add('phone');
          return null;
        },
      );
      final result = await preloader.batchCache(
        chapters: _chapters(1),
        start: 0,
        end: 0,
        cacheDao: CacheDao(database),
      );
      expect(loads, ['phone', 'source']);
      expect(result.downloaded, 1);
      expect(result.failed, 0);
    });

    test('batch cache prefers configured Web Service loader', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final cacheDao = CacheDao(database);
      final primaryLoads = <int>[];
      final fallbackLoads = <int>[];
      final preloader = ChapterPreloader((
        source,
        book,
        chapter,
        cacheDao,
        nextChapterUrl,
      ) async {
        fallbackLoads.add(chapter.index);
        return 'fallback ${chapter.index}';
      });
      preloader.configure(
        source: _source,
        book: _book,
        cacheDao: cacheDao,
        contentLoader: (source, book, chapter, cacheDao, nextChapterUrl) async {
          primaryLoads.add(chapter.index);
          return 'web service ${chapter.index}';
        },
      );

      await preloader.batchCache(
        chapters: _chapters(1),
        start: 0,
        end: 0,
        cacheDao: cacheDao,
      );

      expect(primaryLoads, [0]);
      expect(fallbackLoads, isEmpty);
      expect(preloader.getCachedContent(_chapters(1).first), 'web service 0');
    });

    test(
      'batch cache falls back to source after Web Service has no content',
      () async {
        final database = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(database.close);
        final cacheDao = CacheDao(database);
        final primaryLoads = <int>[];
        final fallbackLoads = <int>[];
        final preloader = ChapterPreloader((
          source,
          book,
          chapter,
          cacheDao,
          nextChapterUrl,
        ) async {
          fallbackLoads.add(chapter.index);
          return 'fallback ${chapter.index}';
        });
        preloader.configure(
          source: _source,
          book: _book,
          cacheDao: cacheDao,
          contentLoader:
              (source, book, chapter, cacheDao, nextChapterUrl) async {
                primaryLoads.add(chapter.index);
                return null;
              },
        );

        await preloader.batchCache(
          chapters: _chapters(1),
          start: 0,
          end: 0,
          cacheDao: cacheDao,
        );

        expect(primaryLoads, [0]);
        expect(fallbackLoads, [0]);
      },
    );

    test(
      'batch cache skips existing persistent cache before loading',
      () async {
        final database = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(database.close);
        final cacheDao = CacheDao(database);
        final loads = <int>[];
        final chapters = _chapters(1);
        await cacheDao.saveCache(
          BookContentService.contentCacheKey(_book.bookUrl, chapters.first.url),
          'existing cache',
          0,
        );
        final preloader = ChapterPreloader();
        preloader.configure(
          source: _source,
          book: _book,
          cacheDao: cacheDao,
          contentLoader:
              (source, book, chapter, cacheDao, nextChapterUrl) async {
                loads.add(chapter.index);
                return 'should not load';
              },
        );

        await preloader.batchCache(
          chapters: chapters,
          start: 0,
          end: 0,
          cacheDao: cacheDao,
        );

        expect(loads, isEmpty);
      },
    );

    test(
      'batch cache stops after cancellation without another progress update',
      () async {
        final database = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(database.close);
        final cacheDao = CacheDao(database);
        final firstLoadStarted = Completer<void>();
        final releaseFirstLoad = Completer<void>();
        final loads = <int>[];
        final progressUpdates = <int>[];
        final preloader = ChapterPreloader((
          source,
          book,
          chapter,
          cacheDao,
          nextChapterUrl,
        ) async {
          loads.add(chapter.index);
          if (chapter.index == 0) {
            firstLoadStarted.complete();
            await releaseFirstLoad.future;
          }
          return 'content ${chapter.index}';
        });
        preloader.configure(source: _source, book: _book, cacheDao: cacheDao);

        final task = preloader.batchCache(
          chapters: _chapters(3),
          start: 0,
          end: 2,
          cacheDao: cacheDao,
          onProgress: (current, total, skipped, downloaded, failed) {
            progressUpdates.add(current);
          },
        );
        await firstLoadStarted.future;
        preloader.cancelBatchCache();
        releaseFirstLoad.complete();

        final result = await task;

        expect(result.cancelled, isTrue);
        expect(result.total, 3);
        expect(result.processed, 0);
        expect(loads, [0]);
        expect(progressUpdates, isEmpty);
        expect(preloader.cacheSize, 0);
      },
    );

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
