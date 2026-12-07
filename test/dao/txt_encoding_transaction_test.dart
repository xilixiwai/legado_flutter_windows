import 'dart:convert';
import 'dart:io';

import 'package:charset/charset.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';

// Mutate after the last nontransactional snapshot SELECT has returned its rows,
// before proof IO and the outer transaction; the competing write must survive.
class _SnapshotMutation extends QueryInterceptor {
  Future<void> Function(QueryExecutor executor)? mutate;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    final rows = await super.runSelect(executor, statement, args);
    if (executor is! TransactionExecutor &&
        statement.contains('FROM "chapters"') &&
        mutate != null) {
      final action = mutate!;
      mutate = null;
      await action(executor);
    }
    return rows;
  }
}

void main() {
  late AppDatabase db;
  late LocalBookReaderService service;
  late _SnapshotMutation interceptor;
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
    interceptor = _SnapshotMutation();
    db = AppDatabase.forTesting(
      NativeDatabase.memory().interceptWith(interceptor),
    );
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
    expect(before.totalChapterNum, 2);
    expect(await commit(), 1);
    final saved = await db.select(db.books).getSingle();
    expect(saved.toJson(), {
      ...before.toJson(),
      'totalChapterNum': 3,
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

  Future<({String url, File file, FileStat stat, List<ChapterInfo> fresh})>
  safeFixture({int? chunkBytes, int count = 2}) async {
    final dir = await Directory.systemTemp.createTemp('txt-bookmark-proof-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/safe.txt');
    final safeUrl = 'local://${file.path}';
    final preface = utf8.encode('PREFACE\n');
    final old = <ChapterInfo>[];
    final stream = file.openWrite();
    stream.add(preface);
    var start = preface.length;
    for (var i = 0; i < count; i++) {
      final bytes = utf8.encode(
        chunkBytes == null
            ? 'Chapter 1 Same\r\n\t same body number $i\r\n\r\n'
            : 'a' * chunkBytes,
      );
      stream.add(bytes);
      old.add(
        ChapterInfo(
          title: 'Chapter 1 Same',
          startByte: start,
          endByte: start + bytes.length,
        ),
      );
      start += bytes.length;
    }
    await stream.close();
    await db
        .into(db.books)
        .insert(
          BooksCompanion.insert(
            bookUrl: Value(safeUrl),
            charset: const Value('Latin1'),
            durChapterPos: const Value(7),
          ),
        );
    await service.saveChaptersToDb(safeUrl, old);
    for (var i = 0; i < count; i++) {
      await db
          .into(db.bookmarks)
          .insert(
            BookmarksCompanion.insert(
              bookUrl: safeUrl,
              bookName: const Value('书名'),
              bookAuthor: const Value('作者'),
              chapterUrl: Value('$safeUrl#chapter=$i'),
              chapterName: const Value('显示名不参与章身份'),
              pagePos: const Value('offset:19'),
              pageIndex: const Value(7),
              content: const Value('摘录𠀀😀'),
              time: const Value(123),
              variable: const Value('完整保留变量'),
            ),
          );
    }
    await db
        .into(db.caches)
        .insert(
          CachesCompanion.insert(
            key: 'wordcount_${safeUrl}_0',
            value: const Value('旧字数'),
          ),
        );
    return (
      url: safeUrl,
      file: file,
      stat: await file.stat(),
      fresh: [
        ChapterInfo(title: '前言', startByte: 0, endByte: preface.length),
        ...old,
      ],
    );
  }

  test('完整解码输入不变时双书签两阶段移位且只改地址', () async {
    final f = await safeFixture();
    final before = await db.select(db.bookmarks).get();
    expect(
      await service.saveChaptersAndCharsetToDb(
        f.url,
        f.fresh,
        charset: 'UTF-8',
        currentChapterIndex: 0,
        isActive: () => true,
        scannedFileStat: f.stat,
      ),
      1,
    );
    final after = await db.select(db.bookmarks).get();
    for (var i = 0; i < before.length; i++) {
      expect(after[i].toJson(), {
        ...before[i].toJson(),
        'chapterUrl': '${f.url}#chapter=${i + 1}',
      });
    }
    expect((await db.select(db.books).get()).last.durChapterPos, 0);
    expect(
      (await db.select(db.caches).get()).any(
        (c) => c.key == 'wordcount_${f.url}_0',
      ),
      isFalse,
    );
  });

  test('GBK到GB18030以相同中文解码输入迁移，不按编码标签一概拒绝', () async {
    final f = await safeFixture();
    final bytes = await f.file.readAsBytes();
    final at = f.fresh[1].startByte + 'Chapter 1 Same\r\n\t '.length;
    bytes.setRange(at, at + 4, GbkCodec().encode('中文'));
    await f.file.writeAsBytes(bytes);
    await (db.update(db.books)..where((b) => b.bookUrl.equals(f.url))).write(
      const BooksCompanion(charset: Value('GBK')),
    );
    expect(
      await service.saveChaptersAndCharsetToDb(
        f.url,
        f.fresh,
        charset: 'GB18030',
        currentChapterIndex: 0,
        isActive: () => true,
        scannedFileStat: await f.file.stat(),
      ),
      1,
    );
    expect((await db.select(db.bookmarks).get()).map((m) => m.chapterUrl), [
      '${f.url}#chapter=1',
      '${f.url}#chapter=2',
    ]);
  });

  test('恰好4MiB且同章多个书签按章去重，不重复累计字节预算', () async {
    final f = await safeFixture(chunkBytes: 4 * 1024 * 1024, count: 1);
    for (var i = 0; i < 9; i++) {
      await db
          .into(db.bookmarks)
          .insert(
            BookmarksCompanion.insert(
              bookUrl: f.url,
              chapterUrl: Value('${f.url}#chapter=0'),
              pageIndex: Value(10 + i),
              pagePos: Value('offset:${20 + i}'),
            ),
          );
    }
    expect(
      await service.saveChaptersAndCharsetToDb(
        f.url,
        f.fresh,
        charset: 'UTF-8',
        currentChapterIndex: 0,
        isActive: () => true,
        scannedFileStat: f.stat,
      ),
      1,
    );
    expect(
      (await db.select(db.bookmarks).get()).every(
        (m) => m.chapterUrl == '${f.url}#chapter=1',
      ),
      isTrue,
    );
  });

  for (final fault in [
    '书签第一次UPDATE',
    '书签最终UPDATE',
    '目录INSERT',
    '编码UPDATE',
    '字数DELETE',
  ]) {
    test('安全书签证明通过后$fault失败仍整笔回滚', () async {
      final f = await safeFixture();
      final sql = switch (fault) {
        '书签第一次UPDATE' => 'BEFORE UPDATE ON bookmarks',
        '书签最终UPDATE' =>
          '''BEFORE UPDATE ON bookmarks
          WHEN NEW.chapter_url LIKE '%#chapter=%' ''',
        '目录INSERT' => 'BEFORE INSERT ON chapters',
        '编码UPDATE' => 'BEFORE UPDATE OF charset ON books',
        _ => 'BEFORE DELETE ON caches',
      };
      await db.customStatement(
        'CREATE TRIGGER reject_safe $sql '
        "BEGIN SELECT RAISE(ABORT, 'safe migration fault'); END",
      );
      final before = await snapshot();
      await expectLater(
        service.saveChaptersAndCharsetToDb(
          f.url,
          f.fresh,
          charset: 'UTF-8',
          currentChapterIndex: 0,
          isActive: () => true,
          scannedFileStat: f.stat,
        ),
        throwsA(isA<Exception>()),
      );
      expect(await snapshot(), before);
    });
  }

  for (final invalid in [
    'offset:-1',
    'offset:broken',
    'offset:+19',
    'offset:019',
    '0.5',
    '',
    'legacy',
  ]) {
    test('混合安全书签与$invalid整笔拒绝，不删除旧记录', () async {
      final f = await safeFixture();
      await (db.update(
        db.bookmarks,
      )..where((m) => m.chapterUrl.equals('${f.url}#chapter=1'))).write(
        BookmarksCompanion(
          pagePos: Value(invalid),
          chapterUrl: invalid == 'legacy'
              ? const Value('Chapter 1 Same')
              : const Value.absent(),
        ),
      );
      final before = await snapshot();
      await expectLater(
        service.saveChaptersAndCharsetToDb(
          f.url,
          f.fresh,
          charset: 'UTF-8',
          currentChapterIndex: 0,
          isActive: () => true,
          scannedFileStat: f.stat,
        ),
        throwsStateError,
      );
      expect(await snapshot(), before);
    });
  }
  for (final invalid in ['标题', '结束', '重复新锚', '重复旧锚', '卷', '解码文本', '自动', '未知']) {
    test('$invalid无法证明正文坐标不变时保留全部数据', () async {
      final f = await safeFixture();
      var fresh = f.fresh;
      var charset = 'UTF-8';
      var stat = f.stat;
      final c = fresh[1];
      if (invalid == '标题' || invalid == '结束' || invalid == '卷') {
        fresh = [...fresh];
        fresh[1] = ChapterInfo(
          title: invalid == '标题' ? '不同标题' : c.title,
          startByte: c.startByte,
          endByte: c.endByte - (invalid == '结束' ? 1 : 0),
          isVolume: invalid == '卷',
        );
      } else if (invalid == '重复新锚') {
        fresh = [...fresh, c];
      } else if (invalid == '重复旧锚') {
        await (db.update(db.chapters)
              ..where((r) => r.bookUrl.equals(f.url) & r.index.equals(1)))
            .write(ChaptersCompanion(start: Value(c.startByte)));
      } else if (invalid == '解码文本') {
        final bytes = await f.file.readAsBytes();
        // Same byte length, valid UTF8 pair; Latin1 yields two different units.
        bytes[c.endByte - 3] = 0xc3;
        bytes[c.endByte - 2] = 0xa9;
        await f.file.writeAsBytes(bytes);
        stat = await f.file.stat();
      } else {
        charset = invalid == '自动' ? '' : 'unknown';
      }
      final before = await snapshot();
      await expectLater(
        service.saveChaptersAndCharsetToDb(
          f.url,
          fresh,
          charset: charset,
          currentChapterIndex: 0,
          isActive: () => true,
          scannedFileStat: stat,
        ),
        throwsStateError,
      );
      expect(await snapshot(), before);
    });
  }

  for (final changed in ['书签字段', '新增书签', '删除书签', '旧目录', '保存编码']) {
    test('事务前$changed改变使证明过期，保留外部变化不提交新目录', () async {
      final f = await safeFixture();
      final before = await snapshot();
      int? addedId;
      interceptor.mutate = (executor) async {
        switch (changed) {
          case '书签字段':
            await executor.runUpdate(
              'UPDATE bookmarks SET variable = ? WHERE book_url = ?',
              ['新变量', f.url],
            );
          case '新增书签':
            addedId = await executor.runInsert(
              'INSERT INTO bookmarks (book_url,chapter_url,page_index,page_pos) VALUES (?,?,?,?)',
              [f.url, '${f.url}#chapter=0', 9, 'offset:20'],
            );
          case '删除书签':
            await executor.runDelete(
              'DELETE FROM bookmarks WHERE book_url = ? AND chapter_url = ?',
              [f.url, '${f.url}#chapter=1'],
            );
          case '旧目录':
            await executor.runUpdate(
              'UPDATE chapters SET title = ? WHERE book_url = ?',
              ['外部标题', f.url],
            );
          case '保存编码':
            await executor.runUpdate(
              'UPDATE books SET charset = ? WHERE book_url = ?',
              ['GBK', f.url],
            );
        }
      };
      await expectLater(
        service.saveChaptersAndCharsetToDb(
          f.url,
          f.fresh,
          charset: 'UTF-8',
          currentChapterIndex: 0,
          isActive: () => true,
          scannedFileStat: f.stat,
        ),
        throwsStateError,
      );
      final expected = jsonDecode(jsonEncode(before)) as Map<String, dynamic>;
      if (changed == '保存编码') {
        (expected['books'] as List).singleWhere(
          (dynamic b) => b['bookUrl'] == f.url,
        )['charset'] = 'GBK';
      } else if (changed == '旧目录') {
        for (final c in expected['chapters'] as List) {
          if (c['bookUrl'] == f.url) c['title'] = '外部标题';
        }
      } else if (changed == '书签字段') {
        for (final m in expected['bookmarks'] as List) {
          m['variable'] = '新变量';
        }
      } else if (changed == '删除书签') {
        (expected['bookmarks'] as List).removeWhere(
          (dynamic m) => m['chapterUrl'] == '${f.url}#chapter=1',
        );
      } else {
        (expected['bookmarks'] as List).add({
          'id': addedId,
          'bookUrl': f.url,
          'bookName': '',
          'bookAuthor': '',
          'chapterName': '',
          'chapterUrl': '${f.url}#chapter=0',
          'pageIndex': 9,
          'pagePos': 'offset:20',
          'content': null,
          'time': 0,
          'variable': null,
        });
      }
      expect(await snapshot(), expected);
    });
  }

  for (final phase in ['证明前', '证明后']) {
    test('$phase文件改变不能沿用扫描fingerprint提交', () async {
      final f = await safeFixture();
      final before = await snapshot();
      if (phase == '证明前') {
        await f.file.writeAsString('extra', mode: FileMode.append);
      }
      var calls = 0;
      await expectLater(
        service.saveChaptersAndCharsetToDb(
          f.url,
          f.fresh,
          charset: 'UTF-8',
          currentChapterIndex: 0,
          isActive: () {
            // Two distinct referenced chapters are checked before transaction.
            if (phase == '证明后' && ++calls == 3) {
              f.file.writeAsStringSync('extra', mode: FileMode.append);
            }
            return true;
          },
          scannedFileStat: f.stat,
        ),
        throwsStateError,
      );
      expect(await snapshot(), before);
    });
  }
  for (final total in [false, true]) {
    test(total ? '去重后累计超过32MiB整笔拒绝' : '单章超过4MiB整笔拒绝', () async {
      final f = await safeFixture(
        chunkBytes: 4 * 1024 * 1024 + (total ? 0 : 1),
        count: total ? 9 : 1,
      );
      final before = await snapshot();
      await expectLater(
        service.saveChaptersAndCharsetToDb(
          f.url,
          f.fresh,
          charset: 'UTF-8',
          currentChapterIndex: 0,
          isActive: () => true,
          scannedFileStat: f.stat,
        ),
        throwsStateError,
      );
      expect(await snapshot(), before);
    });
  }
}
