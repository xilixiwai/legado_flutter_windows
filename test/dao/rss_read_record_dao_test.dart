@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/rss_read_record_dao.dart';

void main() {
  late AppDatabase db;
  late RssReadRecordDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = RssReadRecordDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('RssReadRecordDao', () {
    test('insertRssReadRecord and getRssReadRecordByUrl', () async {
      await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://rss.example.com',
        link: 'https://rss.example.com/article1',
      ));

      final result = await dao.getRssReadRecordByUrl(
        'https://rss.example.com',
        'https://rss.example.com/article1',
      );
      expect(result, isNotNull);
    });

    test('getAllRssReadRecords returns all records', () async {
      await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://a.com',
        link: 'https://a.com/1',
      ));
      await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://b.com',
        link: 'https://b.com/1',
      ));

      final records = await dao.getAllRssReadRecords();
      expect(records.length, 2);
    });

    test('deleteRssReadRecord removes specific record', () async {
      await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://a.com',
        link: 'https://a.com/1',
      ));
      await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://a.com',
        link: 'https://a.com/2',
      ));

      await dao.deleteRssReadRecord('https://a.com', 'https://a.com/1');

      final remaining = await dao.getAllRssReadRecords();
      expect(remaining.length, 1);
      expect(remaining.first.link, 'https://a.com/2');
    });

    test('isRssArticleRead returns true for read articles', () async {
      await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://a.com',
        link: 'https://a.com/1',
      ));

      expect(await dao.isRssArticleRead('https://a.com', 'https://a.com/1'), true);
      expect(await dao.isRssArticleRead('https://a.com', 'https://a.com/2'), false);
    });

    test('markRssArticleAsRead creates record if not exists', () async {
      await dao.markRssArticleAsRead('https://a.com', 'https://a.com/1');

      final record = await dao.getRssReadRecordByUrl('https://a.com', 'https://a.com/1');
      expect(record, isNotNull);
    });

    test('markRssArticleAsRead does not duplicate existing record', () async {
      await dao.markRssArticleAsRead('https://a.com', 'https://a.com/1');
      await dao.markRssArticleAsRead('https://a.com', 'https://a.com/1');

      final records = await dao.getAllRssReadRecords();
      expect(records.length, 1);
    });

    test('deleteRssReadRecordsByOrigin removes all records from origin', () async {
      await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://a.com',
        link: 'https://a.com/1',
      ));
      await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://a.com',
        link: 'https://a.com/2',
      ));
      await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://b.com',
        link: 'https://b.com/1',
      ));

      await dao.deleteRssReadRecordsByOrigin('https://a.com');

      final remaining = await dao.getAllRssReadRecords();
      expect(remaining.length, 1);
      expect(remaining.first.origin, 'https://b.com');
    });

    test('getRssReadRecordsCountByOrigin returns correct count', () async {
      await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://a.com',
        link: 'https://a.com/1',
      ));
      await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://a.com',
        link: 'https://a.com/2',
      ));
      await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://b.com',
        link: 'https://b.com/1',
      ));

      expect(await dao.getRssReadRecordsCountByOrigin('https://a.com'), 2);
      expect(await dao.getRssReadRecordsCountByOrigin('https://b.com'), 1);
    });

    test('deleteAllRssReadRecords removes everything', () async {
      await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://a.com',
        link: 'https://a.com/1',
      ));
      await dao.insertRssReadRecord(RssReadRecordsCompanion.insert(
        origin: 'https://b.com',
        link: 'https://b.com/1',
      ));

      await dao.deleteAllRssReadRecords();

      final all = await dao.getAllRssReadRecords();
      expect(all.isEmpty, true);
    });
  });
}
