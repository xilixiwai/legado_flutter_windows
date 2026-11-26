import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/ui/reader/chapter_word_count_controller.dart';

void main() {
  late Directory root;
  late File file;
  late Book book;
  const chapters = [ChapterInfo(title: '正文', startByte: 0, endByte: 4)];
  Future<LocalWordCountIdentity?> capture(
    Book value, [
    List<ChapterInfo> directory = chapters,
  ]) => ChapterWordCountController.localCacheIdentity(
    value,
    [],
    directory,
    charset: value.charset,
  );
  setUp(() async {
    root = await Directory.systemTemp.createTemp('wordcount-identity-253-');
    file = await File('${root.path}/book.txt').writeAsString('ABCD');
    book = Book(
      bookUrl: 'local://${file.path}',
      origin: 'local',
      name: '身份',
      charset: 'UTF-8',
    );
  });
  tearDown(() async {
    expect(
      root.absolute.path.startsWith(Directory.systemTemp.absolute.path),
      isTrue,
    );
    await root.delete(recursive: true);
  });

  test('同文件和目录暖身份稳定，编码和章节边界分别隔离', () async {
    final first = (await capture(book))!;
    final warm = (await capture(book))!;
    expect(first.scope, warm.scope);
    final encoded = (await capture(book.copyWith(charset: 'Latin1')))!;
    expect(first.scope, isNot(encoded.scope));
    final recut = (await capture(book, const [
      ChapterInfo(title: '正文', startByte: 0, endByte: 3),
    ]))!;
    expect(first.scope, isNot(recut.scope));
    expect(await first.isCurrent(), isTrue);
  });

  test('完整文件身份的有效暖缓存可跨Controller复用而不重读正文', () async {
    final first = (await capture(book))!;
    expect(first.scope, isNotNull);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final dao = CacheDao(db);
    var controller = ChapterWordCountController(onUpdated: () {});
    try {
      await controller.preload(
        bookUrl: book.bookUrl,
        chapters: chapters,
        cacheDao: dao,
        cacheScope: first.scope,
        isContentCurrent: first.isCurrent,
        readContent: (_) async => 'ABCD',
      );
      controller.cancelPreload();
      controller = ChapterWordCountController(onUpdated: () {});
      final warm = (await capture(book))!;
      expect(warm.scope, first.scope);
      var reads = 0;
      await controller.preload(
        bookUrl: book.bookUrl,
        chapters: chapters,
        cacheDao: dao,
        cacheScope: warm.scope,
        isContentCurrent: warm.isCurrent,
        readContent: (_) async {
          reads++;
          return '不应重新读取';
        },
      );
      expect(reads, 0);
      expect(controller.counts, {0: 4});
    } finally {
      controller.cancelPreload();
      await db.close();
    }
  });

  for (final charset in [null, '', 'unknown']) {
    test('自动或未知编码$charset只保留即时计数，不读写准确持久值', () async {
      final automatic = Book(
        bookUrl: book.bookUrl,
        origin: book.origin,
        name: book.name,
        charset: charset,
      );
      final identity = (await capture(automatic))!;
      expect(identity.scope, isNull);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final dao = CacheDao(db);
      final controller = ChapterWordCountController(onUpdated: () {});
      try {
        await controller.preload(
          bookUrl: book.bookUrl,
          chapters: chapters,
          cacheDao: dao,
          cacheScope: identity.scope,
          isContentCurrent: identity.isCurrent,
          readContent: (_) async => 'ABCD',
        );
        expect(controller.counts, {0: 4});
        expect(await dao.getAllCaches(), isEmpty);
      } finally {
        controller.cancelPreload();
        await db.close();
      }
    });
  }

  test('读取期间等长改写文件，拒绝写入跨身份字数', () async {
    final identity = (await capture(book))!;
    final before = await file.stat();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final dao = CacheDao(db);
    final controller = ChapterWordCountController(onUpdated: () {});
    try {
      await controller.preload(
        bookUrl: book.bookUrl,
        chapters: chapters,
        cacheDao: dao,
        cacheScope: identity.scope,
        isContentCurrent: identity.isCurrent,
        readContent: (_) async {
          await file.writeAsString('A   ', flush: true);
          await file.setLastModified(
            before.modified.add(const Duration(seconds: 2)),
          );
          return 'ABCD';
        },
      );
      expect(controller.counts, isEmpty);
      expect(await dao.getAllCaches(), isEmpty);
      expect(await identity.isCurrent(), isFalse);
    } finally {
      controller.cancelPreload();
      await db.close();
    }
  });

  test('文件缺失或目录不能产生持久身份', () async {
    await file.delete();
    expect(await capture(book), isNull);
    await Directory(file.path).create();
    expect(await capture(book), isNull);
  });

  test('相同scope的旧格式与其他decoder修订缓存均不被接受', () async {
    final identity = (await capture(book))!;
    expect(
      ChapterWordCountController.decodeCachedCount(
        'visible-v1|${identity.scope}|999',
        scope: identity.scope!,
      ),
      isNull,
    );
    expect(
      ChapterWordCountController.decodeCachedCount(
        'visible-v2|previous-decoder|999',
        scope: identity.scope!,
      ),
      isNull,
    );
    expect(
      ChapterWordCountController.decodeCachedCount(
        ChapterWordCountController.encodeCachedCount(4, scope: identity.scope!),
        scope: identity.scope!,
      ),
      4,
    );
  });
}
