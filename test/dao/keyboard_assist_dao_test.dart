@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/keyboard_assist_dao.dart';

void main() {
  late AppDatabase db;
  late KeyboardAssistDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = KeyboardAssistDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  KeyboardAssistsCompanion createKeyboardAssist({
    String keyEvent = 'ArrowRight',
    String action = 'nextPage',
    int order = 0,
  }) {
    return KeyboardAssistsCompanion.insert(
      keyEvent: Value(keyEvent),
      action: Value(action),
      order: Value(order),
    );
  }

  group('KeyboardAssistDao', () {
    test('insertKeyboardAssist and getKeyboardAssistById', () async {
      final id = await dao.insertKeyboardAssist(createKeyboardAssist());

      final result = await dao.getKeyboardAssistById(id);
      expect(result, isNotNull);
      expect(result!.keyEvent, 'ArrowRight');
      expect(result.action, 'nextPage');
    });

    test('getAllKeyboardAssists returns assists ordered by order field', () async {
      await dao.insertKeyboardAssist(createKeyboardAssist(
        keyEvent: 'ArrowLeft',
        action: 'prevPage',
        order: 2,
      ));
      await dao.insertKeyboardAssist(createKeyboardAssist(
        keyEvent: 'ArrowRight',
        action: 'nextPage',
        order: 1,
      ));

      final assists = await dao.getAllKeyboardAssists();
      expect(assists.length, 2);
      expect(assists[0].keyEvent, 'ArrowRight');
      expect(assists[1].keyEvent, 'ArrowLeft');
    });

    test('deleteKeyboardAssist removes assist by id', () async {
      final id1 = await dao.insertKeyboardAssist(createKeyboardAssist(
        keyEvent: 'ArrowLeft',
      ));
      await dao.insertKeyboardAssist(createKeyboardAssist(
        keyEvent: 'ArrowRight',
      ));

      await dao.deleteKeyboardAssist(id1);

      final remaining = await dao.getAllKeyboardAssists();
      expect(remaining.length, 1);
      expect(remaining.first.keyEvent, 'ArrowRight');
    });

    test('getKeyboardAssistsByKeyEvent filters by key event', () async {
      await dao.insertKeyboardAssist(createKeyboardAssist(
        keyEvent: 'ArrowRight',
        action: 'nextPage',
      ));
      await dao.insertKeyboardAssist(createKeyboardAssist(
        keyEvent: 'ArrowRight',
        action: 'nextChapter',
      ));
      await dao.insertKeyboardAssist(createKeyboardAssist(
        keyEvent: 'ArrowLeft',
        action: 'prevPage',
      ));

      final rightAssists = await dao.getKeyboardAssistsByKeyEvent('ArrowRight');
      expect(rightAssists.length, 2);

      final leftAssists = await dao.getKeyboardAssistsByKeyEvent('ArrowLeft');
      expect(leftAssists.length, 1);
    });

    test('importKeyboardAssists batch inserts with replace', () async {
      final id = await dao.insertKeyboardAssist(createKeyboardAssist(
        keyEvent: 'ArrowRight',
        action: 'oldAction',
      ));

      await dao.importKeyboardAssists([
        KeyboardAssistsCompanion(
          id: Value(id),
          keyEvent: const Value('ArrowRight'),
          action: const Value('newAction'),
          order: const Value(0),
        ),
        createKeyboardAssist(
          keyEvent: 'ArrowLeft',
          action: 'prevPage',
        ),
      ]);

      final all = await dao.getAllKeyboardAssists();
      expect(all.length, 2);

      final right = all.firstWhere((a) => a.keyEvent == 'ArrowRight');
      expect(right.action, 'newAction');
    });

    test('deleteAllKeyboardAssists removes everything', () async {
      await dao.insertKeyboardAssist(createKeyboardAssist(keyEvent: 'A'));
      await dao.insertKeyboardAssist(createKeyboardAssist(keyEvent: 'B'));

      await dao.deleteAllKeyboardAssists();

      final all = await dao.getAllKeyboardAssists();
      expect(all.isEmpty, true);
    });
  });
}
