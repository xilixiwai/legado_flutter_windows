import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

/// 章节重扫后的书签对齐：书签 chapterUrl 里的章节索引按 startByte
/// 映射到新目录，不能安全对齐时保留原目录与书签。
void main() {
  late AppDatabase db;
  late LocalBookReaderService service;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    service = LocalBookReaderService(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> insertBookmark(String chapterUrl, String chapterName) async {
    await db
        .into(db.bookmarks)
        .insert(
          BookmarksCompanion.insert(
            bookUrl: 'local://C:/book.txt',
            chapterUrl: Value(chapterUrl),
            chapterName: Value(chapterName),
          ),
        );
  }

  Future<List<String>> bookmarkUrls() async {
    final marks = await db.select(db.bookmarks).get();
    return marks.map((m) => m.chapterUrl).toList();
  }

  ChapterInfo chapter(String title, int start, int end) =>
      ChapterInfo(title: title, startByte: start, endByte: end);

  Future<Map<String, Object>> snapshot() async => {
    'marks': (await db.select(db.bookmarks).get())
        .map((m) => m.toJson())
        .toList(),
    'chapters': (await db.select(db.chapters).get())
        .map((c) => c.toJson())
        .toList(),
  };

  Future<void> seedPair(List<int> starts, {bool differentPages = false}) async {
    const bookUrl = 'local://C:/book.txt';
    await service.saveChaptersToDb(bookUrl, [
      for (final start in starts) chapter('原章$start', start, start + 100),
    ]);
    for (var i = 0; i < starts.length; i++) {
      await db
          .into(db.bookmarks)
          .insert(
            BookmarksCompanion.insert(
              bookUrl: bookUrl,
              chapterUrl: Value('$bookUrl#chapter=$i'),
              chapterName: Value('原章${starts[i]}'),
              pageIndex: Value(differentPages ? i : 0),
              pagePos: const Value('offset:40'),
              content: Value('摘录$i𠀀😀'),
              time: Value(123456 + i),
              variable: Value('变量$i'),
            ),
          );
    }
  }

  for (final scenario in [
    (name: '索引交换', old: [100, 200], next: [200, 100], expected: [1, 0]),
    (name: '共同前移', old: [100, 200, 300], next: [200, 300], expected: [0, 1]),
    (name: '同章不同页', old: [100, 100], next: [100], expected: [0, 0]),
  ]) {
    test('${scenario.name}的书签迁移与更新顺序无关且逐字段保留', () async {
      const bookUrl = 'local://C:/book.txt';
      await seedPair(scenario.old, differentPages: scenario.name == '同章不同页');
      if (scenario.name == '共同前移') {
        await (db.delete(
          db.bookmarks,
        )..where((t) => t.chapterUrl.equals('$bookUrl#chapter=0'))).go();
      }
      final before = await db.select(db.bookmarks).get();
      await service.saveChaptersToDb(bookUrl, [
        for (final start in scenario.next)
          chapter('新章$start', start, start + 100),
      ]);
      final after = await db.select(db.bookmarks).get();
      expect(after, hasLength(before.length));
      for (var i = 0; i < before.length; i++) {
        final actual = after.singleWhere((m) => m.id == before[i].id).toJson();
        expect(actual, {
          ...before[i].toJson(),
          'chapterUrl': '$bookUrl#chapter=${scenario.expected[i]}',
        });
      }
    });
  }

  test('最终同章同页冲突时整笔拒绝且目录和书签逐字段不变', () async {
    const bookUrl = 'local://C:/book.txt';
    await seedPair([100, 100]);
    final before = await snapshot();
    await expectLater(
      service.saveChaptersToDb(bookUrl, [chapter('合并章', 100, 200)]),
      throwsStateError,
    );
    expect(await snapshot(), before);
  });

  test('未匹配旧索引被另一可读章复用时拒绝，不静默重定向', () async {
    const bookUrl = 'local://C:/book.txt';
    await seedPair([100, 200]);
    final before = await snapshot();
    await expectLater(
      service.saveChaptersToDb(bookUrl, [
        chapter('新章', 0, 100),
        chapter('原章100', 100, 200),
      ]),
      throwsStateError,
    );
    expect(await snapshot(), before);
  });

  test('外来后缀地址与已占临时候选均不被迁移或覆盖', () async {
    const bookUrl = 'local://C:/book.txt';
    await seedPair([100]);
    await insertBookmark('foreign#chapter=0', '外来地址');
    await insertBookmark('$bookUrl#bookmark-rescan=0', '已占候选');
    final before = await db.select(db.bookmarks).get();
    await service.saveChaptersToDb(bookUrl, [
      chapter('前言', 0, 100),
      chapter('原章', 100, 200),
    ]);
    final after = await db.select(db.bookmarks).get();
    for (final original in before) {
      expect(after.singleWhere((m) => m.id == original.id).toJson(), {
        ...original.toJson(),
        'chapterUrl': original.chapterUrl == '$bookUrl#chapter=0'
            ? '$bookUrl#chapter=1'
            : original.chapterUrl,
      });
    }
  });

  for (final failDuring in ['书签最终更新', '目录重建']) {
    test('$failDuring真实SQL失败后回滚全部字段，临时地址不泄漏', () async {
      const bookUrl = 'local://C:/book.txt';
      await seedPair([100, 200]);
      final before = await snapshot();
      await db.customStatement(
        failDuring == '书签最终更新'
            ? '''CREATE TRIGGER reject_rescan BEFORE UPDATE ON bookmarks
          WHEN NEW.chapter_url = '$bookUrl#chapter=1' AND OLD.chapter_url LIKE '%#bookmark-rescan=%'
          BEGIN SELECT RAISE(ABORT, 'injected bookmark failure'); END'''
            : '''CREATE TRIGGER reject_rescan BEFORE INSERT ON chapters
          WHEN NEW."index" = 1
          BEGIN SELECT RAISE(ABORT, 'injected chapter failure'); END''',
      );
      await expectLater(
        service.saveChaptersToDb(bookUrl, [
          chapter('前言', 0, 100),
          chapter('第一章', 100, 200),
          chapter('第二章', 200, 300),
        ]),
        throwsA(isA<Exception>()),
      );
      expect(await snapshot(), before);
    });
  }

  test('章节重排后书签按 startByte 对齐到新索引', () async {
    const bookUrl = 'local://C:/book.txt';

    // 旧目录：3 章
    await service.saveChaptersToDb(bookUrl, [
      chapter('第一章', 0, 100),
      chapter('第二章', 100, 200),
      chapter('第三章', 200, 300),
    ]);
    await insertBookmark('$bookUrl#chapter=2', '第三章');
    await insertBookmark('$bookUrl#chapter=0', '第一章');

    // 新目录：在中间插入了 1 章（作者感言），第三章从索引 2 移到 3
    await service.saveChaptersToDb(bookUrl, [
      chapter('第一章', 0, 100),
      chapter('===上架感言===', 100, 150),
      chapter('第二章', 150, 250),
      chapter('第三章', 200, 300),
    ]);

    final urls = await bookmarkUrls();
    expect(
      urls,
      contains('$bookUrl#chapter=3'),
      reason: '第三章（start=200）的新索引是 3',
    );
    expect(urls, contains('$bookUrl#chapter=0'), reason: '第一章（start=0）位置不变');
  });

  test('前插章节时同页的相邻书签均迁移，不撞仍占用目标地址的旧记录', () async {
    const bookUrl = 'local://C:/book.txt';
    await service.saveChaptersToDb(bookUrl, [
      chapter('第一章', 100, 200),
      chapter('第二章', 200, 300),
      chapter('第三章', 300, 400),
    ]);
    for (final index in [1, 2]) {
      await db
          .into(db.bookmarks)
          .insert(
            BookmarksCompanion.insert(
              bookUrl: bookUrl,
              chapterUrl: Value('$bookUrl#chapter=$index'),
              chapterName: Value('原章$index'),
              pageIndex: const Value(0),
              pagePos: const Value('offset:40'),
              content: Value('摘录$index𠀀😀'),
            ),
          );
    }
    final before = await db.select(db.bookmarks).get();
    await service.saveChaptersToDb(bookUrl, [
      chapter('前言', 0, 100),
      chapter('第一章', 100, 200),
      chapter('第二章', 200, 300),
      chapter('第三章', 300, 400),
    ]);
    final after = await db.select(db.bookmarks).get();
    expect(after, hasLength(2));
    for (final original in before) {
      final migrated = after.singleWhere((mark) => mark.id == original.id);
      final oldIndex = int.parse(original.chapterUrl.split('#chapter=').last);
      expect(
        migrated.chapterUrl,
        '$bookUrl#chapter=${oldIndex + 1}',
        reason: '不能先撞UNIQUE后吞错、保存新目录而留下旧书签索引',
      );
      expect(migrated.pageIndex, original.pageIndex);
      expect(migrated.pagePos, original.pagePos);
      expect(migrated.content, original.content);
      expect(migrated.chapterName, original.chapterName);
    }
  });

  test('新目录中找不到对应章节的书签保持原样', () async {
    const bookUrl = 'local://C:/book.txt';
    await service.saveChaptersToDb(bookUrl, [
      chapter('第一章', 0, 100),
      chapter('第二章', 100, 200),
    ]);
    await insertBookmark('$bookUrl#chapter=1', '第二章');

    // 新目录里 start=100 的章节消失了
    await service.saveChaptersToDb(bookUrl, [chapter('第一章', 0, 100)]);

    final urls = await bookmarkUrls();
    expect(urls, contains('$bookUrl#chapter=1'), reason: '对不上的书签保持原样，不做删除');
  });

  test('等长兜底标记随目录持久化并可读回', () async {
    const bookUrl = 'local://C:/book.txt';
    await service.saveChaptersToDb(bookUrl, [
      chapter('第 1 章', 0, 500).withFallback(),
      chapter('第 2 章', 500, 1000).withFallback(),
    ]);

    final rows = await db.select(db.chapters).get();
    expect(rows, isNotEmpty);
    expect(rows.every((c) => c.isFallback), isTrue, reason: '兜底标记应持久化，重开后仍可辨识');
  });

  test('真实TXT补入前言后书签仍指向原章并保持页内位置与摘录', () async {
    final dir = await Directory.systemTemp.createTemp('preface-bookmark-');
    addTearDown(() => dir.delete(recursive: true));
    const bookUrl = 'local://C:/book.txt';
    const prefix = '原目录遗漏的开篇正文。\r\n';
    final first = '第1章 开始\r\n${'正式章节正文。' * 40}\r\n';
    final text = '$prefix$first第2章 继续\r\n后续正文。\r\n';
    final file = await File('${dir.path}/book.txt').writeAsString(text);
    final firstStart = utf8.encode(prefix).length;
    final secondStart = utf8.encode('$prefix$first').length;
    await service.saveChaptersToDb(bookUrl, [
      chapter('第1章 开始', firstStart, secondStart),
      chapter('第2章 继续', secondStart, utf8.encode(text).length),
    ]);
    await db
        .into(db.bookmarks)
        .insert(
          BookmarksCompanion.insert(
            bookUrl: bookUrl,
            chapterUrl: const Value('$bookUrl#chapter=1'),
            chapterName: const Value('第2章 继续'),
            pagePos: const Value('7'),
            content: const Value('后续正文。'),
          ),
        );

    final scanned = await TxtParser.fullScanChapters(file.path);
    expect(scanned.map((c) => c.title), ['前言', '第1章 开始', '第2章 继续']);
    await service.saveChaptersToDb(bookUrl, [
      for (final offset in scanned)
        ChapterInfo(
          title: offset.title,
          startByte: offset.startByte,
          endByte: offset.endByte,
          isVolume: offset.isVolume,
          level: offset.level,
          parentId: offset.parentId,
          isFallback: offset.isFallback,
        ),
    ]);
    final mark = await db.select(db.bookmarks).getSingle();
    expect(mark.chapterUrl, '$bookUrl#chapter=2');
    expect(mark.chapterName, '第2章 继续');
    expect(mark.pagePos, '7');
    expect(mark.content, '后续正文。');
    final rows = await db.select(db.chapters).get();
    expect(rows.singleWhere((c) => c.index == 1).start, firstStart);
    expect(rows.singleWhere((c) => c.index == 2).start, secondStart);
  });
}

extension on ChapterInfo {
  ChapterInfo withFallback() => ChapterInfo(
    title: title,
    startByte: startByte,
    endByte: endByte,
    isVolume: isVolume,
    level: level,
    parentId: parentId,
    isFallback: true,
  );
}
