import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import '../utils/logger.dart';
import '../utils/path_utils.dart';
import '../utils/close_diagnostics.dart';

/// 未入架书籍的进度。每个实例固定属于一个文件作用域，旧页面可继续
/// 保存到它原来的实例；切库不清空或挪用旧实例的内存。
///
/// JSON 格式与 1 秒防抖保持不变。读取/写入失败会保留现有内存并向调用方
/// 报错；自动保存记录错误，后续保存、切库或关闭时可重试。
class TempProgressManager {
  static final Map<String, TempProgressManager> _scopes = {};

  factory TempProgressManager({bool? isPrivate}) {
    final private = isPrivate ?? PathUtils.isUsingPrivateStorage;
    final path =
        pathOverrideForTesting ??
        p.join(
          PathUtils.dataDir,
          private ? 'temp_progress_private.json' : 'temp_progress.json',
        );
    return _scopes.putIfAbsent(
      path,
      () => TempProgressManager._(path, private),
    );
  }

  TempProgressManager._(this._filePath, this.isPrivate);

  @visibleForTesting
  factory TempProgressManager.forTesting(
    String path, {
    bool isPrivate = false,
  }) {
    return _scopes.putIfAbsent(
      path,
      () => TempProgressManager._(path, isPrivate),
    );
  }

  final String _filePath;
  final bool isPrivate;
  static const Duration _persistDebounce = Duration(seconds: 1);
  final Map<String, Map<String, dynamic>> _tempProgress = {};
  Timer? _debounce;
  bool _loaded = false;
  Future<void>? _loading;
  Future<void>? _persisting;
  int _revision = 0;
  int _savedRevision = 0;

  Map<String, Object?> get diagnosticState => {
    'scope': isPrivate ? 'private' : 'public',
    'debounceActive': _debounce?.isActive ?? false,
    'persisting': _persisting != null,
    'loaded': _loaded,
    'entryCount': _tempProgress.length,
    'dirty': _revision != _savedRevision,
  };

  @visibleForTesting
  static String? pathOverrideForTesting;
  @visibleForTesting
  Future<void> Function()? beforeLoadForTesting;
  @visibleForTesting
  Future<void> Function()? beforePersistForTesting;

  /// 同一实例只加载一次；所有等待者共享加载结果。成功前不发布部分数据，
  /// 失败也不把文件视为空，避免后续保存覆盖原文件。
  Future<void> ensureLoaded() {
    if (_loaded) return Future<void>.value();
    final existing = _loading;
    if (existing != null) return existing;
    late final Future<void> task;
    task = _load().whenComplete(() {
      if (identical(_loading, task)) _loading = null;
    });
    _loading = task;
    return task;
  }

  Future<void> _load() async {
    try {
      await beforeLoadForTesting?.call();
      final file = File(_filePath);
      final entries = <String, Map<String, dynamic>>{};
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is! Map) {
          throw const FormatException('临时进度文件根节点不是对象');
        }
        for (final entry in decoded.entries) {
          final value = entry.value;
          if (value is Map && value['chapterIndex'] is int) {
            entries[entry.key.toString()] = {
              'chapterIndex': value['chapterIndex'],
              'chapterPos': value['chapterPos'] is int
                  ? value['chapterPos']
                  : 0,
              'chapterTitle': value['chapterTitle'] is String
                  ? value['chapterTitle'] as String
                  : null,
            };
          }
        }
      }
      _tempProgress.addAll(entries);
      _loaded = true;
      LogHelper.info('[TempProgress] 已加载临时进度 ${entries.length} 条');
    } catch (e) {
      LogHelper.warning('[TempProgress] 临时进度文件读取失败，保留原状态', error: e);
      rethrow;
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
    _revision++;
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

  /// 加入书架后只清除此实例的临时记录。
  Future<void> clear(String bookUrl) async {
    await ensureLoaded();
    if (_tempProgress.remove(bookUrl) != null) {
      _revision++;
      _schedulePersist();
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _debounce?.cancel();
    _debounce = null;
    _loaded = false;
    _loading = null;
    _persisting = null;
    _revision = 0;
    _savedRevision = 0;
    _tempProgress.clear();
    beforeLoadForTesting = null;
    beforePersistForTesting = null;
  }

  @visibleForTesting
  static void resetAllForTesting() {
    for (final scope in _scopes.values) {
      scope.resetForTesting();
    }
    _scopes.clear();
  }

  void _schedulePersist() {
    _debounce?.cancel();
    _debounce = Timer(_persistDebounce, () {
      // _doPersist 已记日志；失败仍保留 dirty 状态，不能成为未处理异步异常。
      unawaited(persistNow().catchError((Object _) {}));
    });
  }

  /// 关闭时包含切走后仍由旧页面持有的实例，不加载尚未使用的文件。
  static Future<void> persistAll() async {
    await Future.wait(
      _scopes.values.toList().map((scope) => scope.persistNow()),
    );
  }

  /// 同一文件的写入串行，写入期间出现新进度会继续保存下一份快照。
  /// Future 只有在写入成功后才完成；失败不清除待保存数据。
  Future<void> persistNow() async {
    _debounce?.cancel();
    _debounce = null;
    // 让已发起的 saveProgress/clear 完成其加载等待，包含关闭前的末次更新。
    await Future<void>.value();
    final loading = _loading;
    if (loading != null) await loading;
    final existing = _persisting;
    if (existing != null) {
      CloseDiagnostics.event('temp_wait_existing', result: 'waiting');
      await existing;
      return persistNow();
    }
    if (!_loaded || _revision == _savedRevision) return;
    late final Future<void> task;
    task = _doPersist().whenComplete(() {
      if (identical(_persisting, task)) _persisting = null;
    });
    _persisting = task;
    await task;
  }

  Future<void> _doPersist() async {
    final span = CloseDiagnostics.start(
      'temp_file_persist',
      fields: {
        'scope': isPrivate ? 'private' : 'public',
        'entryCount': _tempProgress.length,
      },
    );
    try {
      while (_revision != _savedRevision) {
        final revision = _revision;
        final content = _tempProgress.isEmpty
            ? null
            : jsonEncode(_tempProgress);
        await beforePersistForTesting?.call();
        final file = File(_filePath);
        if (content == null) {
          if (await file.exists()) await file.delete();
        } else {
          await file.parent.create(recursive: true);
          // 先完整写入同目录临时文件，再替换；写入失败不截断原进度文件。
          final pending = File('$_filePath.tmp');
          await pending.writeAsString(content, flush: true);
          await pending.rename(_filePath);
        }
        _savedRevision = revision;
      }
      span.finish(result: 'success');
    } catch (e) {
      span.finish(
        result: 'failed',
        fields: {'errorType': e.runtimeType.toString()},
      );
      LogHelper.warning('[TempProgress] 临时进度落盘失败，保留待保存数据', error: e);
      rethrow;
    }
  }
}
