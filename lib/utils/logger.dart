import 'dart:async';
import 'close_diagnostics.dart';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../ui/settings/log_viewer_page.dart';

enum LogLevel { debug, info, warning, error }

class DebugFlagInfo {
  final String key;
  final String title;
  final String tip;
  final String category;

  const DebugFlagInfo({
    required this.key,
    required this.title,
    required this.tip,
    required this.category,
  });
}

/// 分类调试开关：按模块控制日志输出
///
/// 默认：搜索/阅读器基础日志开启，其它高噪声日志关闭。
/// 只有 LogConfig.isDebugMode=true 时，debug 级日志才会输出。
class DebugFlags {
  static const searchKey = 'search';
  static const bookInfoKey = 'bookInfo';
  static const tocKey = 'toc';
  static const readerKey = 'reader';
  static const pageFlipKey = 'pageFlip';
  static const preloadKey = 'preload';
  static const cacheKey = 'cache';
  static const parserKey = 'parser';
  static const ruleKey = 'rule';
  static const networkKey = 'network';
  static const webHtmlKey = 'webHtml';
  static const contentHtmlKey = 'contentHtml';
  static const rawHtmlKey = 'rawHtml';
  static const webViewKey = 'webView';
  static const loginKey = 'login';
  static const jsKey = 'js';
  static const ttsKey = 'tts';
  static const overlayKey = 'overlay';

  static const List<DebugFlagInfo> options = [
    DebugFlagInfo(
      key: searchKey,
      title: '搜索/发现流程',
      tip: '记录搜索 URL、规则继承、bookList 匹配和前几条解析结果。',
      category: '书源调试',
    ),
    DebugFlagInfo(
      key: bookInfoKey,
      title: '书籍详情',
      tip: '记录详情页请求、BookInfoRule 字段解析、额外变量和详情合并结果。',
      category: '书源调试',
    ),
    DebugFlagInfo(
      key: tocKey,
      title: '目录加载',
      tip: '记录目录请求、分页目录、chapterList 匹配、preUpdateJs 和章节字段解析。',
      category: '书源调试',
    ),
    DebugFlagInfo(
      key: networkKey,
      title: '网络请求',
      tip: '记录 HTTP/WebView 请求方法、请求头、状态码、重定向和重试。',
      category: '书源调试',
    ),
    DebugFlagInfo(
      key: webHtmlKey,
      title: '网页 HTML',
      tip: '保存搜索/发现等网页响应到 debug_web_html，便于对比页面结构。',
      category: '书源调试',
    ),
    DebugFlagInfo(
      key: parserKey,
      title: '正文解析',
      tip: '记录正文规则、下一页、sourceRegex、清洗结果等解析细节。',
      category: '正文调试',
    ),
    DebugFlagInfo(
      key: contentHtmlKey,
      title: '正文 HTML 文件',
      tip: '启用 debug_content_html 目录保存正文原始 HTML 和预览日志。',
      category: '正文调试',
    ),
    DebugFlagInfo(
      key: rawHtmlKey,
      title: '原始 HTML 缓存',
      tip: '记录写入数据库的原始 HTML 缓存，用于重新解析正文。',
      category: '正文调试',
    ),
    DebugFlagInfo(
      key: ruleKey,
      title: '规则引擎',
      tip: '记录 XPath/JsonPath/JSoup/正则链式规则的匹配过程。',
      category: '解析引擎',
    ),
    DebugFlagInfo(
      key: jsKey,
      title: 'JavaScript',
      tip: '记录 @js、bodyJs、startBrowser 等 JS 执行与桥接细节。',
      category: '解析引擎',
    ),
    DebugFlagInfo(
      key: webViewKey,
      title: 'WebView 加载',
      tip: '记录 WebView 加载、webJs 执行、Cookie 同步和页面资源捕获。',
      category: '解析引擎',
    ),
    DebugFlagInfo(
      key: loginKey,
      title: '登录/Cookie',
      tip: '记录 loginCheckJs、Cookie 长度和登录态判定结果。',
      category: '账号调试',
    ),
    DebugFlagInfo(
      key: readerKey,
      title: '阅读器基础',
      tip: '记录阅读器初始化、章节加载、进度恢复和悬浮窗控制。',
      category: '阅读器调试',
    ),
    DebugFlagInfo(
      key: pageFlipKey,
      title: '翻页/动画',
      tip: '记录点击/滚轮翻页、边界页预览、动画启动和滚动提交。',
      category: '阅读器调试',
    ),
    DebugFlagInfo(
      key: preloadKey,
      title: '预加载',
      tip: '记录章节预加载、字数预加载和缓存命中情况。',
      category: '阅读器调试',
    ),
    DebugFlagInfo(
      key: ttsKey,
      title: 'TTS 朗读',
      tip: '记录本地/在线 TTS 合成、播放、缓存和切句状态。',
      category: '阅读器调试',
    ),
    DebugFlagInfo(
      key: overlayKey,
      title: '听书悬浮窗',
      tip: '记录悬浮窗创建、拖动、缩放、消息转发和关闭流程。',
      category: '阅读器调试',
    ),
    DebugFlagInfo(
      key: cacheKey,
      title: '缓存读写',
      tip: '记录正文、漫画图片、目录等缓存读写和清理动作。',
      category: '存储调试',
    ),
  ];

