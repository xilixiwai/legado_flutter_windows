import 'dart:io';
import 'package:path/path.dart' as p;
import 'logger.dart';

class PathUtils {
  static String? _projectRoot;
  static bool _directoriesReady = false;
  static bool _usePrivateStorage = false;

  static void init({String? projectRoot}) {
    _projectRoot = projectRoot ?? Directory.current.path;
    LogHelper.debug('[PathUtils] 项目根目录: $_projectRoot');
  }

  static String get projectRoot {
    _projectRoot ??= Directory.current.path;
    return _projectRoot!;
  }

  static String get dataDir => p.join(projectRoot, 'data');
  static String get publicCacheDir => p.join(projectRoot, 'book_cache');
  static String get privateCacheDir => p.join(publicCacheDir, 'private');
  static String get cacheDir =>
      _usePrivateStorage ? privateCacheDir : publicCacheDir;
  static String get logDir => p.join(projectRoot, 'logs');
  static String get dbPath => p.join(dataDir, 'legado.db');
  static String get privateDbPath => p.join(dataDir, 'legado_private.db');

  static bool get isUsingPrivateStorage => _usePrivateStorage;

  /// 切换当前运行会话使用的文件缓存根目录。
  ///
  /// 数据库路径由 [AppDatabase] 显式传入；缓存路径则由阅读和本地书籍
  /// 服务通过这里统一解析。应用切换资料库前必须先调用此方法。
  static void usePrivateStorage(bool value) {
    _usePrivateStorage = value;
  }

  static Future<void> ensureDirectories() async {
    if (_directoriesReady) return;
    await Directory(dataDir).create(recursive: true);
    await Directory(publicCacheDir).create(recursive: true);
    await Directory(logDir).create(recursive: true);
    _directoriesReady = true;
    LogHelper.debug(
      '[PathUtils] 目录已创建: data=$dataDir, cache=$publicCacheDir, logs=$logDir',
    );
  }

  static Future<void> ensurePrivateDirectories() async {
    await ensureDirectories();
    await Directory(privateCacheDir).create(recursive: true);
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

  /// EPUB 正文缓存的格式和源文件指纹信息。
  static String getEpubCacheMetaPath(String bookUrl) {
    return '${getEpubCachePath(bookUrl)}.meta';
  }

  /// EPUB 内嵌图片等资源的解压目录。
  static String getEpubAssetDir(String bookUrl) {
    final fileName = '${bookUrl.hashCode.abs()}_epub_assets';
    return p.join(cacheDir, fileName);
  }
}
