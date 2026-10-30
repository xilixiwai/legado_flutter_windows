import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import '../utils/logger.dart';
import '../utils/path_utils.dart';
import '../utils/close_diagnostics.dart';

/// 临时书籍进度管理器。
///
/// 保存未加入书架的书籍的阅读进度。进度持久化到当前资料库作用域对应的
/// JSON 文件（公共库 `data/temp_progress.json`、隐私库
/// `data/temp_progress_private.json`，互相隔离——隐私模式书架的临时书
/// URL 不得写进公共目录），加入书架后由调用方迁移到数据库并 [clear]。
///
/// 写盘带 1 秒防抖：连续翻页只在停顿后落盘一次；窗口关闭流程调用
/// [persistNow] 立即落盘。文件损坏或写入失败只记日志，不影响阅读。
class TempProgressManager {
  static final TempProgressManager _instance = TempProgressManager._();
  factory TempProgressManager() => _instance;
  TempProgressManager._();

  static const Duration _persistDebounce = Duration(seconds: 1);

  /// 内存临时进度存储: bookUrl -> {chapterIndex, chapterPos, chapterTitle}
  final Map<String, Map<String, dynamic>> _tempProgress = {};
  Timer? _debounce;
  bool _loaded = false;
  Future<void>? _persisting;
  Map<String, Object?> get diagnosticState => {
    'debounceActive': _debounce?.isActive ?? false,
    'persisting': _persisting != null,
    'loaded': _loaded,
    'entryCount': _tempProgress.length,
  };

  /// 测试注入的落盘文件路径覆盖。
  static String? pathOverrideForTesting;

  static String get _filePath {
    if (pathOverrideForTesting != null) return pathOverrideForTesting!;
    final name = PathUtils.isUsingPrivateStorage
        ? 'temp_progress_private.json'
        : 'temp_progress.json';
    return p.join(PathUtils.dataDir, name);
  }

  /// 从磁盘加载当前作用域的临时进度。同步读取接口（[getProgress] 等）
  /// 依赖它先完成；应用启动与资料库切换后各调用一次。
  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final file = File(_filePath);
      if (!file.existsSync()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return;
      for (final entry in decoded.entries) {
        final value = entry.value;
        if (value is Map && value['chapterIndex'] is int) {
          _tempProgress[entry.key.toString()] = {
            'chapterIndex': value['chapterIndex'],
            'chapterPos': value['chapterPos'] is int ? value['chapterPos'] : 0,
            'chapterTitle': value['chapterTitle'] is String
                ? value['chapterTitle'] as String
                : null,
          };
        }
      }
      LogHelper.info('[TempProgress] 已加载临时进度 ${_tempProgress.length} 条');
    } catch (e) {
      LogHelper.warning('[TempProgress] 临时进度文件读取失败，按空处理', error: e);
    }
  }

  /// 保存临时进度
  Future<void> saveProgress(
    String bookUrl,
    int chapterIndex,
    int chapterPos, [
    String? chapterTitle,
  ]) async {
    await ensureLoaded();
    _tempProgress[bookUrl] = {
      'chapterIndex': chapterIndex,
      'chapterPos': chapterPos,
      'chapterTitle': chapterTitle,
    };
    _schedulePersist();
  }

  /// 获取临时进度
  Map<String, dynamic>? getProgress(String bookUrl) {
    return _tempProgress[bookUrl];
  }

  /// 获取临时进度的章节索引
  int getChapterIndex(String bookUrl) {
    return _tempProgress[bookUrl]?['chapterIndex'] as int? ?? 0;
  }

  /// 获取临时进度的页面位置
  int getChapterPos(String bookUrl) {
    return _tempProgress[bookUrl]?['chapterPos'] as int? ?? 0;
  }

  /// 是否有临时进度
  bool hasProgress(String bookUrl) {
    return _tempProgress.containsKey(bookUrl);
  }

  /// 清除临时进度（加入书架后调用）
  Future<void> clear(String bookUrl) async {
    if (_tempProgress.remove(bookUrl) != null) {
      _schedulePersist();
    }
  }

  /// 仅供测试：清空内存态与加载标记，下一次读写重新从磁盘加载。
  void resetForTesting() {
    _debounce?.cancel();
    _debounce = null;
    _loaded = false;
    _tempProgress.clear();
  }

  /// 资料库切换后重载：先落盘旧作用域，再清空内存并加载新作用域文件。
  Future<void> reloadForScope() async {
    await persistNow();
    _tempProgress.clear();
    _loaded = false;
    await ensureLoaded();
  }

  void _schedulePersist() {
    _debounce?.cancel();
    _debounce = Timer(_persistDebounce, () {
      unawaited(persistNow());
    });
  }

  /// 立即把内存进度落盘（取消防抖）。串行化执行，避免并发写同一文件。
  Future<void> persistNow() async {
    _debounce?.cancel();
    _debounce = null;
    final existing = _persisting;
    if (existing != null) {
      CloseDiagnostics.event('temp_wait_existing', result: 'waiting');
      await existing.catchError((Object _) {});
    }
    if (_persisting != null) {
      // 前一次写盘完成后由其自身覆盖最新内存态，无需重复写。
      return;
    }
    final future = _doPersist();
    _persisting = future;
    try {
      await future;
    } finally {
      if (identical(_persisting, future)) _persisting = null;
    }
  }

  Future<void> _doPersist() async {
    final span = CloseDiagnostics.start(
      'temp_file_persist',
      fields: {
        'scope': PathUtils.isUsingPrivateStorage ? 'private' : 'public',
        'entryCount': _tempProgress.length,
      },
    );
    try {
      if (!PathUtils.isUsingPrivateStorage || pathOverrideForTesting != null) {
        // 公共作用域（或测试注入路径）才确保目录存在；隐私目录由
        // 切换流程通过 ensurePrivateDirectories 创建。
        await Directory(PathUtils.dataDir).create(recursive: true);
      } else {
        await PathUtils.ensurePrivateDirectories();
      }
      final file = File(_filePath);
      if (_tempProgress.isEmpty) {
        if (file.existsSync()) await file.delete();
        return;
      }
      final content = jsonEncode(_tempProgress);
      await file.writeAsString(content, flush: true);
    } catch (e) {
      span.finish(
        result: 'failed',
        fields: {'errorType': e.runtimeType.toString()},
      );
      LogHelper.warning('[TempProgress] 临时进度落盘失败', error: e);
    } finally {
      span.finish(result: 'success');
    }
  }
}