  // ===== 模块开关 =====
  static bool search = true;
  static bool bookInfo = false;
  static bool toc = false;
  static bool reader = true;
  static bool pageFlip = false;
  static bool preload = false;
  static bool cache = false;
  static bool parser = false;
  static bool network = false;
  static bool rule = false;
  static bool js = false;
  static bool rawHtml = false;
  static bool webView = false;
  static bool webHtml = false;
  static bool contentHtml = false;
  static bool login = false;
  static bool tts = false;
  static bool overlay = false;

  /// 全部开启（调试模式自动调用）
  static void enableAll() {
    for (final option in options) {
      setValue(option.key, true);
    }
  }

  /// 恢复默认
  static void resetDefaults() {
    search = true;
    bookInfo = false;
    toc = false;
    reader = true;
    pageFlip = false;
    preload = false;
    cache = false;
    parser = false;
    network = false;
    rule = false;
    js = false;
    rawHtml = false;
    webView = false;
    webHtml = false;
    contentHtml = false;
    login = false;
    tts = false;
    overlay = false;
  }

  static Map<String, bool> values() {
    return {
      searchKey: search,
      bookInfoKey: bookInfo,
      tocKey: toc,
      readerKey: reader,
      pageFlipKey: pageFlip,
      preloadKey: preload,
      cacheKey: cache,
      parserKey: parser,
      networkKey: network,
      ruleKey: rule,
      jsKey: js,
      rawHtmlKey: rawHtml,
      webViewKey: webView,
      webHtmlKey: webHtml,
      contentHtmlKey: contentHtml,
      loginKey: login,
      ttsKey: tts,
      overlayKey: overlay,
    };
  }

  static bool valueOf(String module) {
    return values()[module] ?? true;
  }

  static void setValue(String module, bool enabled) {
    switch (module) {
      case searchKey:
        search = enabled;
        break;
      case bookInfoKey:
        bookInfo = enabled;
        break;
      case tocKey:
        toc = enabled;
        break;
      case readerKey:
        reader = enabled;
        break;
      case pageFlipKey:
        pageFlip = enabled;
        break;
      case preloadKey:
        preload = enabled;
        break;
      case cacheKey:
        cache = enabled;
        break;
      case parserKey:
        parser = enabled;
        break;
      case networkKey:
        network = enabled;
        break;
      case ruleKey:
        rule = enabled;
        break;
      case jsKey:
        js = enabled;
        break;
      case rawHtmlKey:
        rawHtml = enabled;
        break;
      case webViewKey:
        webView = enabled;
        break;
      case webHtmlKey:
        webHtml = enabled;
        break;
      case contentHtmlKey:
        contentHtml = enabled;
        break;
      case loginKey:
        login = enabled;
        break;
      case ttsKey:
        tts = enabled;
        break;
      case overlayKey:
        overlay = enabled;
        break;
    }
  }

  /// 是否允许指定模块输出
  static bool isEnabled(String module) {
    switch (module) {
      case searchKey:
        return search;
      case bookInfoKey:
        return bookInfo;
      case tocKey:
        return toc;
      case readerKey:
        return reader;
      case pageFlipKey:
        return pageFlip;
      case preloadKey:
        return preload;
      case cacheKey:
        return cache;
      case parserKey:
        return parser;
      case networkKey:
        return network;
      case ruleKey:
        return rule;
      case jsKey:
        return js;
      case rawHtmlKey:
        return rawHtml;
      case webViewKey:
        return webView;
      case webHtmlKey:
        return webHtml;
      case contentHtmlKey:
        return contentHtml;
      case loginKey:
        return login;
      case ttsKey:
        return tts;
      case overlayKey:
        return overlay;
      default:
        return true; // 未知模块默认放行，避免隐藏未分类问题日志
    }
  }
}

