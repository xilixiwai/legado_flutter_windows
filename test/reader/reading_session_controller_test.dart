import 'dart:async';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/reading_session_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/ui/reader/reading_session_controller.dart';

class _InsertGate extends QueryInterceptor {
  bool armed = false;
  int failures = 0;
  final reached = Completer<void>();
  final release = Completer<void>();

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (statement.startsWith('INSERT INTO reading_sessions')) {
      if (armed) {
        armed = false;
        reached.complete();
        await release.future;
      }
      if (failures > 0) {
        failures--;
        throw StateError('injected statistics write failure');
      }
    }
    await super.runCustom(executor, statement, args);
  }
}

void main() {
  late AppDatabase db;
  late ReadingSessionController controller;
  late _InsertGate gate;
  var now = 0;

  setUp(() {
    now = 0;
    gate = _InsertGate();
    db = AppDatabase.forTesting(NativeDatabase.memory().interceptWith(gate));
    controller = ReadingSessionController(elapsedMilliseconds: () => now);
  });

  tearDown(() async {
    if (!gate.release.isCompleted) gate.release.complete();
    await controller.end();
    await ReadingSessionDao.waitForPendingWrites(db);
    await db.close();
  });

  void startSession({String bookUrl = 'book-1'}) {
    controller.start(db: db, bookUrl: bookUrl, bookName: '测试书');
  }

  void show(String text, {Object chapter = 0, int offset = 0}) =>
      controller.addPageText(text, chapterKey: chapter, startOffset: offset);

  group('ReadingSessionController S2', () {
    test('start活动，重复start保留累计，未开始不计字', () {
      show('不应计入');
      expect(controller.pendingWords, 0);
      expect(controller.isActive, isFalse);
      startSession();
      show('第一页正文');
      expect(controller.isActive, isTrue);
      startSession();
      show('第二页正文', offset: 5);
      expect(controller.pendingWords, 10);
    });

    test('同页、回看及重排只计未覆盖正文范围，不同章独立', () {
      startSession();
      show('甲乙丙丁', offset: 10);
      show('甲乙丙丁', offset: 10);
      show('丙丁戊己', offset: 12);
      show('甲乙', offset: 10);
      expect(controller.pendingWords, 6);
      show('甲乙丙丁', chapter: 1, offset: 10);
      expect(controller.pendingWords, 10);
    });

    test('合并相邻与间隔范围不漏重叠区，UTF16代理对不改变原字集', () {
      startSession();
      show('甲乙', offset: 0);
      show('戊己', offset: 4);
      show('甲乙丙丁戊己', offset: 0);
      show('𠀀庚辛', offset: 6);
      show('庚辛', offset: 8);
      expect(controller.pendingWords, 8);
    });

    test('save不足1秒保留缓冲，end仍提交短时首屏', () async {
      startSession();
      show('首屏正文');
      now = 350;
      await controller.save();
      expect(controller.pendingWords, 4);
      await ReadingSessionDao(db).ensureReady();
      expect((await _sumStats(db))['rows'], 0);
      await controller.end();
      expect(controller.isActive, isFalse);
      expect(await _sumStats(db), {'rows': 1, 'durationMs': 350, 'words': 4});
    });

    test('零时长首屏可落字，重复end和结束后文本不重复', () async {
      startSession();
      show('首屏');
      await controller.end();
      show('退出后');
      await controller.end();
      await controller.save();
      expect(await _sumStats(db), {'rows': 1, 'durationMs': 0, 'words': 2});
    });

    test('成功后仅扣已提交增量，同页驻留写时长而字数为零', () async {
      startSession();
      show('第一段正文');
      now = 1100;
      await controller.save();
      expect(controller.pendingWords, 0);
      show('第一段正文');
      now = 2600;
      await controller.save();
      final rows = await db
          .customSelect(
            'SELECT duration_ms, words_read FROM reading_sessions ORDER BY id',
          )
          .get();
      expect(rows, hasLength(2));
      expect(rows[0].read<int>('duration_ms'), 1100);
      expect(rows[0].read<int>('words_read'), 5);
      expect(rows[1].read<int>('duration_ms'), 1500);
      expect(rows[1].read<int>('words_read'), 0);
    });

    test('前台→后台长驻→恢复仅累计有效驻留', () async {
      startSession();
      show('可见');
      now = 100;
      controller.setActivity(foreground: false, ttsPlaying: false);
      now = 50100;
      show('后台不可见新页', offset: 2);
      controller.setActivity(foreground: true, ttsPlaying: false);
      now = 51600;
      await controller.end();
      expect(await _sumStats(db), {'rows': 1, 'durationMs': 1600, 'words': 2});
    });

    test('后台活跃TTS计时计字，暂停后停计，前台同页继续', () async {
      startSession();
      now = 200;
      controller.setActivity(foreground: false, ttsPlaying: true);
      show('朗读正文');
      now = 2200;
      controller.setActivity(foreground: false, ttsPlaying: false);
      now = 12200;
      controller.setActivity(foreground: true, ttsPlaying: false);
      show('朗读正文');
      now = 12500;
      await controller.end();
      expect(await _sumStats(db), {'rows': 1, 'durationMs': 2500, 'words': 4});
    });

    test('后台打开时先暂停，显示后才开始有效计时', () async {
      controller.setActivity(foreground: false, ttsPlaying: false);
      startSession();
      show('尚不可见');
      now = 5000;
      controller.setActivity(foreground: true, ttsPlaying: false);
      show('首屏');
      now = 6100;
      await controller.end();
      expect(await _sumStats(db), {'rows': 1, 'durationMs': 1100, 'words': 2});
    });

    test('在途写入保留缓冲，重复save与end新尾段均精确提交', () async {
      startSession();
      show('首屏');
      gate.armed = true;
      now = 1200;
      final first = controller.save();
      await gate.reached.future;
      expect(controller.pendingWords, 2);
      await controller.save();
      show('新页正文', offset: 2);
      now = 2400;
      final second = controller.save();
      now = 2700;
      final ending = controller.end();
      var flushed = false;
      final flush = ReadingSessionDao.waitForPendingWrites(
        db,
      ).then((_) => flushed = true);
      await Future<void>.delayed(Duration.zero);
      expect(flushed, isFalse);
      expect(controller.pendingWords, 6);
      gate.release.complete();
      await Future.wait([first, second, ending, flush]);
      expect(controller.pendingWords, 0);
      expect(await _sumStats(db), {'rows': 3, 'durationMs': 2700, 'words': 6});
    });

    test('真实SQLite拒写保留时字，解除故障重试且已读范围不丢', () async {
      startSession();
      await ReadingSessionDao(db).ensureReady();
      await db.customStatement('''
        CREATE TRIGGER reject_statistics BEFORE INSERT ON reading_sessions
        BEGIN SELECT RAISE(ABORT, 'injected statistics failure'); END
      ''');
      show('保留正文');
      now = 1500;
      await controller.save();
      await expectLater(
        ReadingSessionDao.waitForPendingWrites(db),
        throwsA(anything),
      );
      expect(controller.pendingWords, 4);
      expect((await _sumStats(db))['rows'], 0);
      show('保留正文');
      show('新正文', offset: 4);
      await db.customStatement('DROP TRIGGER reject_statistics');
      now = 2000;
      await controller.save();
      expect(controller.pendingWords, 0);
      expect(await _sumStats(db), {'rows': 1, 'durationMs': 2000, 'words': 7});
    });

    test('退出失败有界重试，DAO flush等待重试完成', () async {
      startSession();
      show('退出正文');
      gate.armed = true;
      gate.failures = 1;
      now = 700;
      final ending = controller.end();
      await gate.reached.future;
      final flush = ReadingSessionDao.waitForPendingWrites(db);
      gate.release.complete();
      await Future.wait([ending, flush]);
      expect(controller.pendingWords, 0);
      expect(await _sumStats(db), {'rows': 1, 'durationMs': 700, 'words': 4});
    });

    test('退出前两段连续失败各自精确重试，不遗留后失败段', () async {
      startSession();
      show('首屏');
      gate.armed = true;
      gate.failures = 2;
      now = 1200;
      final first = controller.save();
      await gate.reached.future;
      show('新页正文', offset: 2);
      now = 2400;
      final second = controller.save();
      now = 2700;
      final ending = controller.end();
      gate.release.complete();
      await ending;
      expect(controller.pendingWords, 0);
      expect(await _sumStats(db), {'rows': 3, 'durationMs': 2700, 'words': 6});
      final rows = await db
          .customSelect(
            'SELECT duration_ms, words_read FROM reading_sessions ORDER BY id',
          )
          .get();
      expect(
        rows
            .map(
              (row) =>
                  (row.read<int>('duration_ms'), row.read<int>('words_read')),
            )
            .toList(),
        [(300, 0), (1200, 2), (1200, 4)],
      );
      await Future.wait([first, second]);
      await ReadingSessionDao.waitForPendingWrites(db);
    });

    test('退出没有新尾段仍等待已有在途及其失败重试', () async {
      startSession();
      show('首屏');
      gate.armed = true;
      gate.failures = 1;
      now = 1200;
      final saving = controller.save();
      await gate.reached.future;
      var ended = false;
      final ending = controller.end().then((_) => ended = true);
      await Future<void>.delayed(Duration.zero);
      expect(ended, isFalse);
      expect(controller.pendingWords, 2);
      gate.release.complete();
      await ending;
      expect(controller.pendingWords, 0);
      expect(await _sumStats(db), {'rows': 1, 'durationMs': 1200, 'words': 2});
      await saving;
      await ReadingSessionDao.waitForPendingWrites(db);
    });

    test('旧会话在途时重开新书，旧回调不扣新会话缓冲', () async {
      startSession();
      show('旧书');
      gate.armed = true;
      now = 600;
      final oldEnd = controller.end();
      await gate.reached.future;
      startSession(bookUrl: 'book-2');
      show('新书首屏');
      gate.release.complete();
      await oldEnd;
      expect(controller.isActive, isTrue);
      expect(controller.pendingWords, 4);
      now = 1700;
      await controller.end();
      final rows = await db
          .customSelect(
            'SELECT book_url, book_name, duration_ms, words_read FROM reading_sessions ORDER BY id',
          )
          .get();
      expect(rows, hasLength(2));
      expect(rows[0].read<String>('book_url'), 'book-1');
      expect(rows[0].read<int>('duration_ms'), 600);
      expect(rows[0].read<int>('words_read'), 2);
      expect(rows[1].read<String>('book_url'), 'book-2');
      expect(rows[1].read<String>('book_name'), '测试书');
      expect(rows[1].read<int>('duration_ms'), 1100);
      expect(rows[1].read<int>('words_read'), 4);
    });
  });

  group('countChineseChars保持原字集', () {
    test('汉字、CJK标点、全角字符计入，拉丁/半角/空白跳过', () {
      expect(ReadingSessionController.countChineseChars('汉字'), 2);
      expect(ReadingSessionController.countChineseChars('汉字。'), 3);
      expect(ReadingSessionController.countChineseChars('abc 123'), 0);
      expect(ReadingSessionController.countChineseChars('汉 abc 字'), 2);
      expect(ReadingSessionController.countChineseChars(''), 0);
      expect(ReadingSessionController.countChineseChars('   \n  '), 0);
      expect(ReadingSessionController.countChineseChars('㐀'), 1);
      expect(ReadingSessionController.countChineseChars('𠀀'), 0);
      expect(ReadingSessionController.countChineseChars('　Ａ，'), 3);
    });
  });
}

Future<Map<String, int>> _sumStats(AppDatabase db) async {
  final rows = await db
      .customSelect(
        'SELECT COUNT(*) AS n, COALESCE(SUM(duration_ms),0) AS d, '
        'COALESCE(SUM(words_read),0) AS w FROM reading_sessions WHERE is_visible = 1',
      )
      .get();
  return {
    'rows': rows.first.read<int>('n'),
    'durationMs': rows.first.read<int>('d'),
    'words': rows.first.read<int>('w'),
  };
}
