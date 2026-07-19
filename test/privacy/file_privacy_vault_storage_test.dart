import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/privacy/privacy_vault_storage.dart';

void main() {
  test('清空私密资料库不会删除公共数据库', () async {
    final directory = await Directory.systemTemp.createTemp('legado_vault_');
    addTearDown(() => directory.delete(recursive: true));

    final publicDatabase = File('${directory.path}/legado.db')
      ..writeAsStringSync('public');
    final privateDatabasePath = '${directory.path}/legado_private.db';
    for (final suffix in ['', '-wal', '-shm', '-journal']) {
      File('$privateDatabasePath$suffix').writeAsStringSync('private');
    }
    final privateCache = Directory('${directory.path}/book_cache/private')
      ..createSync(recursive: true);
    File('${privateCache.path}/chapter.txt').writeAsStringSync('private cache');

    await FilePrivacyVaultStorage(
      databasePath: privateDatabasePath,
      cacheDirectoryPath: privateCache.path,
    ).clear();

    expect(await publicDatabase.exists(), isTrue);
    for (final suffix in ['', '-wal', '-shm', '-journal']) {
      expect(await File('$privateDatabasePath$suffix').exists(), isFalse);
    }
    expect(await privateCache.exists(), isFalse);
  });
}