/// 全局日志配置，支持调试模式开关
class LogConfig {
  static bool isDebugMode = false;
  static const _prefKey = 'debug_mode';
  static const _debugFlagPrefix = 'debug_flag_';

  /// 初始化（在 main.dart 中调用）
  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    await Logger.initPersistentFileLog();
    isDebugMode = prefs.getBool(_prefKey) ?? false;
    for (final option in DebugFlags.options) {
      final value = prefs.getBool('$_debugFlagPrefix${option.key}');
      if (value != null) {
        DebugFlags.setValue(option.key, value);
      }
    }
    _applyLevel();
  }

  /// 切换调试模式
  static Future<void> setDebugMode(bool enabled) async {
    isDebugMode = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, enabled);
    _applyLevel();
  }

  static Future<void> setDebugFlag(String module, bool enabled) async {
    DebugFlags.setValue(module, enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_debugFlagPrefix$module', enabled);
  }

  static Future<void> resetDebugFlags() async {
    DebugFlags.resetDefaults();
    final prefs = await SharedPreferences.getInstance();
    for (final option in DebugFlags.options) {
      await prefs.setBool(
        '$_debugFlagPrefix${option.key}',
        DebugFlags.valueOf(option.key),
      );
    }
  }

  static bool isDebugEnabled(String module) {
    return isDebugMode && DebugFlags.isEnabled(module);
  }

  static void _applyLevel() {
    Logger.setLevel(isDebugMode ? LogLevel.debug : LogLevel.info);
    // DebugFlags 独立于总开关：总开关决定 debug 级别是否输出，
    // 细分开关决定哪些模块可以输出。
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
  static const int _maxPersistentLogBytes = 2 * 1024 * 1024;
  static File? _persistentLogFile;
  static Future<void> _fileWriteQueue = Future<void>.value();
  static int _persistentPending = 0;
  static int _persistentFailures = 0;

  /// Observe the captured tail without adding a shutdown wait or draining new writes.
  static void observePendingWritesForClose() {
    if (!CloseDiagnostics.enabled) return;
    final span = CloseDiagnostics.start(
      'logger_drain',
      fields: {
        'pending': _persistentPending,
        'mode': 'observe_captured_tail_only',
        'shutdownWaitAdded': false,
      },
    );
    final failures = _persistentFailures;
    unawaited(
      _fileWriteQueue.then<void>((_) {
        span.finish(
          result: _persistentFailures == failures ? 'tail_completed' : 'failed',
          fields: {
            'remaining': _persistentPending,
            'writeFailures': _persistentFailures,
            'allFutureLogsDrained': false,
          },
        );
      }),
    );
  }

  static bool _persistentLogInitialized = false;
  static int _persistentLogBytes = 0;

  static void setLevel(LogLevel level) {
    _level = level;
  }

  static void debug(
    String message, {
    String tag = _defaultTag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (_level.index <= LogLevel.debug.index) {
      _log(LogLevel.debug, tag, message, error, stackTrace);
    }
  }

  static void info(
    String message, {
    String tag = _defaultTag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (_level.index <= LogLevel.info.index) {
      _log(LogLevel.info, tag, message, error, stackTrace);
    }
  }

  static void warning(
    String message, {
    String tag = _defaultTag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (_level.index <= LogLevel.warning.index) {
      _log(LogLevel.warning, tag, message, error, stackTrace);
    }
  }

  static void error(
    String message, {
    String tag = _defaultTag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (_level.index <= LogLevel.error.index) {
      _log(LogLevel.error, tag, message, error, stackTrace);
    }
  }

  /// 模块级 debug 日志：仅当 DebugFlags 对应模块开启时输出
  ///
  /// 用法：`Logger.module('search', '搜索开始', tag: 'Search')`
  static void module(
    String moduleName,
    String message, {
    String tag = _defaultTag,
  }) {
    if (!DebugFlags.isEnabled(moduleName)) return;
    if (_level.index <= LogLevel.debug.index) {
      _log(LogLevel.debug, tag, message, null, null);
    }
  }

  static void _log(
    LogLevel level,
    String tag,
    String message,
    Object? error,
    StackTrace? stackTrace,
  ) {
    // 日志去重：相同日志在时间窗口内只输出一次
    final dedupeKey = '$tag:$message';
    final now = DateTime.now().millisecondsSinceEpoch;
    final windowMs = level == LogLevel.debug
        ? _debugDedupeWindowMs
        : _dedupeWindowMs;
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
    // ignore: avoid_print
    print(logMessage);

    // 输出到 LogBuffer（用于 UI 显示）
    LogBuffer.add(logMessage);
    _persistLog(logMessage);

    // 同时输出到 developer log
    developer.log(
      message,
      name: tag,
      level: _levelToNumber(level),
      error: error,
      stackTrace: stackTrace,
    );
  }

  /// Keeps an on-disk trail for diagnostics after an unexpected process exit.
  ///
  /// The active file is capped at 2 MiB. One previous generation is retained,
  /// so runtime diagnostics cannot grow without limit.
  static Future<void> initPersistentFileLog() async {
    if (_persistentLogInitialized) return;
    _persistentLogInitialized = true;
    try {
      final directory = Directory(
        '${Directory.current.path}${Platform.pathSeparator}logs',
      );
      await directory.create(recursive: true);
      final file = File(
        '${directory.path}${Platform.pathSeparator}legado-runtime.log',
      );
      final archive = File(
        '${directory.path}${Platform.pathSeparator}legado-runtime.previous.log',
      );
      final header = _runtimeSessionHeader('runtime session');
      await _rotatePersistentLogFileIfNeeded(
        currentFile: file,
        archiveFile: archive,
        incomingBytes: utf8.encode(header).length,
        maxBytes: _maxPersistentLogBytes,
      );
      _persistentLogFile = file;
      _persistentLogBytes = await file.exists() ? await file.length() : 0;
      await file.writeAsString(header, mode: FileMode.append, flush: true);
      _persistentLogBytes += utf8.encode(header).length;
    } catch (error, stackTrace) {
      developer.log(
        'init persistent log failed: $error',
        name: _defaultTag,
        level: 900,
        stackTrace: stackTrace,
      );
    }
  }

  static void _persistLog(String message) {
    final file = _persistentLogFile;
    if (file == null) return;
    _persistentPending++;
    _fileWriteQueue = _fileWriteQueue.then<void>((_) async {
      try {
        final payload = '$message\n';
        final payloadBytes = utf8.encode(payload).length;
        if (_persistentLogBytes + payloadBytes > _maxPersistentLogBytes) {
          final archive = File(
            '${file.parent.path}${Platform.pathSeparator}legado-runtime.previous.log',
          );
          final rotated = await _rotatePersistentLogFileIfNeeded(
            currentFile: file,
            archiveFile: archive,
            incomingBytes: payloadBytes,
            maxBytes: _maxPersistentLogBytes,
          );
          if (rotated) {
            final header = _runtimeSessionHeader('runtime log rollover');
            await file.writeAsString(
              header,
              mode: FileMode.append,
              flush: true,
            );
            _persistentLogBytes = utf8.encode(header).length;
          }
        }

        await file.writeAsString(payload, mode: FileMode.append, flush: true);
        _persistentLogBytes += payloadBytes;
      } catch (error, stackTrace) {
        _persistentFailures++;
        developer.log(
          'write persistent log failed: $error',
          name: _defaultTag,
          level: 900,
          stackTrace: stackTrace,
        );
      } finally {
        _persistentPending--;
      }
    });
  }

  static String _runtimeSessionHeader(String label) =>
      '\n===== ${DateTime.now().toIso8601String()} $label =====\n';

  @visibleForTesting
  static Future<bool> rotatePersistentLogFileForTesting({
    required File currentFile,
    required File archiveFile,
    required int incomingBytes,
    required int maxBytes,
  }) => _rotatePersistentLogFileIfNeeded(
    currentFile: currentFile,
    archiveFile: archiveFile,
    incomingBytes: incomingBytes,
    maxBytes: maxBytes,
  );

  static Future<bool> _rotatePersistentLogFileIfNeeded({
    required File currentFile,
    required File archiveFile,
    required int incomingBytes,
    required int maxBytes,
  }) async {
    if (maxBytes <= 0 || incomingBytes < 0 || !await currentFile.exists()) {
      return false;
    }
    final currentBytes = await currentFile.length();
    if (currentBytes + incomingBytes < maxBytes) return false;

    if (await archiveFile.exists()) {
      await archiveFile.delete();
    }
    await currentFile.rename(archiveFile.path);
    return true;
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

  BatchLogger(this._tag, {this._headCount = 3, this._tailCount = 3});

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

  static String _truncate(String text) {
    if (text.length <= _maxLogLength) return text;
    return '${text.substring(0, _maxLogLength)}... (共${text.length}字符)';
  }

  // 通用日志方法
  static void debug(
    String message, {
    String tag = 'Legado',
    String? module,
    Object? error,
    StackTrace? stackTrace,
  }) {
    final debugModule = module ?? _inferModule(message, tag);
    if (debugModule != null && !DebugFlags.isEnabled(debugModule)) return;
    Logger.debug(message, tag: tag, error: error, stackTrace: stackTrace);
  }

  /// 带去重的 debug 日志，相同日志在 intervalMs 毫秒内只输出一次
  static void debugOnce(
    String message, {
    String tag = 'Legado',
    String? module,
    int intervalMs = 2000,
  }) {
    final debugModule = module ?? _inferModule(message, tag);
    if (debugModule != null && !DebugFlags.isEnabled(debugModule)) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final key = '$tag:$message';
    if (_lastLogTime.containsKey(key) &&
        now - _lastLogTime[key]! < intervalMs) {
      return;
    }
    _lastLogTime[key] = now;
    debug(message, tag: tag, module: debugModule);
    // 定期清理旧记录
    if (_lastLogTime.length > 50) {
      _lastLogTime.removeWhere((_, time) => now - time > intervalMs * 10);
    }
  }

  static void info(
    String message, {
    String tag = 'Legado',
    Object? error,
    StackTrace? stackTrace,
  }) {
    Logger.info(message, tag: tag, error: error, stackTrace: stackTrace);
  }

  static void warning(
    String message, {
    String tag = 'Legado',
    Object? error,
    StackTrace? stackTrace,
  }) {
    Logger.warning(message, tag: tag, error: error, stackTrace: stackTrace);
  }

  static void error(
    String message, {
    String tag = 'Legado',
    Object? error,
    StackTrace? stackTrace,
  }) {
    Logger.error(message, tag: tag, error: error, stackTrace: stackTrace);
  }

  static String? _inferModule(String message, String tag) {
    final lowerTag = tag.toLowerCase();
    if (lowerTag.startsWith('search') || message.contains('[搜索]')) {
      return DebugFlags.searchKey;
    }
    if (lowerTag == 'bookinfo' ||
        message.contains('[BookInfo]') ||
        message.contains('BookInfoRule')) {
      return DebugFlags.bookInfoKey;
    }
    if (message.contains('[目录]') ||
        message.contains('[TOC]') ||
        message.contains('[ChapterProvider]') ||
        message.contains('[ChapterListPage]')) {
      return DebugFlags.tocKey;
    }
    if (message.contains('[WebView]')) {
      return DebugFlags.webViewKey;
    }
    if (lowerTag == 'network' || message.contains('[HTTP]')) {
      return DebugFlags.networkKey;
    }
    if (lowerTag == 'parser' || message.contains('[ContentDebug]')) {
      return DebugFlags.parserKey;
    }
    if (lowerTag == 'analyzer' ||
        message.contains('[JSONPath]') ||
        message.contains('[JSoup]')) {
      return DebugFlags.ruleKey;
    }
    if (lowerTag == 'js' ||
        message.contains('[JS]') ||
        message.contains('bodyJs')) {
      return DebugFlags.jsKey;
    }
    if (message.contains('[登录]')) return DebugFlags.loginKey;
    if (message.contains('[TTS]')) return DebugFlags.ttsKey;
    if (message.contains('[预加载]') || message.contains('[字数预加载]')) {
      return DebugFlags.preloadKey;
    }
    if (message.contains('[动画]') ||
        message.contains('[滚动]') ||
        message.contains('[翻页]')) {
      return DebugFlags.pageFlipKey;
    }
    if (message.contains('[悬浮窗]')) return DebugFlags.overlayKey;
    if (message.contains('[Reader]') || message.contains('[Restore]')) {
      return DebugFlags.readerKey;
    }
    if (message.contains('[目录缓存]') || message.contains('[Cache]')) {
      return DebugFlags.cacheKey;
    }
    return null;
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
    Logger.module(
      DebugFlags.bookInfoKey,
      '开始解析书籍信息: rule=$ruleName',
      tag: _bookInfoTag,
    );
  }

  static void bookInfoFieldParsed(String fieldName, String value) {
    Logger.module(
      DebugFlags.bookInfoKey,
      '解析字段: $fieldName=$value',
      tag: _bookInfoTag,
    );
  }

  static void bookInfoFieldEmpty(String fieldName) {
    Logger.warning('字段为空: $fieldName', tag: _bookInfoTag);
  }

  static void bookInfoParseSuccess(String bookName) {
    Logger.info('解析书籍信息成功: name=$bookName', tag: _bookInfoTag);
  }

  static void bookInfoParseFailed(Object error, StackTrace stackTrace) {
    Logger.error(
      '解析书籍信息失败',
      tag: _bookInfoTag,
      error: error,
      stackTrace: stackTrace,
    );
  }

  static void bookInfoFallbackToSearchBook(String bookName) {
    Logger.info('使用搜索结果作为书籍信息: name=$bookName', tag: _bookInfoTag);
  }

  // WebBook 相关日志
  static void searchStart(String keyword, int sourceCount) {
    Logger.info(
      '开始搜索: keyword=$keyword, sources=$sourceCount',
      tag: _webBookTag,
    );
  }

  static void searchSourceStart(String sourceName, String url) {
    Logger.module(
      DebugFlags.searchKey,
      '搜索书源: source=$sourceName, url=${_truncate(url)}',
      tag: _webBookTag,
    );
  }

  static void searchSourceComplete(String sourceName, int resultCount) {
    Logger.module(
      DebugFlags.searchKey,
      '书源搜索完成: source=$sourceName, results=$resultCount',
      tag: _webBookTag,
    );
  }

  static void searchSourceFailed(String sourceName, Object error) {
    Logger.warning(
      '书源搜索失败: source=$sourceName',
      tag: _webBookTag,
      error: error,
    );
  }

  static void searchComplete(int totalResults) {
    Logger.info('搜索完成: totalResults=$totalResults', tag: _webBookTag);
  }

  // Analyzer 相关日志
  static void analyzerSetContent(String type, int length) {
    Logger.module(
      DebugFlags.ruleKey,
      '设置解析内容: type=$type, length=$length',
      tag: _analyzerTag,
    );
  }

  static void analyzerParseRule(String mode, String rule) {
    Logger.module(
      DebugFlags.ruleKey,
      '解析规则: mode=$mode, rule=$rule',
      tag: _analyzerTag,
    );
  }

  static void analyzerParseResult(String result) {
    Logger.module(DebugFlags.ruleKey, '解析结果: $result', tag: _analyzerTag);
  }

  static void analyzerParseError(String rule, Object error) {
    Logger.warning('解析失败: rule=$rule', tag: _analyzerTag, error: error);
  }

  // Database 相关日志
  static void dbQueryStart(String table, String operation) {
    Logger.module(
      DebugFlags.cacheKey,
      '数据库查询: table=$table, operation=$operation',
      tag: _databaseTag,
    );
  }

  static void dbQuerySuccess(String table, int count) {
    Logger.module(
      DebugFlags.cacheKey,
      '查询成功: table=$table, count=$count',
      tag: _databaseTag,
    );
  }

  static void dbInsertSuccess(String table, String id) {
    Logger.module(
      DebugFlags.cacheKey,
      '插入成功: table=$table, id=$id',
      tag: _databaseTag,
    );
  }

  static void dbError(String operation, Object error) {
    Logger.error(
      '数据库操作失败: operation=$operation',
      tag: _databaseTag,
      error: error,
    );
  }

  // Network 相关日志（受 DebugFlags.network 控制）
  static void networkRequest(String method, String url) {
    Logger.module(
      'network',
      '网络请求: $method ${_truncate(url)}',
      tag: _networkTag,
    );
  }

  static void networkResponse(String url, int statusCode, int contentLength) {
    Logger.module(
      'network',
      '网络响应: url=${_truncate(url)}, status=$statusCode, length=$contentLength',
      tag: _networkTag,
    );
  }

  static void networkError(String url, Object error) {
    Logger.error(
      '网络请求失败: url=${_truncate(url)}',
      tag: _networkTag,
      error: error,
    );
  }
}
