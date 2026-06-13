import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/book_groups_table.dart';

part 'book_group_dao.g.dart';

@DriftAccessor(tables: [BookGroups])
class BookGroupDao extends DatabaseAccessor<AppDatabase> with _$BookGroupDaoMixin {
  BookGroupDao(AppDatabase db) : super(db);

  Future<List<BookGroup>> getAllBookGroups() =>
      (select(bookGroups)..orderBy([(t) => OrderingTerm.asc(t.order)])).get();

  Stream<List<BookGroup>> watchAllBookGroups() =>
      (select(bookGroups)..orderBy([(t) => OrderingTerm.asc(t.order)])).watch();

  Future<BookGroup?> getBookGroupById(int groupId) =>
      (select(bookGroups)..where((t) => t.groupId.equals(groupId))).getSingleOrNull();

  Future<int> insertBookGroup(BookGroupsCompanion bookGroup) => into(bookGroups).insert(bookGroup);

  Future<bool> updateBookGroup(BookGroupsCompanion bookGroup) => update(bookGroups).replace(bookGroup);

  Future<int> deleteBookGroup(int groupId) =>
      (delete(bookGroups)..where((t) => t.groupId.equals(groupId))).go();

  Future<void> updateBookGroupOrder(int groupId, int order) async {
    await (update(bookGroups)..where((t) => t.groupId.equals(groupId)))
        .write(BookGroupsCompanion(order: Value(order)));
  }

  Future<void> updateBookGroupName(int groupId, String name) async {
    await (update(bookGroups)..where((t) => t.groupId.equals(groupId)))
        .write(BookGroupsCompanion(groupName: Value(name)));
  }

  Future<int> getBookGroupsCount() async {
    final count = bookGroups.groupId.count();
    final query = selectOnly(bookGroups)..addColumns([count]);
    final result = await query.getSingle();
    return result.read(count) ?? 0;
  }

  Future<List<BookGroup>> getBookGroupsByShow(bool show) =>
      (select(bookGroups)..where((t) => t.show.equals(show))).get();
}
