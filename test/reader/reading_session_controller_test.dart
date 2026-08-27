import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/reading_session_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/ui/reader/reading_session_controller.dart';

/// 覆盖 docs/READ_PAGE_STATE_MAP.md 第八节钉的会话簇行为。
/// 这些是「现状」测试：锁住抽 Controller 之前 read_page.dart 里的行为，
/// 不是在主张这些行为都是对的。
void main() {
  late AppDatabase db;
  late ReadingSessionController controller;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    controller = ReadingSessionController();
  });

  tearDown(() async {
    controller.end();
    await ReadingSessionDao.waitForPendingWrites(db);
    await db.close();
  });

  void startSession() {
    controller.start(db: db, bookUrl: 'book-1', bookName: '测试书');
  }

  group('ReadingSessionController', () {
    test('行为1：start 之后会话处于活动状态', () {
      expect(controller.isActive, isFalse);
      startSession();
      expect(controller.isActive, isTrue);
    });

    test('行为2：重复 start 不清零已累计的字数', () {
      startSession();
      controller.addPageText('第一页正文');
      final afterFirst = controller.pendingWords;
      expect(afterFirst, greaterThan(0));

      // 每次加载章节都会调 start，重入若不被拦住就会把这段累计抹掉。
      startSession();
      controller.addPageText('第二页正文');

      expect(controller.pendingWords, greaterThan(afterFirst));
    });

    test('行为3：未 start 时推文本不计数', () {
      controller.addPageText('这些字不该被计入');
      expect(controller.pendingWords, 0);
    });

    test('行为4：不足 1 秒的片段不落库', () async {
      startSession();
      controller.addPageText('正文');
      controller.save();

      await ReadingSessionDao.waitForPendingWrites(db);
      expect(await _rowCount(db), 0);
      // 字数留在缓冲里，等够时长再一起写。
      expect(controller.pendingWords, greaterThan(0));
    });

    test('行为5：落库写的是增量，写完缓冲归零', () async {
      startSession();
      controller.addPageText('第一段正文');
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      controller.save();
      await ReadingSessionDao.waitForPendingWrites(db);

      expect(controller.pendingWords, 0);
      final first = await _sumStats(db);
      expect(first['rows'], 1);
      expect(first['words'], ReadingSessionController.countChineseChars('第一段正文'));
      expect(first['durationMs'], greaterThanOrEqualTo(1000));

      controller.addPageText('第二段正文');
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      controller.save();
      await ReadingSessionDao.waitForPendingWrites(db);

      // 第二行只带第二段的字数，不重复累计第一段。
      final second = await _sumStats(db);
      expect(second['rows'], 2);
      expect(
        second['words'],
        ReadingSessionController.countChineseChars('第一段正文') +
            ReadingSessionController.countChineseChars('第二段正文'),
      );
    });

    test('行为6：end 补最后一段并停止追踪', () async {
      startSession();
      controller.addPageText('收尾的一段正文');
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      controller.end();
      await ReadingSessionDao.waitForPendingWrites(db);

      expect(controller.isActive, isFalse);
      final stats = await _sumStats(db);
      expect(stats['rows'], 1);
      expect(stats['words'], ReadingSessionController.countChineseChars('收尾的一段正文'));
    });

    test('行为7：end 之后 save 和 addPageText 都是空操作', () async {
      startSession();
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      controller.end();
      await ReadingSessionDao.waitForPendingWrites(db);
      final rowsAfterEnd = await _rowCount(db);

      controller.addPageText('已经结束了');
      controller.save();
      await ReadingSessionDao.waitForPendingWrites(db);

      expect(controller.pendingWords, 0);
      expect(await _rowCount(db), rowsAfterEnd);
    });

    test('行为8：end 后可以重新 start，用的是新的时间基准', () async {
      startSession();
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      controller.end();
      await ReadingSessionDao.waitForPendingWrites(db);

      startSession();
      expect(controller.isActive, isTrue);
      expect(controller.pendingWords, 0);
      // 刚重开，不足 1 秒，不该再落库。
      final rowsBefore = await _rowCount(db);
      controller.save();
      await ReadingSessionDao.waitForPendingWrites(db);
      expect(await _rowCount(db), rowsBefore);
    });

    test('会话记录带上书名，统计页才能显示书名', () async {
      startSession();
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      controller.end();
      await ReadingSessionDao.waitForPendingWrites(db);

      final rows = await db
          .customSelect('SELECT book_url, book_name FROM reading_sessions')
          .get();
      expect(rows, hasLength(1));
      expect(rows.first.read<String>('book_url'), 'book-1');
      expect(rows.first.read<String?>('book_name'), '测试书');
    });
  });

  group('countChineseChars', () {
    test('统计汉字与全角标点，跳过拉丁字母和空白', () {
      expect(ReadingSessionController.countChineseChars('汉字'), 2);
      expect(ReadingSessionController.countChineseChars('汉字。'), 3);
      expect(ReadingSessionController.countChineseChars('abc 123'), 0);
      expect(ReadingSessionController.countChineseChars('汉 abc 字'), 2);
      expect(ReadingSessionController.countChineseChars(''), 0);
      expect(ReadingSessionController.countChineseChars('   \n  '), 0);
    });

    test('扩展区汉字也计入', () {
      // U+3400 扩展 A 区起点，落在统计范围内。
      expect(ReadingSessionController.countChineseChars('㐀'), 1);
    });
  });
}

Future<int> _rowCount(AppDatabase db) async {
  final rows = await db
      .customSelect('SELECT COUNT(*) AS c FROM reading_sessions')
      .get();
  return rows.first.read<int>('c');
}

Future<Map<String, int>> _sumStats(AppDatabase db) async {
  final rows = await db
      .customSelect(
        'SELECT COUNT(*) AS rows_count, '
        'COALESCE(SUM(duration_ms), 0) AS d, '
        'COALESCE(SUM(words_read), 0) AS w '
        'FROM reading_sessions WHERE is_visible = 1',
      )
      .get();
  final row = rows.first;
  return {
    'rows': row.read<int>('rows_count'),
    'durationMs': row.read<int>('d'),
    'words': row.read<int>('w'),
  };
}
