import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/model/memory_store.dart';
import 'package:legado_windows/model/web_service_book_binding.dart';
import 'package:legado_windows/model/web_service_reader_service.dart';
import 'package:legado_windows/providers/book_detail_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/chapter_provider.dart';
import 'package:legado_windows/ui/book_info/book_info_page.dart';
import 'package:legado_windows/ui/book_info/chapter_list_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';

import '../helpers/reader_lifecycle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'web_service synthetic book opens its bound offline TOC without a source',
    (tester) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      const serverUrl = 'http://android.example:1122';
      const remoteBookUrl = '/storage/emulated/0/books/安卓本地书.txt';
      final bookUrl = WebServiceBookBinding.localBookUrl(
        serverUrl,
        remoteBookUrl,
      );
      final book = Book(
        bookUrl: bookUrl,
        origin: WebServiceBookBinding.localOrigin,
        originName: 'Android Web Service',
        name: '安卓本地书',
        author: '测试作者',
      );
      final binding = WebServiceBookBinding(
        serverUrl: serverUrl,
        remoteBookUrl: remoteBookUrl,
        name: book.name,
        author: book.author,
        remoteOrigin: 'loc_book',
      );
      final remoteChapter = BookChapter(
        url: 'chapter/12',
        title: '远程第十三章',
        baseUrl: remoteBookUrl,
        bookUrl: book.bookUrl,
        index: 12,
      );
      final ordinarySourceChapter = BookChapter(
        url: 'chapter/source',
        title: '普通书源缓存（不应命中）',
        baseUrl: book.bookUrl,
        bookUrl: book.bookUrl,
        index: 0,
      );
      final shelf = BookshelfProvider(database);
      final detail = BookDetailProvider(database);
      final chapterProvider = ChapterProvider(database);

      try {
        await tester.binding.setSurfaceSize(const Size(900, 900));
        await BookDao(database).insertOrUpdateEntity(book);
        final previousBinding = WebServiceBookBinding(
          serverUrl: 'http://previous-android.example:1122',
          remoteBookUrl: binding.remoteBookUrl,
          name: binding.name,
          author: binding.author,
        );
        await WebServiceReaderService.bindBook(
          CacheDao(database),
          bookUrl: book.bookUrl,
          serverUrl: previousBinding.serverUrl,
          remoteBookUrl: previousBinding.remoteBookUrl,
          name: previousBinding.name,
          author: previousBinding.author,
        );
        await WebServiceReaderService.saveCachedChapters(
          CacheDao(database),
          bookUrl: book.bookUrl,
          chapters: [ordinarySourceChapter],
          binding: previousBinding,
        );
        await pumpReaderTestTask(
          tester,
          chapterProvider.loadChapters(book: book),
          '旧绑定目录应已发布为ready，随后更换绑定',
        );
        expect(chapterProvider.getState(book.bookUrl).isReady, isTrue);
        expect(
          chapterProvider.getState(book.bookUrl).chapters!.single.index,
          0,
        );
        await WebServiceReaderService.bindBook(
          CacheDao(database),
          bookUrl: book.bookUrl,
          serverUrl: binding.serverUrl,
          remoteBookUrl: binding.remoteBookUrl,
          name: binding.name,
          author: binding.author,
          remoteOrigin: binding.remoteOrigin,
        );
        await WebServiceReaderService.saveCachedChapters(
          CacheDao(database),
          bookUrl: book.bookUrl,
          chapters: [remoteChapter],
          binding: binding,
        );
        // The synthetic book has no matching BookSource. Also plant a normal
        // source cache to verify the bound directory wins before that fallback.
        MemoryStore.set(database, book.bookUrl, [ordinarySourceChapter]);

        await pumpReaderTestTask(tester, shelf.loadBooks(), '书架初始化应完成');
        await pumpReaderTestTask(tester, shelf.loadGroups(), '书架分组初始化应完成');
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<AppDatabase>.value(value: database),
              ChangeNotifierProvider<BookshelfProvider>.value(value: shelf),
              ChangeNotifierProvider<BookDetailProvider>.value(value: detail),
              ChangeNotifierProvider<ChapterProvider>.value(
                value: chapterProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: BookInfoPage(bookUrl: bookUrl),
            ),
          ),
        );

        var directoryReady = false;
        for (var i = 0; i < 200; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 10));
          if (chapterProvider.getState(book.bookUrl).isReady &&
              chapterProvider.getState(book.bookUrl).chapters!.single.index ==
                  12) {
            directoryReady = true;
            break;
          }
        }

        expect(directoryReady, isTrue, reason: '绑定目录应在离线缓存中就绪');
        expect(
          chapterProvider.getState(book.bookUrl).chapters!.single.title,
          remoteChapter.title,
        );
        expect(
          chapterProvider.getState(book.bookUrl).chapters!.single.index,
          12,
          reason: '安卓原始章节索引应保留',
        );
        expect(find.text('开始阅读'), findsOneWidget);
        expect(find.text('目录 1章'), findsOneWidget);
        expect(find.text('普通书源缓存（不应命中）'), findsNothing);

        await tester.tap(find.text('目录 1章'));
        await tester.pumpAndSettle();
        expect(find.byType(ChapterListPage), findsOneWidget);
        expect(find.text('远程第十三章'), findsOneWidget);
        expect(find.text('找不到书源'), findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await flushReaderTestSession(tester, database);
        shelf.dispose();
        detail.dispose();
        chapterProvider.dispose();
        await closeReaderTestDatabase(tester, database);
        await tester.binding.setSurfaceSize(null);
      }
    },
  );
}
