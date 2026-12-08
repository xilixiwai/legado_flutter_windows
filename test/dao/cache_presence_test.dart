import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';

import '../helpers/cache_sql_probe.dart';

void main() {
  late AppDatabase database;
  late CacheDao dao;
  late CacheSqlProbe probe;

  setUp(() async {
    probe = CacheSqlProbe();
    database = AppDatabase.forTesting(
      NativeDatabase.memory().interceptWith(probe),
    );
    dao = CacheDao(database);
    await database.customSelect('SELECT 1').get();
  });

  tearDown(() async {
    await database.close().timeout(const Duration(seconds: 5));
  });

  Future<void> insert(
    String key,
    String? value, {
    int deadline = 0,
    int? lastAccess,
  }) => dao.insertCache(
    CachesCompanion.insert(
      key: key,
      value: Value(value),
      deadline: Value(deadline),
      bookUrl: const Value('https://cache.example/unshelved'),
      kind: const Value('content'),
      lastAccessAt: Value(lastAccess),
    ),
  );

  test('empty input does no SQL or transaction work', () async {
    probe.reset();
    expect(await dao.getValidCacheMetadata([]), isEmpty);
    expect(probe.selects + probe.updates + probe.deletes, 0);
    expect(probe.transactions, 0);
  });

  test(
    'non-empty predicate matches legacy reads including whitespace and NUL',
    () async {
      final values = <String, String?>{
        'null': null,
        'empty': '',
        'body': '正文',
        'spaces': '   ',
        'ascii-whitespace': '\t\n\r ',
        'unicode-whitespace': '\u00a0\u2003\u3000',
        'nul': '\u0000',
        'leading-nul': '\u0000正文',
        'embedded-nul': '前\u0000后',
      };
      for (final entry in values.entries) {
        await insert(entry.key, entry.value);
      }
      await insert('expired', '正文', deadline: 1);
      final keys = [...values.keys, 'expired', 'missing', 'body'];
      final legacy = <String>{};
      for (final key in keys) {
        final value = await dao.getCacheValue(key);
        if (value != null && value.isNotEmpty) legacy.add(key);
      }
      // A connection barrier drains legacy unawaited touches before measuring.
      await database.customSelect('SELECT 1').get();
      probe.reset();
      final actual = await dao.getValidCacheMetadata(keys);
      expect(actual.keys.toSet(), legacy);
      expect(actual.keys, containsAll(['spaces', 'ascii-whitespace', 'nul']));
      expect(probe.selects, 1);
      expect(probe.updates, 1);
      expect(probe.returnedColumns, isNot(contains('value')));
      expect(probe.returnedColumns, isNot(contains('book_url')));
    },
  );

  test(
    'deadline equality is valid; only positive strictly older rows expire',
    () async {
      for (final key in ['equal', 'before', 'future', 'zero', 'negative']) {
        await insert(key, '正文');
      }
      await insert('unrequested-expired', '正文', deadline: 1);
      // Use the timestamp bound by the real production query, without a clock
      // hook in production or a flaky assumption about wall-clock millisecond.
      probe.beforeCacheSelect = (executor, arguments) async {
        final now = arguments.whereType<int>().singleWhere(
          (value) => value > 0,
        );
        for (final entry in {
          'equal': now,
          'before': now - 1,
          'future': now + 10000,
          'zero': 0,
          'negative': -1,
        }.entries) {
          await executor.runCustom(
            'UPDATE caches SET deadline = ? WHERE key = ?',
            [entry.value, entry.key],
          );
        }
      };
      probe.reset();
      final result = await dao.getValidCacheMetadata([
        'equal',
        'before',
        'future',
        'zero',
        'negative',
      ]);
      probe.beforeCacheSelect = null;
      expect(result.keys.toSet(), {'equal', 'future', 'zero', 'negative'});
      expect(result['zero'], 0);
      expect(result['negative'], -1);
      expect(probe.selects, 1);
      expect(probe.updates, 1);
      expect(probe.deletes, 1);
      expect(await dao.getCacheByKey('before'), isNull);
      expect(await dao.getCacheByKey('unrequested-expired'), isNotNull);
    },
  );

  test(
    '1207 partially matching keys use bounded, deduplicated transactions',
    () async {
      final keys = List.generate(1207, (index) => 'chapter-$index');
      await database.batch((batch) {
        for (var index = 0; index < keys.length; index++) {
          if (index % 4 == 3) continue;
          batch.insert(
            database.caches,
            CachesCompanion.insert(
              key: keys[index],
              value: Value(index % 4 == 1 ? '' : '正文'),
              deadline: Value(index % 4 == 2 ? 1 : 0),
            ),
          );
        }
      });
      probe.reset();
      final result = await dao.getValidCacheMetadata([...keys, ...keys]);
      expect(result.keys.toSet(), {
        for (var index = 0; index < keys.length; index++)
          if (index % 4 == 0) keys[index],
      });
      expect(probe.selects, 3);
      expect(probe.updates, 3);
      expect(probe.deletes, 3);
      expect(probe.transactions, 3);
      expect(probe.maxVariables, lessThanOrEqualTo(503));
      expect(probe.returnedColumns, isNot(contains('value')));
      expect(probe.returnedColumns, isNot(contains('last_access_at')));
    },
  );

  test(
    'touch preserves unshelved retention even for NULL and empty values',
    () async {
      final old =
          DateTime.now().millisecondsSinceEpoch -
          8 * Duration.millisecondsPerDay;
      for (final entry in <String, String?>{
        'body': '正文',
        'empty': '',
        'null': null,
        'whitespace': ' \n',
        'untouched': '正文',
      }.entries) {
        await insert(entry.key, entry.value, lastAccess: old);
      }
      final started = DateTime.now().millisecondsSinceEpoch;
      final result = await dao.getValidCacheMetadata([
        'body',
        'empty',
        'null',
        'whitespace',
        'missing',
      ]);
      expect(result.keys.toSet(), {'body', 'whitespace'});
      // Run cleanup immediately after return: all retention writes must be done.
      expect(await dao.deleteUnshelvedBookCaches(7), 1);
      for (final key in ['body', 'empty', 'null', 'whitespace']) {
        final row = await dao.getCacheByKey(key);
        expect(row, isNotNull);
        expect(row!.lastAccessAt, greaterThanOrEqualTo(started));
      }
      expect(await dao.getCacheByKey('untouched'), isNull);
    },
  );

  test('touch failure does not hide a hit or leave pending work', () async {
    await insert('body', '正文', lastAccess: 1);
    await database.customStatement('''
      CREATE TRIGGER fail_touch BEFORE UPDATE OF last_access_at ON caches
      BEGIN SELECT RAISE(ABORT, 'synthetic touch failure'); END
    ''');
    expect(await dao.getValidCacheMetadata(['body']), {'body': 0});
    expect((await dao.getCacheByKey('body'))!.lastAccessAt, 1);
  });

  test(
    'cancellation after a committed block schedules no subsequent blocks',
    () async {
      final keys = List.generate(1201, (index) => 'key-$index');
      await dao.saveCaches({for (final key in keys) key: '正文'});
      probe.reset();
      final result = await dao.getValidCacheMetadata(
        keys,
        isCancelled: () => probe.updates > 0,
      );
      expect(result.length, 500);
      expect(probe.selects, 1);
      expect(probe.updates, 1);
      expect(probe.transactions, 1);
      await database.customSelect('SELECT 1').get();
      expect(probe.updates, 1, reason: 'no detached touch queue after return');
    },
  );
}
