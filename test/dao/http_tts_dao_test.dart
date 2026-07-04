@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/http_tts_dao.dart';

void main() {
  late AppDatabase db;
  late HttpTtsDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = HttpTtsDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  HttpTTSCompanion createHttpTts({
    String name = '测试TTS',
    String url = 'https://tts.example.com',
    bool enabled = true,
  }) {
    return HttpTTSCompanion.insert(
      name: name,
      url: Value(url),
      enabled: Value(enabled),
    );
  }

  group('HttpTtsDao', () {
    test('insertHttpTts and getHttpTtsByName', () async {
      await dao.insertHttpTts(createHttpTts());

      final result = await dao.getHttpTtsByName('测试TTS');
      expect(result, isNotNull);
      expect(result!.url, 'https://tts.example.com');
    });

    test('getAllHttpTts returns all TTS configs', () async {
      await dao.insertHttpTts(createHttpTts(name: 'TTS1'));
      await dao.insertHttpTts(createHttpTts(name: 'TTS2'));

      final all = await dao.getAllHttpTts();
      expect(all.length, 2);
    });

    test('deleteHttpTts removes TTS by name', () async {
      await dao.insertHttpTts(createHttpTts(name: 'TTS1'));
      await dao.insertHttpTts(createHttpTts(name: 'TTS2'));

      await dao.deleteHttpTts('TTS1');

      final remaining = await dao.getAllHttpTts();
      expect(remaining.length, 1);
      expect(remaining.first.name, 'TTS2');
    });

    test('getEnabledHttpTts returns only enabled TTS', () async {
      await dao.insertHttpTts(createHttpTts(name: 'TTS1', enabled: true));
      await dao.insertHttpTts(createHttpTts(name: 'TTS2', enabled: false));
      await dao.insertHttpTts(createHttpTts(name: 'TTS3', enabled: true));

      final enabled = await dao.getEnabledHttpTts();
      expect(enabled.length, 2);
    });

    test('enableHttpTts toggles enabled state', () async {
      await dao.insertHttpTts(createHttpTts(enabled: true));

      await dao.enableHttpTts('测试TTS', false);

      final result = await dao.getHttpTtsByName('测试TTS');
      expect(result!.enabled, false);
    });

    test('importHttpTts batch inserts with replace', () async {
      await dao.insertHttpTts(createHttpTts(name: 'TTS1', url: 'https://old.com'));

      await dao.importHttpTts([
        createHttpTts(name: 'TTS1', url: 'https://new.com'),
        createHttpTts(name: 'TTS2'),
      ]);

      final all = await dao.getAllHttpTts();
      expect(all.length, 2);

      final tts1 = await dao.getHttpTtsByName('TTS1');
      expect(tts1!.url, 'https://new.com');
    });

    test('deleteAllHttpTts removes everything', () async {
      await dao.insertHttpTts(createHttpTts(name: 'TTS1'));
      await dao.insertHttpTts(createHttpTts(name: 'TTS2'));

      await dao.deleteAllHttpTts();

      final all = await dao.getAllHttpTts();
      expect(all.isEmpty, true);
    });

    test('updateLastUpdateTime sets timestamp', () async {
      await dao.insertHttpTts(createHttpTts());

      await dao.updateLastUpdateTime('测试TTS');

      final result = await dao.getHttpTtsByName('测试TTS');
      expect(result!.lastUpdateTime, greaterThan(0));
    });
  });
}
