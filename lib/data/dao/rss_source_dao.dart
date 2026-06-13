import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/rss_sources_table.dart';

part 'rss_source_dao.g.dart';

@DriftAccessor(tables: [RssSources])
class RssSourceDao extends DatabaseAccessor<AppDatabase> with _$RssSourceDaoMixin {
  RssSourceDao(AppDatabase db) : super(db);

  Future<List<RssSource>> getAllRssSources() =>
      (select(rssSources)..orderBy([(t) => OrderingTerm.asc(t.customOrder)])).get();

  Stream<List<RssSource>> watchAllRssSources() =>
      (select(rssSources)..orderBy([(t) => OrderingTerm.asc(t.customOrder)])).watch();

  Future<RssSource?> getRssSourceByUrl(String sourceUrl) =>
      (select(rssSources)..where((t) => t.sourceUrl.equals(sourceUrl))).getSingleOrNull();

  Future<int> insertRssSource(RssSourcesCompanion rssSource) => into(rssSources).insert(rssSource);

  Future<bool> updateRssSource(RssSourcesCompanion rssSource) => update(rssSources).replace(rssSource);

  Future<int> deleteRssSource(String sourceUrl) =>
      (delete(rssSources)..where((t) => t.sourceUrl.equals(sourceUrl))).go();

  Future<List<RssSource>> getEnabledRssSources() =>
      (select(rssSources)..where((t) => t.enabled.equals(true))).get();

  Stream<List<RssSource>> watchEnabledRssSources() =>
      (select(rssSources)..where((t) => t.enabled.equals(true))).watch();

  Future<void> enableRssSource(String sourceUrl, bool enabled) async {
    await (update(rssSources)..where((t) => t.sourceUrl.equals(sourceUrl)))
        .write(RssSourcesCompanion(enabled: Value(enabled)));
  }

  Future<List<RssSource>> getRssSourcesByGroup(String group) =>
      (select(rssSources)..where((t) => t.sourceGroup.equals(group))).get();

  Future<void> importRssSources(List<RssSourcesCompanion> sources) async {
    await batch((batch) {
      batch.insertAll(rssSources, sources, mode: InsertMode.insertOrReplace);
    });
  }

  Future<void> deleteAllRssSources() => delete(rssSources).go();

  Future<void> updateLastUpdateTime(String sourceUrl) async {
    await (update(rssSources)..where((t) => t.sourceUrl.equals(sourceUrl)))
        .write(RssSourcesCompanion(
      lastUpdateTime: Value(DateTime.now().millisecondsSinceEpoch),
    ));
  }
}
