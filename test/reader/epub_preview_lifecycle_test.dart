import 'dart:io';
import 'dart:ui' as ui;
import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/progress_write_queue.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/bookmark_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/reading_stats_provider.dart';
import 'package:legado_windows/providers/replace_rule_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/ui/reader/page_entities/page_flip_style.dart';
import 'package:legado_windows/utils/path_utils.dart';
import '../local_book/epub_html_link_compatibility_test.dart' show makeEpub;
import '../helpers/reader_lifecycle.dart';

void main() {
  setUp(() {
    expect(ProgressWriteQueue.pendingCount, 0);
    ProgressWriteQueue.resetForTesting();
  });
  for (final privateStorage in [false, true]) {
    testWidgets(
      'scroll previews retain and release images in private=$privateStorage storage',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'config_flip_style': PageFlipStyle.scroll.index,
        });
        final setup = await tester.runAsync(() async {
          final dir = await Directory.systemTemp.createTemp(
            'preview-lifetime-',
          );
          final old = Directory.current;
          try {
            Directory.current = dir;
            PathUtils.init();
          } finally {
            Directory.current = old;
          }
          PathUtils.usePrivateStorage(false);
          final database = AppDatabase.forTesting(NativeDatabase.memory());
          final progress = TempProgressManager.forTesting(
            '${dir.path}/progress.json',
          );
          await progress.ensureLoaded();
          final file = await makeEpub(
            dir,
            extraDocuments: {
              for (var i = 0; i < 8; i++)
                'Text/${i == 0 ? 'part0023' : 'chapter$i'}.xhtml':
                    '<body><p>隔离图片章节$i，检查返回时图片仍能绘制。</p><img src="../images/$i.png"/></body>',
            },
          );
          final archive = ZipDecoder().decodeBytes(await file.readAsBytes());
          final recorder = ui.PictureRecorder();
          ui.Canvas(
            recorder,
          ).drawColor(const Color(0xff778899), ui.BlendMode.src);
          final picture = recorder.endRecording();
          final image = await picture.toImage(2, 2);
          final png = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!.buffer.asUint8List();
          image.dispose();
          picture.dispose();
          for (var i = 0; i < 8; i++) {
            archive.addFile(
              ArchiveFile('OEBPS/images/$i.png', png.length, png),
            );
          }
          await file.writeAsBytes(ZipEncoder().encode(archive));
          final parsed = await EpubParser().parse(file);
          await LocalBookReaderService(
            database,
          ).saveChaptersToDb(parsed.book.bookUrl, [
            for (final c in parsed.chapters)
              ChapterInfo(
                title: c.title,
                startByte: c.startIndex,
                endByte: c.endIndex,
              ),
          ]);
          final publicCache = File(
            PathUtils.getEpubCachePath(parsed.book.bookUrl),
          );
          if (privateStorage) {
            await publicCache.delete();
            await File(
              PathUtils.getEpubCacheMetaPath(parsed.book.bookUrl),
            ).delete();
            await Directory(
              PathUtils.getEpubAssetDir(parsed.book.bookUrl),
            ).delete(recursive: true);
            PathUtils.usePrivateStorage(true);
          }
          return (
            publicCache: publicCache,
            dir: dir,
            database: database,
            progress: progress,
            parsed: parsed,
          );
        });
        final (
          dir: dir,
          database: database,
          progress: progress,
          parsed: parsed,
          publicCache: publicCache,
        ) = setup!;
        var databaseClosed = false;
        addTearDown(() async {
          if (!databaseClosed) {
            await database.close().timeout(const Duration(seconds: 5));
          }
        });
        ReadView view() => tester.widget<ReadView>(find.byType(ReadView));
        Future<void> drain(bool Function() ready) async {
          for (var i = 0; i < 150 && !ready(); i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump(const Duration(milliseconds: 10));
          }
          expect(ready(), isTrue);
        }

        Future<void> finishBackgroundReads() async {
          var persisted = false;
          final last = parsed.chapters.length - 1;
          for (var i = 0; i < 400 && !persisted; i++) {
            // A real-zone query can wait on a transaction whose continuation
            // belongs to FakeAsync. Keep pumping while observing its result.
            await pumpReaderTestTask(
              tester,
              (database.select(database.caches)..where(
                    (c) =>
                        c.key.equals('wordcount_${parsed.book.bookUrl}_$last'),
                  ))
                  .get()
                  .then<void>((rows) {
                    persisted = rows.isNotEmpty;
                  }),
              '末章字数查询应完成',
            );
            if (!persisted) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 10)),
              );
              await tester.pump(const Duration(milliseconds: 10));
            }
          }
          expect(persisted, isTrue, reason: '末章读完并落库后再释放图片和临时文件');
        }

        await tester.binding.setSurfaceSize(const Size(600, 500));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        try {
          await tester.pumpWidget(
            MultiProvider(
              providers: [
                Provider<AppDatabase>.value(value: database),
                ChangeNotifierProvider(
                  create: (_) =>
                      BookshelfProvider(database, tempProgress: progress),
                ),
                ChangeNotifierProvider(
                  create: (_) => BookmarkProvider(database),
                ),
                ChangeNotifierProvider(
                  create: (_) => ReadingStatsProvider(database),
                ),
                ChangeNotifierProvider(
                  create: (_) => ReplaceRuleProvider(database),
                ),
                ChangeNotifierProvider(
                  create: (_) => ReadConfigProvider()..load(),
                ),
                ChangeNotifierProvider(create: (_) => TtsProvider(database)),
              ],
              child: MaterialApp(
                home: ReadPage(book: parsed.book, useIsolate: privateStorage),
              ),
            ),
          );
          await drain(() => find.byType(ReadView).evaluate().isNotEmpty);
          await tester.pump(const Duration(milliseconds: 500));
          if (privateStorage) {
            await tester.runAsync(() async {
              expect(await publicCache.exists(), isFalse);
              expect(
                await File(
                  PathUtils.getEpubCachePath(parsed.book.bookUrl),
                ).exists(),
                isTrue,
              );
            });
            expect(
              view().inlineImages.keys,
              everyElement(startsWith(PathUtils.privateCacheDir)),
            );
          }
          for (var chapter = 0; chapter < 7; chapter++) {
            // Both boundary requests share one pending chapter load.
            final next = view().resolveNextBoundaryPage!();
            final duplicate = view().resolveNextBoundaryPage!();
            var ready = false;
            final done = Future.wait([next, duplicate]).then((pages) {
              expect(identical(pages[0], pages[1]), isTrue);
              ready = true;
            });
            await drain(() => ready);
            await done;
            view().onNextPage!();
            await drain(
              () =>
                  find.byType(ReadView).evaluate().isNotEmpty &&
                  view().page.chapterIndex == chapter + 1,
            );
            await tester.pump();
            expect(view().inlineImages.length, lessThanOrEqualTo(5));
            for (final line in view().page.lines.where((l) => l.isImage)) {
              final image = view().inlineImages[line.imagePath];
              expect(image, isNotNull);
              expect(image!.debugDisposed, isFalse);
            }
          }
          final previous = view().resolvePreviousBoundaryPage!();
          var ready = false;
          final done = previous.then((p) {
            expect(p, isNotNull);
            ready = true;
          });
          await drain(() => ready);
          await done;
          for (final image in view().inlineImages.values) {
            expect(image.debugDisposed, isFalse);
          }
          await finishBackgroundReads();
          final owned = view().inlineImages.values.toList();
          await tester.pumpWidget(const SizedBox.shrink());
          for (final image in owned) {
            expect(image.debugDisposed, isTrue);
          }
          await tester.pump(const Duration(seconds: 3));
          expect(tester.takeException(), isNull);
        } finally {
          try {
            await tester.pumpWidget(const SizedBox.shrink());
            // Unmount also disposes the create-owned shelf. Advance Drift's
            // newly scheduled Timer.run even when an earlier assertion failed.
            await tester.pump(Duration.zero);
            await pumpReaderTestTask(
              tester,
              ProgressWriteQueue.flush(),
              '退出进度写入应在清理夹具前完成',
            );
            await flushReaderTestSession(tester, database);
            await pumpReaderTestTask(
              tester,
              progress.persistNow(),
              '临时进度应在删除夹具前落盘',
            );
          } finally {
            try {
              await closeReaderTestDatabase(tester, database);
              databaseClosed = true;
            } finally {
              PathUtils.usePrivateStorage(false);
              progress.resetForTesting();
            }
            await tester.runAsync(() => dir.delete(recursive: true));
          }
        }
      },
    );
  }
}
