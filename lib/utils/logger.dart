import 'dart:developer' as developer;
import 'package:shared_preferences/shared_preferences.dart';
import '../ui/settings/log_viewer_page.dart';

enum LogLevel { debug, info, warning, error }

/// 分类调试开关：按模块控制日志输出
///
/// 默认：Search/Reader/Error 开启，其它关闭。
/// 在调试模式（LogConfig.isDebugMode=true）下，所有开关自动开启。
class DebugFlags {
  // ===== 模块开关 =====
  static bool search = true;    // 搜索流程
  static bool reader = true;    // 阅读器流程
  static bool preload = false;  // 预加载
  static bool cache = false;    // 缓存读写
  static bool parser = false;   // 内容解析
  static bool network = false;  // 网络请求
  static bool rule = false;     // 规则引擎（链式规则等）
  static bool js = false;       // JS 执行
  static bool rawHtml = false;  // 原始 HTML 缓存日志

  /// 全部开启（调试模式自动调用）
  static void enableAll() {
    search = reader = preload = cache = parser = network = rule = js = rawHtml = true;
  }

  /// 恢复默认
  static void resetDefaults() {
    search = true;
    reader = true;
    preload = false;
    cache = false;
    parser = false;
    network = false;
    rule = false;
    js = false;
    rawHtml = false;
  }

  /// 是否允许指定模块输出
  static bool isEnabled(String module) {
    switch (module) {
      case 'search': return search;
      case 'reader': return reader;
      case 'preload': return preload;
      case 'cache': return cache;
      case 'parser': return parser;
      case 'network': return network;
      case 'rule': return rule;
      case 'js': return js;
      case 'rawHtml': return rawHtml;
      default: return true; // 未知模块默认放行
    }
  }
}

/// 全局日志配置，支持调试模式开关
class LogConfig {
  static bool isDebugMode = false;
  static const _prefKey = 'debug_mode';

  /// 初始化（在 main.dart 中调用）
  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    isDebugMode = prefs.getBool(_prefKey) ?? false;
    _applyLevel();
  }

  /// 切换调试模式
  static Future<void> setDebugMode(bool enabled) async {
    isDebugMode = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, enabled);
    _applyLevel();
  }

  static void _applyLevel() {
    Logger.setLevel(isDebugMode ? LogLevel.debug : LogLevel.info);
    // 注意：DebugFlags 独立于 isDebugMode，不自动全开。
    // 用户需要查看特定模块日志时，手动设置 DebugFlags.xxx = true。
  }
}

class Logger {
  static LogLevel _level = LogLevel.info; // 默认 Info 级别，Debug 日志不输出
  static const String _defaultTag = 'Legado';

  // 搜索会话 ID：每次搜索递增，便于追踪同一搜索流程的所有日志
  static int _searchSessionCounter = 0;
  static int get currentSearchSession => _searchSessionCounter;
  static int nextSearchSession() => ++_searchSessionCounter;

  // 日志去重：记录最近的日志，避免重复输出
  static final Map<String, int> _recentLogs = {};
  static const int _dedupeWindowMs = 1000; // 1 秒内的相同日志只输出一次
  static const int _debugDedupeWindowMs = 2000; // Debug 日志 2 秒内去重

  static void setLevel(LogLevel level) {
    _level = level;
  }

  static void debug(String message, {String tag = _defaultTag, Object? error, StackTrace? stackTrace}) {
    if (_level.index <= LogLevel.debug.index) {
      _log(LogLevel.debug, tag, message, error, stackTrace);
    }
  }

  static void info(String message, {String tag = _defaultTag, Object? error, StackTrace? stackTrace}) {
    if (_level.index <= LogLevel.info.index) {
      _log(LogLevel.info, tag, message, error, stackTrace);
    }
  }

  static void warning(String message, {String tag = _defaultTag, Object? error, StackTrace? stackTrace}) {
    if (_level.index <= LogLevel.warning.index) {
      _log(LogLevel.warning, tag, message, error, stackTrace);
    }
  }

  static void error(String message, {String tag = _defaultTag, Object? error, StackTrace? stackTrace}) {
    if (_level.index <= LogLevel.error.index) {
      _log(LogLevel.error, tag, message, error, stackTrace);
    }
  }

  /// 模块级 debug 日志：仅当 DebugFlags 对应模块开启时输出
  ///
  /// 用法：`Logger.module('search', '搜索开始', tag: 'Search')`
  static void module(String moduleName, String message, {String tag = _defaultTag}) {
    if (!DebugFlags.isEnabled(moduleName)) return;
    if (_level.index <= LogLevel.debug.index) {
      _log(LogLevel.debug, tag, message, null, null);
    }
  }

