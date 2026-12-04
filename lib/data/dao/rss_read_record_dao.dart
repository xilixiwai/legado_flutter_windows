import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/rss_read_records_table.dart';

part 'rss_read_record_dao.g.dart';

@DriftAccessor(tables: [RssReadRecords])
class RssReadRecordDao extends DatabaseAccessor<AppDatabase> with _$RssReadRecordDaoMixin {
  RssReadRecordDao(super.db);

  Future<List<RssReadRecord>> getAllRssReadRecords() => select(rssReadRecords).get();

  Stream<List<RssReadRecord>> watchAllRssReadRecords() => select(rssReadRecords).watch();

  Stream<Set<String>> watchReadLinks(String origin) {
    final query = selectOnly(rssReadRecords)
      ..addColumns([rssReadRecords.link])
      ..where(rssReadRecords.origin.equals(origin));
    return query.watch().map(
      (rows) => rows.map((row) => row.read(rssReadRecords.link)!).toSet(),
    );
  }

  Future<RssReadRecord?> getRssReadRecordByUrl(String origin, String link) =>
      (select(rssReadRecords)..where((t) => t.origin.equals(origin) & t.link.equals(link)))
          .getSingleOrNull();

  Future<int> insertRssReadRecord(RssReadRecordsCompanion record) => into(rssReadRecords).insert(record);

  Future<bool> updateRssReadRecord(RssReadRecordsCompanion record) => update(rssReadRecords).replace(record);

  Future<int> deleteRssReadRecord(String origin, String link) =>
      (delete(rssReadRecords)..where((t) => t.origin.equals(origin) & t.link.equals(link))).go();

  Future<bool> isRssArticleRead(String origin, String link) async {
    final record = await getRssReadRecordByUrl(origin, link);
    return record != null;
  }

  Future<void> markRssArticleAsRead(String origin, String link) async {
    await into(rssReadRecords).insert(
      RssReadRecordsCompanion.insert(origin: origin, link: link),
      mode: InsertMode.insertOrIgnore,
    );
  }

  Future<void> deleteRssReadRecordsByOrigin(String origin) =>
      (delete(rssReadRecords)..where((t) => t.origin.equals(origin))).go();

  Future<void> deleteAllRssReadRecords() => delete(rssReadRecords).go();

  Future<int> getRssReadRecordsCountByOrigin(String origin) async {
    final count = rssReadRecords.origin.count();
    final query = selectOnly(rssReadRecords)
      ..addColumns([count])
      ..where(rssReadRecords.origin.equals(origin));
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }
}
