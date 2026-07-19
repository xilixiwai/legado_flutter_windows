import 'dart:io';

import '../utils/path_utils.dart';

abstract interface class PrivacyVaultStorage {
  Future<void> clear();
}

/// 私密资料库在磁盘上的文件边界。
///
/// 私密资料库与公共资料库使用不同的 SQLite 文件和缓存目录。这里的清空
/// 只用于用户忘记密码后明确确认的恢复流程，绝不触碰公共资料库。
class FilePrivacyVaultStorage implements PrivacyVaultStorage {
  const FilePrivacyVaultStorage({this.databasePath, this.cacheDirectoryPath});

  final String? databasePath;
  final String? cacheDirectoryPath;

  @override
  Future<void> clear() async {
    final privateDatabasePath = databasePath ?? PathUtils.privateDbPath;
    for (final suffix in ['', '-wal', '-shm', '-journal']) {
      final file = File('$privateDatabasePath$suffix');
      if (await file.exists()) {
        await file.delete();
      }
    }

    final cacheDirectory = Directory(
      cacheDirectoryPath ?? PathUtils.privateCacheDir,
    );
    if (await cacheDirectory.exists()) {
      await cacheDirectory.delete(recursive: true);
    }
  }
}
