import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';

void main() {
  late AppDatabase db;
  late LocalBookReaderService service;
  // Literal SQL wildcard characters must not select another book's caches.
  const url = 'local://C:/100%_book.txt';
  const prefix = 'wordcount_${url}_';
  ChapterInfo chapter(String title, int start, {bool volume = false}) =>
      ChapterInfo(
        title: title,
        startByte: start,
        endByte: start + 100,
        isVolume: volume,
      );
  final fresh = [chapter('前言', 0), chapter('首章', 100), chapter('次章', 200)];

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    service = LocalBookReaderService(db);
    await db
        .into(db.books)
        .insert(
          BooksCompanion.insert(
            bookUrl: const Value(url),
            charset: const Value('Latin1'),
            durChapterIndex: const Value(0),
            durChapterPos: const Value(7),
            durChapterTitle: const Value('旧首章'),
            durChapterTime: const Value(123),
            author: const Value('不应变化的作者'),
          ),
        );
    await service.saveChaptersToDb(url, [
      chapter('旧首章', 100),
      chapter('旧次章', 200),
    ]);
    for (final key in [
      '${prefix}0',
      '${prefix}1',
      '${prefix}01',
      'wordcount_${url}_other_0',
      'wordcount_local://C:/100XXbook.txt_0',
      '${prefix}preview',
      'preview_$url',
    ]) {
      await db
          .into(db.caches)
          .insert(
            CachesCompanion.insert(
              key: key,
              value: const Value('旧值'),
              deadline: const Value(0),
            ),
          );
    }
  });
  tearDown(() => db.close());

  Future<Map<String, Object>> snapshot() async => {
    'books': (await db.select(db.books).get()).map((r) => r.toJson()).toList(),
    'chapters': (await db.select(db.chapters).get())
        .map((r) => r.toJson())
        .toList(),
    'bookmarks': (await db.select(db.bookmarks).get())
        .map((r) => r.toJson())
        .toList(),
    'caches': (await db.select(db.caches).get())
        .map((r) => r.toJson())
        .toList(),
  };
  Future<int> commit({
    List<ChapterInfo>? chapters,
    String? charset = 'UTF-8',
    int index = 0,
    bool Function()? active,
  }) => service.saveChaptersAndCharsetToDb(
    url,
    chapters ?? fresh,
    charset: charset,
    currentChapterIndex: index,
    isActive: active ?? () => true,
  );

  test('目录编码和保守章锚页0一起保存，仅失效本书整数后缀字数键', () async {
    final before = await db.select(db.books).getSingle();
    expect(await commit(), 1);
    final saved = await db.select(db.books).getSingle();
    expect(saved.toJson(), {
      ...before.toJson(),
      'charset': 'UTF-8',
      'durChapterIndex': 1,
      'durChapterPos': 0,
      'durChapterTitle': '首章',
      'durChapterTime': saved.durChapterTime,
    });
    expect((await db.select(db.chapters).get()).map((c) => c.title), [
      '前言',
      '首章',
      '次章',
    ]);
    expect((await db.select(db.caches).get()).map((c) => c.key), [
      'wordcount_${url}_other_0',
      'wordcount_local://C:/100XXbook.txt_0',
      '${prefix}preview',
      'preview_$url',
    ]);
  });

  for (final fault in ['目录第二条INSERT', '编码UPDATE', '进度UPDATE', '字数DELETE']) {
    test('$fault故障回滚目录编码进度字数与书签所有字段', () async {
      final before = await snapshot();
      final sql = switch (fault) {
        '目录第二条INSERT' => '''BEFORE INSERT ON chapters WHEN NEW."index" = 1''',
        '编码UPDATE' => 'BEFORE UPDATE OF charset ON books',
        '进度UPDATE' => 'BEFORE UPDATE OF dur_chapter_pos ON books',
        _ => 'BEFORE DELETE ON caches',
      };
      await db.customStatement(
        'CREATE TRIGGER reject_encoding $sql '
        "BEGIN SELECT RAISE(ABORT, 'injected encoding failure'); END",
      );
      await expectLater(commit(), throwsA(isA<Exception>()));
      expect(await snapshot(), before);
    });
  }
  for (final position in ['offset:40', '0.5', 'legacy']) {
    test('跨编码遇到$position书签明确拒绝且逐字段不变', () async {
      await db
          .into(db.bookmarks)
          .insert(
            BookmarksCompanion.insert(
              bookUrl: url,
              chapterUrl: Value(
                position == 'legacy' ? '旧首章' : '$url#chapter=0',
              ),
              chapterName: const Value('旧首章'),
              pagePos: Value(position),
              pageIndex: const Value(7),
              content: const Value('摘录𠀀'),
              time: const Value(123),
              variable: const Value('旧变量'),
            ),
          );
      final before = await snapshot();
      await expectLater(commit(), throwsStateError);
      expect(await snapshot(), before);
    });
  }
  test('同编码重扫仍遵守已有章锚书签迁移合同', () async {
    await db
        .into(db.bookmarks)
        .insert(
          BookmarksCompanion.insert(
            bookUrl: url,
            chapterUrl: const Value('$url#chapter=0'),
            chapterName: const Value('旧首章'),
            pagePos: const Value('offset:40'),
            pageIndex: const Value(7),
            content: const Value('摘录'),
          ),
        );
    final mark = await db.select(db.bookmarks).getSingle();
    await commit(charset: 'Latin1');
    expect((await db.select(db.bookmarks).getSingle()).toJson(), {
      ...mark.toJson(),
      'chapterUrl': '$url#chapter=1',
    });
  });
  test('别的书有书签不阻止本书切换', () async {
    await db
        .into(db.bookmarks)
        .insert(
          BookmarksCompanion.insert(
            bookUrl: 'other',
            chapterUrl: const Value('other#chapter=0'),
          ),
        );
    expect(await commit(), 1);
    expect(
      (await db.select(db.bookmarks).getSingle()).chapterUrl,
      'other#chapter=0',
    );
  });
  for (final scenario in ['无匹配', '重复起点', '卷起点', '旧索引无效']) {
    test('$scenario不猜旧章，回退首个可读章页0', () async {
      final candidates = [
        chapter('卷', scenario == '无匹配' ? 999 : 100, volume: true),
        chapter('首可读', 50),
        if (scenario == '重复起点') ...[chapter('甲', 100), chapter('乙', 100)],
      ];
      expect(
        await commit(chapters: candidates, index: scenario == '旧索引无效' ? 99 : 0),
        1,
      );
      final book = await db.select(db.books).getSingle();
      expect((book.durChapterIndex, book.durChapterPos), (1, 0));
    });
  }
  for (final scenario in ['空目录', '全卷', '书已删除', '开始已失效', '提交前已失效']) {
    test('$scenario整笔拒绝且不泄漏部分提交', () async {
      if (scenario == '书已删除') await db.delete(db.books).go();
      final before = await snapshot();
      var calls = 0;
      await expectLater(
        commit(
          chapters: scenario == '空目录'
              ? []
              : scenario == '全卷'
              ? [chapter('卷', 0, volume: true)]
              : null,
          active: () => scenario == '开始已失效'
              ? false
              : scenario != '提交前已失效' || ++calls == 1,
        ),
        throwsStateError,
      );
      expect(await snapshot(), before);
    });
  }
}
