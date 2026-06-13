import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/rss_articles_table.dart';

part 'rss_article_dao.g.dart';

@DriftAccessor(tables: [RssArticles])
class RssArticleDao extends DatabaseAccessor<AppDatabase> with _$RssArticleDaoMixin {
  RssArticleDao(AppDatabase db) : super(db);

  Future<List<RssArticle>> getAllRssArticles() =>
      (select(rssArticles)..orderBy([(t) => OrderingTerm.desc(t.pubDate)])).get();

  Stream<List<RssArticle>> watchAllRssArticles() =>
      (select(rssArticles)..orderBy([(t) => OrderingTerm.desc(t.pubDate)])).watch();

  Future<RssArticle?> getRssArticleByUrl(String origin, String link) =>
      (select(rssArticles)..where((t) => t.origin.equals(origin) & t.link.equals(link)))
          .getSingleOrNull();

  Future<int> insertRssArticle(RssArticlesCompanion rssArticle) => into(rssArticles).insert(rssArticle);

  Future<bool> updateRssArticle(RssArticlesCompanion rssArticle) => update(rssArticles).replace(rssArticle);

  Future<int> deleteRssArticle(String origin, String link) =>
      (delete(rssArticles)..where((t) => t.origin.equals(origin) & t.link.equals(link))).go();

  Future<List<RssArticle>> getRssArticlesByOrigin(String origin) =>
      (select(rssArticles)
            ..where((t) => t.origin.equals(origin))
            ..orderBy([(t) => OrderingTerm.desc(t.pubDate)]))
          .get();

  Stream<List<RssArticle>> watchRssArticlesByOrigin(String origin) =>
      (select(rssArticles)
            ..where((t) => t.origin.equals(origin))
            ..orderBy([(t) => OrderingTerm.desc(t.pubDate)]))
          .watch();

  Future<int> getRssArticlesCount() async {
    final count = rssArticles.origin.count();
    final query = selectOnly(rssArticles)..addColumns([count]);
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  Future<int> getRssArticlesCountByOrigin(String origin) async {
    final count = rssArticles.origin.count();
    final query = selectOnly(rssArticles)
      ..addColumns([count])
      ..where(rssArticles.origin.equals(origin));
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  Future<void> importRssArticles(List<RssArticlesCompanion> articles) async {
    await batch((batch) {
      batch.insertAll(rssArticles, articles, mode: InsertMode.insertOrReplace);
    });
  }

  Future<void> deleteRssArticlesByOrigin(String origin) =>
      (delete(rssArticles)..where((t) => t.origin.equals(origin))).go();

  Future<void> deleteAllRssArticles() => delete(rssArticles).go();

  Future<List<RssArticle>> searchRssArticles(String keyword) =>
      (select(rssArticles)
            ..where((t) =>
                t.title.like('%$keyword%') |
                t.description.like('%$keyword%') |
                t.content.like('%$keyword%')))
          .get();
}
