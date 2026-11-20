import 'dart:convert';
import 'package:flutter_js/flutter_js.dart';
import 'js_extensions.dart';
import 'js_codec_bridge.dart';
import 'js_symmetric_bridge.dart';
import '../utils/logger.dart';
import '../utils/source_cookie_store.dart';

class JsHttpRequest {
  final String method;
  final String url;
  final String? body;
  final Map<String, dynamic>? headers;

  const JsHttpRequest({
    required this.method,
    required this.url,
    this.body,
    this.headers,
  });

  factory JsHttpRequest.fromMessage(dynamic args) {
    final decoded = args is Map
        ? args
        : args is String
        ? json.decode(args)
        : json.decode(args.toString());
    if (decoded is Map) {
      final method = (decoded['method']?.toString() ?? 'GET').toUpperCase();
      final headers = decoded['headers'] is Map
          ? Map<String, dynamic>.from(decoded['headers'] as Map)
          : null;
      return JsHttpRequest(
        method: method == 'POST' ? 'POST' : 'GET',
        url: decoded['url']?.toString() ?? '',
        body: decoded['body']?.toString(),
        headers: headers,
      );
    }
    if (decoded is List && decoded.isNotEmpty) {
      return JsHttpRequest(method: 'GET', url: decoded.first.toString());
    }
    return const JsHttpRequest(method: 'GET', url: '');
  }
}

class JsRuntime {
  static bool _enableFetchPolyfill = true;
  static bool _enablePooling = true;
  late final JavascriptRuntime _runtime;
  final Map<String, dynamic> _globalVars = {};
  bool _initialized = false;

  JsRuntime() {
    _runtime = getJavascriptRuntime(xhr: _enableFetchPolyfill);
  }

  /// Test processes do not provide a safe top-level HTTP client for flutter_js.
  static void configureForTesting({
    required bool enableFetchPolyfill,
    bool enablePooling = false,
  }) {
    _enableFetchPolyfill = enableFetchPolyfill;
    _enablePooling = enablePooling;
    if (!enablePooling) {
      for (final runtime in _pool) {
        runtime.dispose();
      }
      _pool.clear();
    }
  }

  void init() {
    if (_initialized) return;
    _registerExtensions();
    _initialized = true;
  }

  void _registerExtensions() {
    JsExtensions.register(this);
    _runtime.onMessage(JsCodecBridge.channel, JsCodecBridge.handle);
    evaluate(JsCodecBridge.script);
    _runtime.onMessage(JsSymmetricBridge.channel, JsSymmetricBridge.handle);
    evaluate(JsSymmetricBridge.script);
  }

  dynamic evaluate(String code) {
    try {
      final result = _runtime.evaluate(code);
      if (result.stringResult.contains('ReferenceError') ||
          result.stringResult.contains('SyntaxError') ||
          result.stringResult.contains('TypeError')) {
        Logger.module(
          'js',
          '执行异常: ${result.stringResult.length > 100 ? '${result.stringResult.substring(0, 100)}...' : result.stringResult}',
          tag: 'Js',
        );
      }
      return result.stringResult;
    } catch (e) {
      Logger.warning('JS执行错误: 代码长度=${code.length}', tag: 'Js', error: e);
      return null;
    }
  }

  dynamic evaluateWithContext(
    String code, {
    Map<String, dynamic> globals = const {},
    String Function(String url)? onAjax,
    String Function(JsHttpRequest request)? onHttp,
    Map<String, String Function(dynamic args)> messageHandlers = const {},
    String? prelude,
  }) {
    final channelName =
        'JavaAjax_${DateTime.now().microsecondsSinceEpoch}_${identityHashCode(this)}';
    final registeredChannels = <String>[];
    try {
      for (final entry in globals.entries) {
        setGlobal(entry.key, entry.value);
      }

      final effectiveMessageHandlers = {
        'cookie': _handleCookieMessage,
        ...messageHandlers,
      };

      if (effectiveMessageHandlers.isNotEmpty) {
        final channelMap = <String, String>{};
        for (final entry in effectiveMessageHandlers.entries) {
          final name =
              'JavaBridge_${entry.key}_${DateTime.now().microsecondsSinceEpoch}_${identityHashCode(this)}';
          registeredChannels.add(name);
          channelMap[entry.key] = name;
          _runtime.onMessage(name, entry.value);
        }
        evaluate('var __dartChannels = ${json.encode(channelMap)};');
      }

      final httpHandler =
          onHttp ??
          (onAjax == null
              ? null
              : (JsHttpRequest request) => onAjax(request.url));

      if (httpHandler != null) {
        registeredChannels.add(channelName);
        _runtime.onMessage(channelName, (args) {
          try {
            return httpHandler(JsHttpRequest.fromMessage(args));
          } catch (e) {
            Logger.warning('JS ajax 回调失败', tag: 'Js', error: e);
            return '';
          }
        });
        final escapedChannel = json.encode(channelName);
        evaluate('''
          if (typeof java === "undefined" || java === null) { var java = {}; }
          function __javaHttp(method, url, body, headers) {
            return sendMessage($escapedChannel, JSON.stringify({
              method: String(method || 'GET').toUpperCase(),
              url: String(url || ''),
              body: body === undefined || body === null ? null : String(body),
              headers: headers || null
            })) || "";
          }
          java.ajax = function(input) {
            if (input && typeof input === 'object') {
              return __javaHttp(
                input.method || input.type || 'GET',
                input.url || input.href || '',
                input.body !== undefined ? input.body : input.data,
                input.headers || input.header
              );
            }
            return __javaHttp('GET', input, null, null);
          };
          java.get = function(url, headers) {
            return __javaHttp('GET', url, null, headers);
          };
          java.post = function(url, body, headers) {
            return __javaHttp('POST', url, body, headers);
          };
          java.ajaxAll = function(urls) {
            var result = [];
            if (!urls) return result;
            if (Array.isArray(urls)) {
              for (var i = 0; i < urls.length; i++) result.push(java.ajax(urls[i]));
              return result;
            }
            if (typeof urls === 'object') {
              for (var key in urls) {
                if (Object.prototype.hasOwnProperty.call(urls, key)) {
                  result.push(java.ajax(urls[key]));
                }
              }
              return result;
            }
            return [java.ajax(urls)];
          };
        ''');
      }

      if (prelude != null && prelude.trim().isNotEmpty) {
        evaluate(prelude);
      }

      return evaluate(code);
    } finally {
      final registered = JavascriptRuntime
          .channelFunctionsRegistered[_runtime.getEngineInstanceId()];
      for (final channel in registeredChannels) {
        registered?.remove(channel);
      }
      clearGlobals();
    }
  }

