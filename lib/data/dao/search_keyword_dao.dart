import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/search_keywords_table.dart';

part 'search_keyword_dao.g.dart';

@DriftAccessor(tables: [SearchKeywords])
class SearchKeywordDao extends DatabaseAccessor<AppDatabase> with _$SearchKeywordDaoMixin {
  SearchKeywordDao(AppDatabase db) : super(db);

  Future<List<SearchKeyword>> getAllSearchKeywords() =>
      (select(searchKeywords)..orderBy([(t) => OrderingTerm.desc(t.lastUseTime)])).get();

  Stream<List<SearchKeyword>> watchAllSearchKeywords() =>
      (select(searchKeywords)..orderBy([(t) => OrderingTerm.desc(t.lastUseTime)])).watch();

  Future<SearchKeyword?> getSearchKeywordById(int id) =>
      (select(searchKeywords)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<int> insertSearchKeyword(SearchKeywordsCompanion searchKeyword) => into(searchKeywords).insert(searchKeyword);

  Future<bool> updateSearchKeyword(SearchKeywordsCompanion searchKeyword) => update(searchKeywords).replace(searchKeyword);

  Future<int> deleteSearchKeyword(int id) =>
      (delete(searchKeywords)..where((t) => t.id.equals(id))).go();

  Future<int> deleteAllSearchKeywords() => delete(searchKeywords).go();

  Future<int> deleteSearchKeywordByWord(String word) =>
      (delete(searchKeywords)..where((t) => t.word.equals(word))).go();

  Future<List<SearchKeyword>> getRecentSearchKeywords(int limit) =>
      (select(searchKeywords)
            ..orderBy([(t) => OrderingTerm.desc(t.lastUseTime)])
            ..limit(limit))
          .get();

  Future<void> updateSearchKeywordUsage(String word) async {
    final existing = await (select(searchKeywords)..where((t) => t.word.equals(word))).getSingleOrNull();
    if (existing != null) {
      await (update(searchKeywords)..where((t) => t.id.equals(existing.id))).write(
        SearchKeywordsCompanion(
          usage: Value(existing.usage + 1),
          lastUseTime: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
    } else {
      await into(searchKeywords).insert(SearchKeywordsCompanion.insert(
        word: Value(word),
        usage: const Value(1),
        lastUseTime: Value(DateTime.now().millisecondsSinceEpoch),
      ));
    }
  }

  Future<List<SearchKeyword>> searchKeywordsByWord(String keyword) =>
      (select(searchKeywords)..where((t) => t.word.like('%$keyword%'))).get();
}