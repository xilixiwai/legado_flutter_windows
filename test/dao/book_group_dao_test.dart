@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/book_group_dao.dart';

void main() {
  late AppDatabase db;
  late BookGroupDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = BookGroupDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('BookGroupDao', () {
    Future<void> clearDefaultGroups() async {
      for (final id in [-1, -2, -3, -4, -5, -11]) {
        await dao.deleteBookGroup(id);
      }
    }

    test('insertBookGroup and getBookGroupById', () async {
      await dao.insertBookGroup(BookGroupsCompanion.insert(
        groupId: const Value(1),
        groupName: const Value('我的书架'),
      ));

      final result = await dao.getBookGroupById(1);
      expect(result, isNotNull);
      expect(result!.groupName, '我的书架');
    });

    test('getAllBookGroups returns groups ordered by order field', () async {
      await clearDefaultGroups();
      await dao.insertBookGroup(BookGroupsCompanion.insert(
        groupId: const Value(1),
        groupName: const Value('B组'),
        order: const Value(2),
      ));
      await dao.insertBookGroup(BookGroupsCompanion.insert(
        groupId: const Value(2),
        groupName: const Value('A组'),
        order: const Value(1),
      ));

      final groups = await dao.getAllBookGroups();
      expect(groups.length, 2);
      expect(groups[0].groupName, 'A组');
      expect(groups[1].groupName, 'B组');
    });

    test('deleteBookGroup removes group by id', () async {
      await clearDefaultGroups();
      await dao.insertBookGroup(BookGroupsCompanion.insert(
        groupId: const Value(1),
        groupName: const Value('组1'),
      ));
      await dao.insertBookGroup(BookGroupsCompanion.insert(
        groupId: const Value(2),
        groupName: const Value('组2'),
      ));

      await dao.deleteBookGroup(1);

      final remaining = await dao.getAllBookGroups();
      expect(remaining.length, 1);
      expect(remaining.first.groupId, 2);
    });

    test('updateBookGroupOrder updates order value', () async {
      await dao.insertBookGroup(BookGroupsCompanion.insert(
        groupId: const Value(1),
        groupName: const Value('测试组'),
      ));

      await dao.updateBookGroupOrder(1, 10);

      final result = await dao.getBookGroupById(1);
      expect(result!.order, 10);
    });

    test('updateBookGroupName updates group name', () async {
      await dao.insertBookGroup(BookGroupsCompanion.insert(
        groupId: const Value(1),
        groupName: const Value('旧名称'),
      ));

      await dao.updateBookGroupName(1, '新名称');

      final result = await dao.getBookGroupById(1);
      expect(result!.groupName, '新名称');
    });

    test('getBookGroupsCount returns correct count', () async {
      await clearDefaultGroups();
      expect(await dao.getBookGroupsCount(), 0);

      await dao.insertBookGroup(BookGroupsCompanion.insert(
        groupId: const Value(1),
      ));
      expect(await dao.getBookGroupsCount(), 1);

      await dao.insertBookGroup(BookGroupsCompanion.insert(
        groupId: const Value(2),
      ));
      expect(await dao.getBookGroupsCount(), 2);
    });

    test('getBookGroupsByShow filters by show flag', () async {
      await clearDefaultGroups();
      await dao.insertBookGroup(BookGroupsCompanion.insert(
        groupId: const Value(1),
        show: const Value(true),
      ));
      await dao.insertBookGroup(BookGroupsCompanion.insert(
        groupId: const Value(2),
        show: const Value(false),
      ));
      await dao.insertBookGroup(BookGroupsCompanion.insert(
        groupId: const Value(3),
        show: const Value(true),
      ));

      final visible = await dao.getBookGroupsByShow(true);
      expect(visible.length, 2);

      final hidden = await dao.getBookGroupsByShow(false);
      expect(hidden.length, 1);
    });
  });
}
