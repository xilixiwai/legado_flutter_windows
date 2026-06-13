import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/rss_stars_table.dart';

part 'rss_star_dao.g.dart';

@DriftAccessor(tables: [RssStars])
class RssStarDao extends DatabaseAccessor<AppDatabase> with _$RssStarDaoMixin {
  RssStarDao(AppDatabase db) : super(db);

  Future<List<RssStar>> getAllRssStars() =>
      (select(rssStars)..orderBy([(t) => OrderingTerm.desc(t.starDate)])).get();

  Stream<List<RssStar>> watchAllRssStars() =>
      (select(rssStars)..orderBy([(t) => OrderingTerm.desc(t.starDate)])).watch();

  Future<RssStar?> getRssStarById(int id) =>
      (select(rssStars)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<int> insertRssStar(RssStarsCompanion rssStar) => into(rssStars).insert(rssStar);

  Future<bool> updateRssStar(RssStarsCompanion rssStar) => update(rssStars).replace(rssStar);

  Future<int> deleteRssStar(int id) =>
      (delete(rssStars)..where((t) => t.id.equals(id))).go();

  Future<List<RssStar>> getRssStarsByOrigin(String origin) =>
      (select(rssStars)
            ..where((t) => t.origin.equals(origin))
            ..orderBy([(t) => OrderingTerm.desc(t.starDate)]))
          .get();

  Future<int> getRssStarsCount() async {
    final count = rssStars.id.count();
    final query = selectOnly(rssStars)..addColumns([count]);
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  Future<void> deleteAllRssStars() => delete(rssStars).go();

  Future<List<RssStar>> searchRssStars(String keyword) =>
      (select(rssStars)
            ..where((t) =>
                t.title.like('%$keyword%') |
                t.description.like('%$keyword%') |
                t.content.like('%$keyword%')))
          .get();

  Future<RssStar?> getRssStarByOriginAndLink(String origin, String link) =>
      (select(rssStars)..where((t) => t.origin.equals(origin) & t.link.equals(link)))
          .getSingleOrNull();
}