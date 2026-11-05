import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    show AppDatabase;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/model/book_chapter_list.dart';
import 'package:legado_windows/model/chapter_service.dart';
import 'package:legado_windows/model/memory_store.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/utils/path_utils.dart';

class _PrivacyMode extends PrivacyModeProvider {
  bool private = false;
  @override
  bool get isPrivateMode => private;
  void change(bool value) {
    private = value;
    notifyListeners();
  }

  @override
  void lock() => change(false);
}

class _DelayedCacheDao extends CacheDao {
  _DelayedCacheDao(super.db);
  final started = Completer<void>();
  final release = Completer<void>();
  @override
  Future<String?> getCacheValue(String key) async {
    final result = await super.getCacheValue(key);
    started.complete();
    await release.future;
    return result;
  }
}

void main() {
  for (final fromPrivate in [true, false]) {
    testWidgets('${fromPrivate ? '私密→公共' : '公共→私密'} 实际根部切换及迟到回填保持目录归属', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        CacheDao.retentionDaysPrefKey: 0,
      });
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final directory = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('a2-root-'),
      ))!;
      final oldWorkingDirectory = Directory.current.path;
      Directory.current = directory;
      PathUtils.init();
      TempProgressManager.resetAllForTesting();
      final privacy = _PrivacyMode();
      final publicDb = AppDatabase.forTesting(NativeDatabase.memory());
      final privateDb = AppDatabase.forTesting(NativeDatabase.memory());
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (
            call,
          ) async {
            if (call.method == 'getLanguages' || call.method == 'getVoices') {
              return [];
            }
            return 1;
          });
      addTearDown(() async {
        privacy.dispose();
        TempProgressManager.resetAllForTesting();
        PathUtils.usePrivateStorage(false);
        Directory.current = oldWorkingDirectory;
        PathUtils.init();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(const MethodChannel('flutter_tts'), null);
        await directory.delete(recursive: true);
      });
      const book = Book(bookUrl: 'https://scope.example/reader', name: '隔离目录');
      const source = BookSource(
        bookSourceUrl: 'https://scope.example',
        bookSourceName: '合成书源',
      );
      await tester.runAsync(() async {
        for (final (db, marker) in [
          (publicDb, 'public'),
          (privateDb, 'private'),
        ]) {
          await CacheDao(db).saveCache(
            BookChapterListService.tocCacheKey(book.bookUrl),
            jsonEncode([
              BookChapter(
                url: '${book.bookUrl}/1',
                title: marker,
                baseUrl: book.bookUrl,
                bookUrl: book.bookUrl,
                index: 0,
              ).toJson(),
            ]),
            0,
          );
        }
      });

      Future<void> waitFor(bool Function() ready) async {
        for (var i = 0; i < 100 && !ready(); i++) {
          await tester.pump(const Duration(milliseconds: 20));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
        }
        await tester.pump();
        expect(ready(), isTrue);
      }

      await tester.pumpWidget(
        PrivacySessionRoot(
          privacyMode: privacy,
          startupWatch: Stopwatch()..start(),
          databaseFactoryForTesting: (isPrivate) =>
              isPrivate ? privateDb : publicDb,
          dataScopeBuilderForTesting: (db, progress) => MaterialApp(
            home: FutureBuilder<List<BookChapter>>(
              future: BookChapterListService.getStoredChapterList(
                book: book,
                cacheDao: CacheDao(db),
              ),
              builder: (_, snapshot) =>
                  Text(snapshot.data?.single.title ?? 'loading'),
            ),
          ),
        ),
      );
      await waitFor(() => find.text('public').evaluate().isNotEmpty);
      if (fromPrivate) {
        privacy.change(true);
        await waitFor(() => find.text('private').evaluate().isNotEmpty);
      }
      final oldDb = fromPrivate ? privateDb : publicDb;
      final newDb = fromPrivate ? publicDb : privateDb;
      final oldMarker = fromPrivate ? 'private' : 'public';
      final newMarker = fromPrivate ? 'public' : 'private';
      BookChapterListService.clearCache(
        book.bookUrl,
        cacheDao: CacheDao(oldDb),
      );
      late _DelayedCacheDao delayed;
      late Future<List<BookChapter>> pending;
      await tester.runAsync(() async {
        delayed = _DelayedCacheDao(oldDb);
        pending = ChapterService.fetch(
          source: source,
          book: book,
          cacheDao: delayed,
        );
        await delayed.started.future;
      });
      privacy.change(!fromPrivate);
      await waitFor(() => find.text(newMarker).evaluate().isNotEmpty);
      expect(PathUtils.isUsingPrivateStorage, !fromPrivate);
      delayed.release.complete();
      await tester.runAsync(
        () async => expect((await pending).single.title, oldMarker),
      );
      expect(MemoryStore.get(oldDb, book.bookUrl)!.single.title, oldMarker);
      expect(MemoryStore.get(newDb, book.bookUrl), isNull);
      expect(
        BookChapterListService.getCachedChapters(
          book.bookUrl,
          cacheDao: CacheDao(newDb),
        )!.single.title,
        newMarker,
      );
      for (final isPrivate in [
        fromPrivate,
        !fromPrivate,
        fromPrivate,
        !fromPrivate,
      ]) {
        privacy.change(isPrivate);
        await waitFor(
          () =>
              find.text(isPrivate ? 'private' : 'public').evaluate().isNotEmpty,
        );
        expect(PathUtils.isUsingPrivateStorage, isPrivate);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        // 根部 dispose 负责发起关闭；等待其完成后才删除隔离数据目录。
        await publicDb.close();
        await privateDb.close();
      });
      expect(tester.takeException(), isNull);
    });
  }
}
