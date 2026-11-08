import 'dart:async';
import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart'
    show AppDatabase;
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/book_content.dart';

void main() {
  for (final mode in ['same', 'database', 'rule', 'no-dao']) {
    test('inflight ownership: $mode', () async {
      final a = AppDatabase.forTesting(NativeDatabase.memory());
      final b = AppDatabase.forTesting(NativeDatabase.memory());
      final ca = CacheDao(a), cb = CacheDao(mode == 'database' ? b : a);
      await a.customSelect('SELECT 1').get();
      await b.customSelect('SELECT 1').get();
      final entered = Completer<void>(), release = Completer<void>();
      var requests = 0;
      BookContentService
          .webViewLoaderOverride = (url, {webJs, headers, proxy}) async {
        requests++;
        if (!entered.isCompleted) entered.complete();
        await release.future;
        return '<html><body><p id="a">甲库正文</p><p id="b">乙库正文</p></body></html>';
      };
      const book = Book(bookUrl: 'https://scope.invalid/book', name: '隔离测试');
      final chapter = BookChapter(
        url: 'https://scope.invalid/chapter,${jsonEncode({'webView': true})}',
        baseUrl: book.bookUrl,
        bookUrl: book.bookUrl,
        index: 0,
        title: '章',
      );
      final sa = BookSource(
        bookSourceUrl: 'https://scope.invalid',
        ruleContent: jsonEncode({'content': '#a@text'}),
      );
      final sb = mode == 'rule'
          ? sa.copyWith(ruleContent: jsonEncode({'content': '#b@text'}))
          : mode == 'no-dao'
          ? sa.copyWith()
          : sa;
      try {
        final first = BookContentService.getContent(
          source: sa,
          book: book,
          chapter: chapter,
          cacheDao: mode == 'no-dao' ? null : ca,
          forceRefresh: true,
        );
        await entered.future.timeout(const Duration(seconds: 5));
        final second = BookContentService.getContent(
          source: sb,
          book: book,
          chapter: chapter,
          cacheDao: mode == 'no-dao' ? null : cb,
          forceRefresh: true,
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        release.complete();
        final values = await Future.wait([first, second]);
        expect(requests, mode == 'same' ? 1 : 2);
        expect(values.first, contains('甲库正文'));
        expect(values.last, contains(mode == 'rule' ? '乙库正文' : '甲库正文'));
        if (mode != 'no-dao') {
          expect(
            await cb.getCacheValue(
              BookContentService.contentCacheKey(book.bookUrl, chapter.url),
            ),
            isNotNull,
          );
        }
      } finally {
        if (!release.isCompleted) release.complete();
        BookContentService.webViewLoaderOverride = null;
        await a.close();
        await b.close();
      }
    });
  }
}