  dynamic evaluateWithMessageHandlers(
    String code,
    Map<String, String Function(dynamic args)> messageHandlers,
  ) {
    final registeredChannels = <String>[];
    try {
      if (messageHandlers.isNotEmpty) {
        final channelMap = <String, String>{};
        for (final entry in messageHandlers.entries) {
          final name =
              'JavaBridge_${entry.key}_${DateTime.now().microsecondsSinceEpoch}_${identityHashCode(this)}';
          registeredChannels.add(name);
          channelMap[entry.key] = name;
          _runtime.onMessage(name, entry.value);
        }
        evaluate('var __dartChannels = ${json.encode(channelMap)};');
      }
      return evaluate(code);
    } finally {
      final registered = JavascriptRuntime
          .channelFunctionsRegistered[_runtime.getEngineInstanceId()];
      for (final channel in registeredChannels) {
        registered?.remove(channel);
      }
    }
  }

  void setGlobal(String name, dynamic value) {
    _globalVars[name] = value;
    // 对于字符串，直接设置，不进行 JSON 编码
    if (value is String) {
      // 使用 JSON 编码确保字符串中的特殊字符被正确处理
      final escapedValue = value
          .replaceAll('\\', '\\\\')
          .replaceAll("'", "\\'")
          .replaceAll('\n', '\\n')
          .replaceAll('\r', '\\r')
          .replaceAll('\t', '\\t');
      evaluate("var $name = '$escapedValue';");
    } else {
      final jsonValue = json.encode(value);
      evaluate('var $name = $jsonValue;');
    }
  }

  dynamic getGlobal(String name) {
    return _globalVars[name];
  }

  /// 清除所有用户注入的全局变量（复用时调用）
  void clearGlobals() {
    for (final key in _globalVars.keys) {
      evaluate(
        'if (typeof $key !== "undefined") { try { delete $key; } catch(e) {} }',
      );
    }
    _globalVars.clear();
  }

  void dispose() {
    _runtime.dispose();
  }

  static String _handleCookieMessage(dynamic args) {
    try {
      final decoded = args is Map
          ? args
          : args is String
          ? json.decode(args)
          : json.decode(args.toString());
      if (decoded is! Map) return '';
      final action = decoded['action']?.toString() ?? 'get';
      final url = decoded['url']?.toString() ?? '';
      final key = decoded['key']?.toString();
      if (action == 'put') {
        SourceCookieStore.putCookie(
          url,
          key ?? '',
          decoded['value']?.toString() ?? '',
        );
        return '';
      }
      return SourceCookieStore.getCookie(url, key);
    } catch (e) {
      Logger.warning('JS cookie bridge failed', tag: 'Js', error: e);
      return '';
    }
  }

  // === 对象池 ===
  static final List<JsRuntime> _pool = [];
  static const int _maxPoolSize = 4;

  /// 从池中获取一个已初始化的 JsRuntime
  static JsRuntime acquire() {
    if (_enablePooling && _pool.isNotEmpty) {
      final runtime = _pool.removeLast();
      runtime.clearGlobals();
      return runtime;
    }
    final runtime = JsRuntime()..init();
    return runtime;
  }

  /// 归还 JsRuntime 到池中
  static void release(JsRuntime runtime) {
    if (_enablePooling && _pool.length < _maxPoolSize) {
      runtime.clearGlobals();
      _pool.add(runtime);
    } else {
      runtime.dispose();
    }
  }

  /// 预热对象池（应用启动时调用）
  static void warmUp({int count = 2}) {
    for (var i = 0; i < count && i < _maxPoolSize; i++) {
      _pool.add(JsRuntime()..init());
    }
  }
}
