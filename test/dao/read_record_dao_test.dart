@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/read_record_dao.dart';

void main() {
  late AppDatabase db;
  late ReadRecordDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = ReadRecordDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('ReadRecordDao', () {
    test('insertReadRecord and getReadRecordByBookUrl', () async {
      await dao.insertReadRecord(ReadRecordsCompanion.insert(
        bookUrl: 'https://source.com/book1',
        readChapter: const Value(5),
        readPage: const Value(100),
      ));

      final result = await dao.getReadRecordByBookUrl('https://source.com/book1');
      expect(result, isNotNull);
      expect(result!.readChapter, 5);
      expect(result.readPage, 100);
    });

    test('getAllReadRecords returns all records', () async {
      await dao.insertReadRecord(ReadRecordsCompanion.insert(
        bookUrl: 'https://a.com/book1',
      ));
      await dao.insertReadRecord(ReadRecordsCompanion.insert(
        bookUrl: 'https://b.com/book1',
      ));

      final records = await dao.getAllReadRecords();
      expect(records.length, 2);
    });

    test('deleteReadRecord removes record by bookUrl', () async {
      await dao.insertReadRecord(ReadRecordsCompanion.insert(
        bookUrl: 'https://a.com/book1',
      ));
      await dao.insertReadRecord(ReadRecordsCompanion.insert(
        bookUrl: 'https://b.com/book1',
      ));

      await dao.deleteReadRecord('https://a.com/book1');

      final remaining = await dao.getAllReadRecords();
      expect(remaining.length, 1);
      expect(remaining.first.bookUrl, 'https://b.com/book1');
    });

    test('updateReadProgress creates new record if not exists', () async {
      await dao.updateReadProgress('https://source.com/book1', 10, 200);

      final result = await dao.getReadRecordByBookUrl('https://source.com/book1');
      expect(result, isNotNull);
      expect(result!.readChapter, 10);
      expect(result.readPage, 200);
      expect(result.readTime, greaterThan(0));
    });

    test('updateReadProgress updates existing record', () async {
      await dao.insertReadRecord(ReadRecordsCompanion.insert(
        bookUrl: 'https://source.com/book1',
        readChapter: const Value(5),
        readPage: const Value(100),
      ));

      await dao.updateReadProgress('https://source.com/book1', 10, 200);

      final result = await dao.getReadRecordByBookUrl('https://source.com/book1');
      expect(result!.readChapter, 10);
      expect(result.readPage, 200);
    });

    test('getReadRecordsCount returns correct count', () async {
      expect(await dao.getReadRecordsCount(), 0);

      await dao.insertReadRecord(ReadRecordsCompanion.insert(
        bookUrl: 'https://a.com/book1',
      ));
      expect(await dao.getReadRecordsCount(), 1);

      await dao.insertReadRecord(ReadRecordsCompanion.insert(
        bookUrl: 'https://b.com/book1',
      ));
      expect(await dao.getReadRecordsCount(), 2);
    });

    test('deleteAllReadRecords removes everything', () async {
      await dao.insertReadRecord(ReadRecordsCompanion.insert(
        bookUrl: 'https://a.com/book1',
      ));
      await dao.insertReadRecord(ReadRecordsCompanion.insert(
        bookUrl: 'https://b.com/book1',
      ));

      await dao.deleteAllReadRecords();

      expect(await dao.getReadRecordsCount(), 0);
    });
  });
}
