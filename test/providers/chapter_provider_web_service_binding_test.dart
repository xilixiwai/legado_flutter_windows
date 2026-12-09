import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/model/book_chapter_list.dart';
import 'package:legado_windows/model/memory_store.dart';
import 'package:legado_windows/model/web_service_book_binding.dart';
import 'package:legado_windows/model/web_service_reader_service.dart';
import 'package:legado_windows/providers/chapter_provider.dart';

void main() {
  late AppDatabase database;
  late ChapterProvider provider;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    provider = ChapterProvider(database);
  });

  tearDown(() async {
    provider.dispose();
    MemoryStore.clearAll(database);
    await database.close().timeout(const Duration(seconds: 5));
  });

  test(
    'loads a synthesized Web Service text book TOC without a BookSource and keeps remote indices',
    () async {
      const serverUrl = 'http://127.0.0.1:18080';
      const remoteBookUrl = 'content://books/remote-17';
      final bookUrl = WebServiceBookBinding.localBookUrl(
        serverUrl,
        remoteBookUrl,
      );
      final book = Book(
        bookUrl: bookUrl,
        origin: WebServiceBookBinding.localOrigin,
        originName: 'Android Web Service',
        name: '远程本地文本',
        author: '测试作者',
      );
      final binding = WebServiceBookBinding(
        serverUrl: serverUrl,
        remoteBookUrl: remoteBookUrl,
        name: book.name,
        author: book.author,
        remoteOrigin: 'loc_book',
      );
      final cacheDao = CacheDao(database);
      await WebServiceReaderService.bindBook(
        cacheDao,
        bookUrl: bookUrl,
        serverUrl: serverUrl,
        remoteBookUrl: remoteBookUrl,
        name: book.name,
        author: book.author,
        remoteOrigin: 'loc_book',
      );

      final serviceChapters = <BookChapter>[
        BookChapter(
          title: '第一章',
          url: 'content://books/remote-17/chapters/0',
          baseUrl: remoteBookUrl,
          bookUrl: bookUrl,
          index: 0,
        ),
        BookChapter(
          title: '第一卷',
          url: '',
          baseUrl: remoteBookUrl,
          bookUrl: bookUrl,
          index: 3,
          isVolume: true,
        ),
        BookChapter(
          title: '第二章',
          url: 'content://books/remote-17/chapters/7',
          baseUrl: remoteBookUrl,
          bookUrl: bookUrl,
          index: 7,
        ),
      ];
      await WebServiceReaderService.saveCachedChapters(
        cacheDao,
        bookUrl: bookUrl,
        chapters: serviceChapters,
        binding: binding,
      );

      // A stale ordinary source directory and memory entry must not take
      // priority over this book's binding-scoped Android directory.
      final ordinarySourceChapters = <BookChapter>[
        BookChapter(
          title: '普通书源的错误目录',
          url: 'https://source.example/wrong-chapter',
          baseUrl: 'https://source.example/book',
          bookUrl: bookUrl,
          index: 0,
        ),
      ];
      await cacheDao.saveCache(
        BookChapterListService.tocCacheKey(bookUrl),
        jsonEncode(
          ordinarySourceChapters.map((chapter) => chapter.toJson()).toList(),
        ),
        0,
        bookUrl: bookUrl,
        kind: 'toc',
      );
      MemoryStore.set(database, bookUrl, ordinarySourceChapters);

      // No BookSource is supplied. The cached binding is sufficient to open
      // the directory while preserving Android indices across volume gaps.
      await provider.loadChapters(book: book);

      final state = provider.getState(bookUrl);
      expect(state.isReady, isTrue);
      expect(provider.rawChapters.map((chapter) => chapter.title), [
        '第一章',
        '第一卷',
        '第二章',
      ]);
      expect(
        provider.rawChapters.map((chapter) => chapter.remoteChapterIndex),
        [0, 3, 7],
      );
      expect(provider.rawChapters.first.url, serviceChapters.first.url);
      expect(provider.rawChapters.last.url, serviceChapters.last.url);
    },
  );
}
