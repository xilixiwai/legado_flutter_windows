@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/search_keyword_dao.dart';

void main() {
  late AppDatabase db;
  late SearchKeywordDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = SearchKeywordDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('SearchKeywordDao', () {
    test('insertSearchKeyword and getSearchKeywordById', () async {
      final id = await dao.insertSearchKeyword(SearchKeywordsCompanion.insert(
        word: const Value('斗破苍穹'),
      ));

      final result = await dao.getSearchKeywordById(id);
      expect(result, isNotNull);
      expect(result!.word, '斗破苍穹');
    });

    test('getAllSearchKeywords returns keywords ordered by lastUseTime desc', () async {
      await dao.insertSearchKeyword(SearchKeywordsCompanion.insert(
        word: const Value('关键词1'),
        lastUseTime: const Value(1000),
      ));
      await dao.insertSearchKeyword(SearchKeywordsCompanion.insert(
        word: const Value('关键词2'),
        lastUseTime: const Value(2000),
      ));

      final keywords = await dao.getAllSearchKeywords();
      expect(keywords.length, 2);
      expect(keywords[0].word, '关键词2');
      expect(keywords[1].word, '关键词1');
    });

    test('deleteSearchKeyword removes keyword by id', () async {
      final id1 = await dao.insertSearchKeyword(SearchKeywordsCompanion.insert(
        word: const Value('关键词1'),
      ));
      await dao.insertSearchKeyword(SearchKeywordsCompanion.insert(
        word: const Value('关键词2'),
      ));

      await dao.deleteSearchKeyword(id1);

      final remaining = await dao.getAllSearchKeywords();
      expect(remaining.length, 1);
      expect(remaining.first.word, '关键词2');
    });

    test('getRecentSearchKeywords returns limited results', () async {
      for (var i = 0; i < 10; i++) {
        await dao.insertSearchKeyword(SearchKeywordsCompanion.insert(
          word: Value('关键词$i'),
          lastUseTime: Value(i * 1000),
        ));
      }

      final recent = await dao.getRecentSearchKeywords(5);
      expect(recent.length, 5);
    });

    test('updateSearchKeywordUsage creates new keyword if not exists', () async {
      await dao.updateSearchKeywordUsage('新关键词');

      final keywords = await dao.getAllSearchKeywords();
      expect(keywords.length, 1);
      expect(keywords.first.word, '新关键词');
      expect(keywords.first.usage, 1);
    });

    test('updateSearchKeywordUsage increments usage for existing keyword', () async {
      await dao.updateSearchKeywordUsage('关键词');
      await dao.updateSearchKeywordUsage('关键词');
      await dao.updateSearchKeywordUsage('关键词');

      final keywords = await dao.getAllSearchKeywords();
      expect(keywords.length, 1);
      expect(keywords.first.usage, 3);
    });

    test('searchKeywordsByWord finds by partial match', () async {
      await dao.insertSearchKeyword(SearchKeywordsCompanion.insert(
        word: const Value('斗破苍穹'),
      ));
      await dao.insertSearchKeyword(SearchKeywordsCompanion.insert(
        word: const Value('武动乾坤'),
      ));
      await dao.insertSearchKeyword(SearchKeywordsCompanion.insert(
        word: const Value('斗罗大陆'),
      ));

      final results = await dao.searchKeywordsByWord('斗');
      expect(results.length, 2);
    });

    test('deleteAllSearchKeywords removes everything', () async {
      await dao.insertSearchKeyword(SearchKeywordsCompanion.insert(
        word: const Value('关键词1'),
      ));
      await dao.insertSearchKeyword(SearchKeywordsCompanion.insert(
        word: const Value('关键词2'),
      ));

      await dao.deleteAllSearchKeywords();

      final all = await dao.getAllSearchKeywords();
      expect(all.isEmpty, true);
    });
  });
}
