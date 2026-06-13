import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/read_records_table.dart';

part 'read_record_dao.g.dart';

@DriftAccessor(tables: [ReadRecords])
class ReadRecordDao extends DatabaseAccessor<AppDatabase> with _$ReadRecordDaoMixin {
  ReadRecordDao(AppDatabase db) : super(db);

  Future<List<ReadRecord>> getAllReadRecords() => select(readRecords).get();

  Stream<List<ReadRecord>> watchAllReadRecords() => select(readRecords).watch();

  Future<ReadRecord?> getReadRecordByBookUrl(String bookUrl) =>
      (select(readRecords)..where((t) => t.bookUrl.equals(bookUrl))).getSingleOrNull();

  Future<int> insertReadRecord(ReadRecordsCompanion readRecord) => into(readRecords).insert(readRecord);

  Future<bool> updateReadRecord(ReadRecordsCompanion readRecord) => update(readRecords).replace(readRecord);

  Future<int> deleteReadRecord(String bookUrl) =>
      (delete(readRecords)..where((t) => t.bookUrl.equals(bookUrl))).go();

  Future<void> updateReadProgress(String bookUrl, int readChapter, int readPage) async {
    final existing = await getReadRecordByBookUrl(bookUrl);
    if (existing != null) {
      await (update(readRecords)..where((t) => t.bookUrl.equals(bookUrl)))
          .write(ReadRecordsCompanion(
        readChapter: Value(readChapter),
        readPage: Value(readPage),
        readTime: Value(DateTime.now().millisecondsSinceEpoch),
      ));
    } else {
      await into(readRecords).insert(ReadRecordsCompanion.insert(
        bookUrl: bookUrl,
        readChapter: Value(readChapter),
        readPage: Value(readPage),
        readTime: Value(DateTime.now().millisecondsSinceEpoch),
      ));
    }
  }

  Future<void> deleteAllReadRecords() => delete(readRecords).go();

  Future<int> getReadRecordsCount() async {
    final count = readRecords.bookUrl.count();
    final query = selectOnly(readRecords)..addColumns([count]);
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }
}
