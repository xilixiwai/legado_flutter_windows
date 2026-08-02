import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/reading_session_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';

void main() {
  group('ReadingSessionDao', () {
    test('public and private databases keep reading stats isolated', () async {
      final publicDatabase = AppDatabase.forTesting(NativeDatabase.memory());
      final publicDao = ReadingSessionDao(publicDatabase);
      await publicDao.insertSession(
        bookUrl: 'public-book',
        bookName: '公共书籍',
        durationMs: 1000,
        wordsRead: 100,
      );
      final publicStats = await publicDao.getTotalStats();
      await publicDatabase.close();

      final privateDatabase = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(privateDatabase.close);
      final privateDao = ReadingSessionDao(privateDatabase);
      await privateDao.insertSession(
        bookUrl: 'private-book',
        bookName: '隐私书籍',
        durationMs: 2000,
        wordsRead: 200,
      );
      final privateStats = await privateDao.getTotalStats();

      expect(publicStats, {'durationMs': 1000, 'wordsRead': 100});
      expect(privateStats, {'durationMs': 2000, 'wordsRead': 200});
    });
    test('waits for pending session writes before a database closes', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final dao = ReadingSessionDao(database);

      final pendingWrite = dao.insertSession(
        bookUrl: 'pending-book',
        bookName: '待写入书籍',
        durationMs: 1500,
        wordsRead: 50,
      );
      await ReadingSessionDao.waitForPendingWrites(database);
      await pendingWrite;

      expect(await dao.getTotalStats(), {'durationMs': 1500, 'wordsRead': 50});
    });
    test('per-book stats prefer latest non-empty book name', () {
      final sql = ReadingSessionDao.statsPerBookSql;

      expect(sql, contains('NULLIF(TRIM(s2.book_name), \'\')'));
      expect(sql, contains('ORDER BY s2.id DESC'));
      expect(sql, contains('LIMIT 1'));
      expect(sql, isNot(contains('MAX(NULLIF(book_name')));
    });
  });
}
