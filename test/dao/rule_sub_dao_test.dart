@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/rule_sub_dao.dart';

void main() {
  late AppDatabase db;
  late RuleSubDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = RuleSubDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  RuleSubsCompanion createRuleSub({
    String url = 'https://sub.example.com',
    String name = '测试订阅',
    bool enabled = true,
  }) {
    return RuleSubsCompanion.insert(
      sourceUrl: url,
      sourceName: Value(name),
      enabled: Value(enabled),
    );
  }

  group('RuleSubDao', () {
    test('insertRuleSub and getRuleSubByUrl', () async {
      await dao.insertRuleSub(createRuleSub());

      final result = await dao.getRuleSubByUrl('https://sub.example.com');
      expect(result, isNotNull);
      expect(result!.sourceName, '测试订阅');
    });

    test('getAllRuleSubs returns subs ordered by customOrder', () async {
      await dao.insertRuleSub(RuleSubsCompanion.insert(
        sourceUrl: 'https://b.com',
        sourceName: const Value('订阅B'),
        customOrder: const Value(2),
      ));
      await dao.insertRuleSub(RuleSubsCompanion.insert(
        sourceUrl: 'https://a.com',
        sourceName: const Value('订阅A'),
        customOrder: const Value(1),
      ));

      final subs = await dao.getAllRuleSubs();
      expect(subs.length, 2);
      expect(subs[0].sourceName, '订阅A');
    });

    test('deleteRuleSub removes sub by url', () async {
      await dao.insertRuleSub(createRuleSub(url: 'https://a.com'));
      await dao.insertRuleSub(createRuleSub(url: 'https://b.com'));

      await dao.deleteRuleSub('https://a.com');

      final remaining = await dao.getAllRuleSubs();
      expect(remaining.length, 1);
      expect(remaining.first.sourceUrl, 'https://b.com');
    });

    test('getEnabledRuleSubs returns only enabled subs', () async {
      await dao.insertRuleSub(createRuleSub(url: 'https://a.com', enabled: true));
      await dao.insertRuleSub(createRuleSub(url: 'https://b.com', enabled: false));
      await dao.insertRuleSub(createRuleSub(url: 'https://c.com', enabled: true));

      final enabled = await dao.getEnabledRuleSubs();
      expect(enabled.length, 2);
    });

    test('enableRuleSub toggles enabled state', () async {
      await dao.insertRuleSub(createRuleSub(enabled: true));

      await dao.enableRuleSub('https://sub.example.com', false);

      final result = await dao.getRuleSubByUrl('https://sub.example.com');
      expect(result!.enabled, false);
    });

    test('importRuleSubs batch inserts with replace', () async {
      await dao.insertRuleSub(createRuleSub(name: '原始'));

      await dao.importRuleSubs([
        createRuleSub(name: '替换后'),
      ]);

      final all = await dao.getAllRuleSubs();
      expect(all.length, 1);
      expect(all.first.sourceName, '替换后');
    });

    test('deleteAllRuleSubs removes everything', () async {
      await dao.insertRuleSub(createRuleSub(url: 'https://a.com'));
      await dao.insertRuleSub(createRuleSub(url: 'https://b.com'));

      await dao.deleteAllRuleSubs();

      final all = await dao.getAllRuleSubs();
      expect(all.isEmpty, true);
    });
  });
}
