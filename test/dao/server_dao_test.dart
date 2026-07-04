@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/server_dao.dart';

void main() {
  late AppDatabase db;
  late ServerDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = ServerDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  ServersCompanion createServer({
    String name = '测试服务器',
    String host = '192.168.1.1',
    int port = 1122,
    bool enabled = false,
  }) {
    return ServersCompanion.insert(
      name: name,
      host: Value(host),
      port: Value(port),
      enabled: Value(enabled),
    );
  }

  group('ServerDao', () {
    test('insertServer and getServerByName', () async {
      await dao.insertServer(createServer());

      final result = await dao.getServerByName('测试服务器');
      expect(result, isNotNull);
      expect(result!.host, '192.168.1.1');
      expect(result.port, 1122);
    });

    test('getAllServers returns all servers', () async {
      await dao.insertServer(createServer(name: '服务器1'));
      await dao.insertServer(createServer(name: '服务器2'));

      final servers = await dao.getAllServers();
      expect(servers.length, 2);
    });

    test('deleteServer removes server by name', () async {
      await dao.insertServer(createServer(name: '服务器1'));
      await dao.insertServer(createServer(name: '服务器2'));

      await dao.deleteServer('服务器1');

      final remaining = await dao.getAllServers();
      expect(remaining.length, 1);
      expect(remaining.first.name, '服务器2');
    });

    test('getEnabledServers returns only enabled servers', () async {
      await dao.insertServer(createServer(name: '服务器1', enabled: true));
      await dao.insertServer(createServer(name: '服务器2', enabled: false));
      await dao.insertServer(createServer(name: '服务器3', enabled: true));

      final enabled = await dao.getEnabledServers();
      expect(enabled.length, 2);
    });

    test('enableServer toggles enabled state', () async {
      await dao.insertServer(createServer(enabled: false));

      await dao.enableServer('测试服务器', true);

      final result = await dao.getServerByName('测试服务器');
      expect(result!.enabled, true);
    });

    test('importServers batch inserts with replace', () async {
      await dao.insertServer(createServer(host: '192.168.1.1'));

      await dao.importServers([
        createServer(host: '10.0.0.1'),
      ]);

      final all = await dao.getAllServers();
      expect(all.length, 1);
      expect(all.first.host, '10.0.0.1');
    });

    test('deleteAllServers removes everything', () async {
      await dao.insertServer(createServer(name: '服务器1'));
      await dao.insertServer(createServer(name: '服务器2'));

      await dao.deleteAllServers();

      final all = await dao.getAllServers();
      expect(all.isEmpty, true);
    });
  });
}
