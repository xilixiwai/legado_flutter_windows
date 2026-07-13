import 'dart:io';
import 'package:path/path.dart' as p;
import 'logger.dart';

class PathUtils {
  static String? _projectRoot;
  static bool _directoriesReady = false;

  static void init() {
    _projectRoot = Directory.current.path;
    LogHelper.debug('[PathUtils] 项目根目录: $_projectRoot');
  }

  static String get projectRoot {
    _projectRoot ??= Directory.current.path;
    return _projectRoot!;
  }

  static String get dataDir => p.join(projectRoot, 'data');
  static String get cacheDir => p.join(projectRoot, 'book_cache');
  static String get logDir => p.join(projectRoot, 'logs');
  static String get dbPath => p.join(dataDir, 'legado.db');

  static Future<void> ensureDirectories() async {
    if (_directoriesReady) return;
    await Directory(dataDir).create(recursive: true);
    await Directory(cacheDir).create(recursive: true);
    await Directory(logDir).create(recursive: true);
    _directoriesReady = true;
    LogHelper.debug(
      '[PathUtils] 目录已创建: data=$dataDir, cache=$cacheDir, logs=$logDir',
    );
  }

  static String getBookCachePath(String bookUrl) {
    final fileName = '${bookUrl.hashCode.abs()}.txt';
    return p.join(cacheDir, fileName);
  }

  /// 获取 EPUB 缓存文件路径（解压后的纯文本）
  static String getEpubCachePath(String bookUrl) {
    final fileName = '${bookUrl.hashCode.abs()}_epub.txt';
    return p.join(cacheDir, fileName);
  }
}