  static void _log(LogLevel level, String tag, String message, Object? error, StackTrace? stackTrace) {
    // 日志去重：相同日志在时间窗口内只输出一次
    final dedupeKey = '$tag:$message';
    final now = DateTime.now().millisecondsSinceEpoch;
    final windowMs = level == LogLevel.debug ? _debugDedupeWindowMs : _dedupeWindowMs;
    final lastTime = _recentLogs[dedupeKey];
    if (lastTime != null && now - lastTime < windowMs) {
      return; // 跳过重复日志
    }
    _recentLogs[dedupeKey] = now;
    // 定期清理旧记录（保留最近 100 条）
    if (_recentLogs.length > 100) {
      _recentLogs.removeWhere((_, time) => now - time > _dedupeWindowMs * 10);
    }

    final levelStr = level.name.toUpperCase();
    final timestamp = DateTime.now().toIso8601String();
    final stringBuffer = StringBuffer()
      ..write('[$timestamp] [$levelStr] [$tag] $message');

    if (error != null) {
      stringBuffer.write('\nError: $error');
    }
    if (stackTrace != null) {
      stringBuffer.write('\nStackTrace: $stackTrace');
    }

    final logMessage = stringBuffer.toString();

    // 输出到控制台
    print(logMessage);

    // 输出到 LogBuffer（用于 UI 显示）
    LogBuffer.add(logMessage);

    // 同时输出到 developer log
    developer.log(
      message,
      name: tag,
      level: _levelToNumber(level),
      error: error,
      stackTrace: stackTrace,
    );
  }

  static int _levelToNumber(LogLevel level) {
    switch (level) {
      case LogLevel.debug:
        return 0;
      case LogLevel.info:
        return 800;
      case LogLevel.warning:
        return 900;
      case LogLevel.error:
        return 1000;
    }
  }
}

/// 批量日志压缩器：循环日志只保留首尾，中间用统计替代
///
/// 用法：
/// ```dart
/// final batch = BatchLogger('章节读取');
/// for (var i = 0; i < total; i++) {
///   batch.add('第 ${i+1} 章: ${titles[i]}');
/// }
/// batch.finish('共 $total 章');
/// ```
class BatchLogger {
  final String _tag;
  final int _headCount;
  final int _tailCount;
  final List<String> _messages = [];
  int _errorCount = 0;
  String? _firstError;

  BatchLogger(this._tag, {int headCount = 3, int tailCount = 3})
      : _headCount = headCount,
        _tailCount = tailCount;

  /// 添加一条日志。如果 message 包含 error 相关关键词，会记录错误信息。
  void add(String message, {bool isError = false}) {
    if (isError) {
      _errorCount++;
      _firstError ??= message;
    }
    _messages.add(message);
  }

  /// 完成并输出压缩后的日志。
  void finish(String summary) {
    final total = _messages.length;
    if (total <= _headCount + _tailCount) {
      // 数量少，直接全部输出
      for (final msg in _messages) {
        Logger.debug('[$_tag] $msg');
      }
      Logger.debug('[$_tag] $summary');
      return;
    }

    // 输出前 N 条
    for (var i = 0; i < _headCount; i++) {
      Logger.debug('[$_tag] ${_messages[i]}');
    }

    // 输出中间统计
    final skipped = total - _headCount - _tailCount;
    var middleLine = '[$_tag] ... 中间已处理 $skipped 条 ...';
    if (_errorCount > 0) {
      middleLine += ' (其中 $_errorCount 条异常, 首次: $_firstError)';
    }
    Logger.debug(middleLine);

    // 输出后 N 条
    for (var i = total - _tailCount; i < total; i++) {
      Logger.debug('[$_tag] ${_messages[i]}');
    }

    Logger.debug('[$_tag] $summary');
  }
}

class LogHelper {
  static const String _bookInfoTag = 'BookInfo';
  static const String _webBookTag = 'WebBook';
  static const String _analyzerTag = 'Analyzer';
  static const String _databaseTag = 'Database';
  static const String _networkTag = 'Network';
  static const int _maxLogLength = 200;

  // ===== 搜索会话追踪 =====
  /// 生成搜索会话标签，如 `Search#3`
  static String searchTag() => 'Search#${Logger.currentSearchSession}';

  /// 开始新的搜索会话，返回会话标签
  static String beginSearchSession(String keyword) {
    final id = Logger.nextSearchSession();
    final tag = 'Search#$id';
    Logger.info('━━━ 搜索会话开始 ━━━ keyword="$keyword"', tag: tag);
    return tag;
  }

  // 日志去重：相同日志在时间窗口内只输出一次
  static final Map<String, int> _lastLogTime = {};
  static const int _minIntervalMs = 2000;

  static String _truncate(String text) {
    if (text.length <= _maxLogLength) return text;
    return '${text.substring(0, _maxLogLength)}... (共${text.length}字符)';
  }

  // 通用日志方法
  static void debug(String message, {String tag = 'Legado', Object? error, StackTrace? stackTrace}) {
    Logger.debug(message, tag: tag, error: error, stackTrace: stackTrace);
  }

  /// 带去重的 debug 日志，相同日志在 intervalMs 毫秒内只输出一次
  static void debugOnce(String message, {String tag = 'Legado', int intervalMs = 2000}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final key = '$tag:$message';
    if (_lastLogTime.containsKey(key) && now - _lastLogTime[key]! < intervalMs) {
      return;
    }
    _lastLogTime[key] = now;
    debug(message, tag: tag);
    // 定期清理旧记录
    if (_lastLogTime.length > 50) {
      _lastLogTime.removeWhere((_, time) => now - time > intervalMs * 10);
    }
  }

