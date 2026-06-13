import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/servers_table.dart';

part 'server_dao.g.dart';

@DriftAccessor(tables: [Servers])
class ServerDao extends DatabaseAccessor<AppDatabase> with _$ServerDaoMixin {
  ServerDao(AppDatabase db) : super(db);

  Future<List<Server>> getAllServers() => select(servers).get();

  Stream<List<Server>> watchAllServers() => select(servers).watch();

  Future<Server?> getServerByName(String name) =>
      (select(servers)..where((t) => t.name.equals(name))).getSingleOrNull();

  Future<int> insertServer(ServersCompanion server) => into(servers).insert(server);

  Future<bool> updateServer(ServersCompanion server) => update(servers).replace(server);

  Future<int> deleteServer(String name) =>
      (delete(servers)..where((t) => t.name.equals(name))).go();

  Future<List<Server>> getEnabledServers() =>
      (select(servers)..where((t) => t.enabled.equals(true))).get();

  Future<void> enableServer(String name, bool enabled) async {
    await (update(servers)..where((t) => t.name.equals(name)))
        .write(ServersCompanion(enabled: Value(enabled)));
  }

  Future<void> importServers(List<ServersCompanion> serversList) async {
    await batch((batch) {
      batch.insertAll(servers, serversList, mode: InsertMode.insertOrReplace);
    });
  }

  Future<void> deleteAllServers() => delete(servers).go();
}