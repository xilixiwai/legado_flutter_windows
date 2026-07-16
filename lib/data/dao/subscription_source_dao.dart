import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/subscription_sources_table.dart';

part 'subscription_source_dao.g.dart';

@DriftAccessor(tables: [SubscriptionSources])
class SubscriptionSourceDao extends DatabaseAccessor<AppDatabase>
    with _$SubscriptionSourceDaoMixin {
  SubscriptionSourceDao(super.db);

  Future<List<SubscriptionSource>> getAllSources() => (select(
    subscriptionSources,
  )..orderBy([(t) => OrderingTerm.asc(t.customOrder)])).get();

  Stream<List<SubscriptionSource>> watchAllSources() => (select(
    subscriptionSources,
  )..orderBy([(t) => OrderingTerm.asc(t.customOrder)])).watch();

  Future<SubscriptionSource?> getSourceByUrl(String sourceUrl) => (select(
    subscriptionSources,
  )..where((t) => t.sourceUrl.equals(sourceUrl))).getSingleOrNull();

  Future<int> insertSource(SubscriptionSourcesCompanion source) => into(
    subscriptionSources,
  ).insert(source, mode: InsertMode.insertOrReplace);

  Future<bool> updateSource(SubscriptionSourcesCompanion source) =>
      update(subscriptionSources).replace(source);

  Future<int> deleteSource(String sourceUrl) => (delete(
    subscriptionSources,
  )..where((t) => t.sourceUrl.equals(sourceUrl))).go();

  Future<List<SubscriptionSource>> getEnabledSources() =>
      (select(subscriptionSources)..where((t) => t.enabled.equals(true))).get();

  Future<void> enableSource(String sourceUrl, bool enabled) async {
    await (update(subscriptionSources)
          ..where((t) => t.sourceUrl.equals(sourceUrl)))
        .write(SubscriptionSourcesCompanion(enabled: Value(enabled)));
  }

  Future<void> updateLastUpdateTime(String sourceUrl) async {
    await (update(
      subscriptionSources,
    )..where((t) => t.sourceUrl.equals(sourceUrl))).write(
      SubscriptionSourcesCompanion(
        lastUpdateTime: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<void> importSources(List<SubscriptionSourcesCompanion> sources) async {
    await batch((batch) {
      batch.insertAll(
        subscriptionSources,
        sources,
        mode: InsertMode.insertOrReplace,
      );
    });
  }

  Future<void> deleteAllSources() => delete(subscriptionSources).go();
}