  static void info(String message, {String tag = 'Legado', Object? error, StackTrace? stackTrace}) {
    Logger.info(message, tag: tag, error: error, stackTrace: stackTrace);
  }

  static void warning(String message, {String tag = 'Legado', Object? error, StackTrace? stackTrace}) {
    Logger.warning(message, tag: tag, error: error, stackTrace: stackTrace);
  }

  static void error(String message, {String tag = 'Legado', Object? error, StackTrace? stackTrace}) {
    Logger.error(message, tag: tag, error: error, stackTrace: stackTrace);
  }

  // BookInfo 相关日志
  static void bookInfoStart(String url, String sourceName) {
    Logger.info('开始获取书籍详情: url=$url, source=$sourceName', tag: _bookInfoTag);
  }

  static void bookInfoFetchSuccess(int contentLength) {
    Logger.info('获取页面内容成功: length=$contentLength', tag: _bookInfoTag);
  }

  static void bookInfoFetchFailed(String url, Object error) {
    Logger.error('获取页面内容失败: url=$url', tag: _bookInfoTag, error: error);
  }

  static void bookInfoParseStart(String ruleName) {
    Logger.debug('开始解析书籍信息: rule=$ruleName', tag: _bookInfoTag);
  }

  static void bookInfoFieldParsed(String fieldName, String value) {
    Logger.debug('解析字段: $fieldName=$value', tag: _bookInfoTag);
  }

  static void bookInfoFieldEmpty(String fieldName) {
    Logger.warning('字段为空: $fieldName', tag: _bookInfoTag);
  }

  static void bookInfoParseSuccess(String bookName) {
    Logger.info('解析书籍信息成功: name=$bookName', tag: _bookInfoTag);
  }

  static void bookInfoParseFailed(Object error, StackTrace stackTrace) {
    Logger.error('解析书籍信息失败', tag: _bookInfoTag, error: error, stackTrace: stackTrace);
  }

  static void bookInfoFallbackToSearchBook(String bookName) {
    Logger.info('使用搜索结果作为书籍信息: name=$bookName', tag: _bookInfoTag);
  }

  // WebBook 相关日志
  static void searchStart(String keyword, int sourceCount) {
    Logger.info('开始搜索: keyword=$keyword, sources=$sourceCount', tag: _webBookTag);
  }

  static void searchSourceStart(String sourceName, String url) {
    Logger.debug('搜索书源: source=$sourceName, url=${_truncate(url)}', tag: _webBookTag);
  }

  static void searchSourceComplete(String sourceName, int resultCount) {
    Logger.debug('书源搜索完成: source=$sourceName, results=$resultCount', tag: _webBookTag);
  }

  static void searchSourceFailed(String sourceName, Object error) {
    Logger.warning('书源搜索失败: source=$sourceName', tag: _webBookTag, error: error);
  }

  static void searchComplete(int totalResults) {
    Logger.info('搜索完成: totalResults=$totalResults', tag: _webBookTag);
  }

  // Analyzer 相关日志
  static void analyzerSetContent(String type, int length) {
    Logger.debug('设置解析内容: type=$type, length=$length', tag: _analyzerTag);
  }

  static void analyzerParseRule(String mode, String rule) {
    Logger.debug('解析规则: mode=$mode, rule=$rule', tag: _analyzerTag);
  }

  static void analyzerParseResult(String result) {
    Logger.debug('解析结果: $result', tag: _analyzerTag);
  }

  static void analyzerParseError(String rule, Object error) {
    Logger.warning('解析失败: rule=$rule', tag: _analyzerTag, error: error);
  }

  // Database 相关日志
  static void dbQueryStart(String table, String operation) {
    Logger.debug('数据库查询: table=$table, operation=$operation', tag: _databaseTag);
  }

  static void dbQuerySuccess(String table, int count) {
    Logger.debug('查询成功: table=$table, count=$count', tag: _databaseTag);
  }

  static void dbInsertSuccess(String table, String id) {
    Logger.debug('插入成功: table=$table, id=$id', tag: _databaseTag);
  }

  static void dbError(String operation, Object error) {
    Logger.error('数据库操作失败: operation=$operation', tag: _databaseTag, error: error);
  }

  // Network 相关日志（受 DebugFlags.network 控制）
  static void networkRequest(String method, String url) {
    Logger.module('network', '网络请求: $method ${_truncate(url)}', tag: _networkTag);
  }

  static void networkResponse(String url, int statusCode, int contentLength) {
    Logger.module('network', '网络响应: url=${_truncate(url)}, status=$statusCode, length=$contentLength', tag: _networkTag);
  }

  static void networkError(String url, Object error) {
    Logger.error('网络请求失败: url=${_truncate(url)}', tag: _networkTag, error: error);
  }
}
