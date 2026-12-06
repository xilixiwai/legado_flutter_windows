import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_chapter_dao.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/local_book/local_book_import_service.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';

void main() {
  late AppDatabase database;
  late LocalBookReaderService reader;
  late Directory directory;
  const bookUrl = 'local://catalog-progress.txt';
  const original = Book(
    bookUrl: bookUrl,
    name: '本地目录进度',
    charset: 'UTF-8',
    durChapterIndex: 3,
    durChapterPos: 9,
    durChapterTime: 77,
    wordCount: '12345',
    readConfig: '{"fontSize":22}',
  );
  const chapters = [
    ChapterInfo(title: '第一卷', startByte: 0, endByte: 0, isVolume: true),
    ChapterInfo(title: '第一章', startByte: 0, endByte: 40),
    ChapterInfo(title: '第二卷', startByte: 40, endByte: 40, isVolume: true),
    ChapterInfo(title: '第二章', startByte: 40, endByte: 80),
  ];

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    reader = LocalBookReaderService(database);
    directory = await Directory.systemTemp.createTemp(
      'local-catalog-progress-',
    );
    await BookDao(database).insertOrUpdateEntity(original);
  });

  tearDown(() async {
    reader.releaseEpubSession();
    await database.close();
    await directory.delete(recursive: true);
  });

  Future<void> saveLegacyCatalog() async {
    await BookChapterDao(database).importChapters([
      for (var i = 0; i < chapters.length; i++)
        ChaptersCompanion.insert(
          url: '$bookUrl#chapter=$i',
          title: chapters[i].title,
          baseUrl: bookUrl,
          bookUrl: bookUrl,
          index: i,
          isVolume: Value(chapters[i].isVolume),
          start: Value(chapters[i].startByte),
          end: Value(chapters[i].endByte),
        ),
    ]);
  }

  test('本地目录保存同步有效总数，原始章节下标及阅读字段保持', () async {
    await reader.saveChaptersToDb(bookUrl, chapters);

    final stored = (await BookDao(database).getBookEntityByUrl(bookUrl))!;
    expect(stored.toJson(), original.copyWith(totalChapterNum: 2).toJson());
    final rows = await BookChapterDao(database).getChaptersByBookUrl(bookUrl);
    expect(rows.map((chapter) => chapter.index), [0, 1, 2, 3]);
    expect(rows.map((chapter) => chapter.isVolume), [true, false, true, false]);
  });

  test('存量本地缓存目录加载幂等回填，既有进度不迁移', () async {
    await saveLegacyCatalog();
    expect((await BookDao(database).getBookByUrl(bookUrl))!.totalChapterNum, 0);

    for (var attempt = 0; attempt < 2; attempt++) {
      final loaded = await reader.getChaptersFromDb(original);
      expect(
        loaded.map((chapter) => chapter.title),
        chapters.map((c) => c.title),
      );
      final stored = (await BookDao(database).getBookEntityByUrl(bookUrl))!;
      expect(stored.toJson(), original.copyWith(totalChapterNum: 2).toJson());
    }
  });

  test('无缓存或纯结构目录不会清零已有可靠分母', () async {
    await BookDao(database).updateTotalChapterNum(bookUrl, 12);
    expect(await reader.getChaptersFromDb(original), isEmpty);
    await reader.saveChaptersToDb(bookUrl, [chapters.first]);
    await reader.getChaptersFromDb(original);

    final stored = (await BookDao(database).getBookEntityByUrl(bookUrl))!;
    expect(stored.toJson(), original.copyWith(totalChapterNum: 12).toJson());
  });

  test('总数元数据写入失败仍返回既有可读目录', () async {
    await saveLegacyCatalog();
    await database.customStatement('''
      CREATE TRIGGER reject_catalog_total BEFORE UPDATE OF total_chapter_num ON books
      BEGIN SELECT RAISE(FAIL, 'injected metadata failure'); END
    ''');

    final loaded = await reader.getChaptersFromDb(original);

    expect(
      loaded.map((chapter) => chapter.title),
      chapters.map((c) => c.title),
    );
    expect((await BookDao(database).getBookByUrl(bookUrl))!.totalChapterNum, 0);
  });

  for (final previousTotal in [0, 7]) {
    test('不连续目录可读取和重复导入但不改写原总数$previousTotal', () async {
      final file = await File(
        '${directory.path}/partial.txt',
      ).writeAsString('正文');
      final existing = original.copyWith(
        bookUrl: 'local://${file.path}',
        totalChapterNum: previousTotal,
      );
      await BookDao(database).insertOrUpdateEntity(existing);
      await BookChapterDao(database).importChapters([
        for (final index in [0, 2])
          ChaptersCompanion.insert(
            url: '${existing.bookUrl}#chapter=$index',
            title: '章节$index',
            baseUrl: existing.bookUrl,
            bookUrl: existing.bookUrl,
            index: index,
          ),
      ]);

      final loaded = await reader.getChaptersFromDb(existing);
      expect(loaded.map((chapter) => chapter.title), ['章节0', '章节2']);
      expect(
        (await BookDao(
          database,
        ).getBookEntityByUrl(existing.bookUrl))!.toJson(),
        existing.toJson(),
      );

      final added = await LocalBookImportService(
        database,
      ).addBookFromFile(file);
      expect(added!.toJson(), existing.toJson());
      expect(
        (await BookDao(
          database,
        ).getBookEntityByUrl(existing.bookUrl))!.toJson(),
        existing.toJson(),
      );
    });
  }

  test('编码目录提交成功时原子更新总数与保守位置', () async {
    await saveLegacyCatalog();
    final refreshed = [
      ...chapters,
      const ChapterInfo(title: '第三章', startByte: 80, endByte: 120),
    ];
    final relocated = await reader.saveChaptersAndCharsetToDb(
      bookUrl,
      refreshed,
      charset: 'UTF-8',
      currentChapterIndex: 3,
      isActive: () => true,
    );

    expect(relocated, 3);
    final stored = (await BookDao(database).getBookByUrl(bookUrl))!;
    expect(stored.totalChapterNum, 3);
    expect(stored.durChapterIndex, 3);
    expect(stored.durChapterPos, 0);
    expect(stored.charset, 'UTF-8');
  });

  test('编码目录末端校验失败时总数和目录随原事务一起回滚', () async {
    await saveLegacyCatalog();
    await BookDao(database).updateTotalChapterNum(bookUrl, 2);
    final beforeBook = (await BookDao(database).getBookByUrl(bookUrl))!;
    final beforeChapters = await BookChapterDao(
      database,
    ).getChaptersByBookUrl(bookUrl);
    var activeChecks = 0;

    await expectLater(
      reader.saveChaptersAndCharsetToDb(
        bookUrl,
        [
          ...chapters,
          const ChapterInfo(title: '第三章', startByte: 80, endByte: 120),
        ],
        charset: 'UTF-8',
        currentChapterIndex: 3,
        isActive: () => ++activeChecks == 1,
      ),
      throwsStateError,
    );

    expect(await BookDao(database).getBookByUrl(bookUrl), beforeBook);
    expect(
      await BookChapterDao(database).getChaptersByBookUrl(bookUrl),
      beforeChapters,
    );
  });

  test('首次只导入路径保持未知总数，不因导入主动扫描', () async {
    final file = await File(
      '${directory.path}/unparsed.txt',
    ).writeAsString('第一章 开始\n正文\n第二章 继续\n正文');
    final added = await LocalBookImportService(database).addBookFromFile(file);

    expect(added, isNotNull);
    expect(added!.totalChapterNum, 0);
    expect(
      await BookChapterDao(database).getChaptersByBookUrl(added.bookUrl),
      isEmpty,
    );
  });

  test('重复导入返回已有阅读字段及有效总数，不被新建零值实体覆盖', () async {
    final file = await File(
      '${directory.path}/existing.txt',
    ).writeAsString('正文');
    final existing = original.copyWith(bookUrl: 'local://${file.path}');
    await BookDao(database).insertOrUpdateEntity(existing);
    await reader.saveChaptersToDb(existing.bookUrl, chapters);
    await (database.update(database.books)
          ..where((row) => row.bookUrl.equals(existing.bookUrl)))
        .write(const BooksCompanion(totalChapterNum: Value(0)));

    final added = await LocalBookImportService(database).addBookFromFile(file);

    expect(added!.toJson(), existing.copyWith(totalChapterNum: 2).toJson());
    expect(
      (await BookDao(database).getBookByUrl(existing.bookUrl))!.totalChapterNum,
      2,
    );
  });
}
