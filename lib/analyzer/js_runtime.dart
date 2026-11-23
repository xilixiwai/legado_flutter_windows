import 'dart:convert';
import 'dart:collection';
import 'package:flutter_js/flutter_js.dart';
import 'js_extensions.dart';
import 'js_codec_bridge.dart';
import 'js_symmetric_bridge.dart';
import '../utils/logger.dart';
import '../utils/source_cookie_store.dart';
import 'source_js_binding.dart';
import 'js_http_response.dart';

class SourceJsLibraryException implements Exception {
  final String sourceKey;
  final int scriptIndex;
  final String detail;

  const SourceJsLibraryException(this.sourceKey, this.scriptIndex, this.detail);

  @override
  String toString() =>
      'SourceJsLibraryException(source=$sourceKey, script=$scriptIndex): $detail';
}

class JsHttpRequest {
  final String method;
  final String url;
  final String? body;
  final Map<String, dynamic>? headers;
  final String responseKind;
  final bool followRedirects;
  final int? callTimeout;
  final bool batch;

  const JsHttpRequest({
    required this.method,
    required this.url,
    this.body,
    this.headers,
    this.responseKind = 'text',
    this.followRedirects = true,
    this.callTimeout,
    this.batch = false,
  });

  String get cacheKey => json.encode([
    method,
    url,
    body,
    headers,
    responseKind,
    followRedirects,
    callTimeout,
  ]);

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
        method: const ['GET', 'POST', 'HEAD'].contains(method) ? method : 'GET',
        url: decoded['url']?.toString() ?? '',
        body: decoded['body']?.toString(),
        headers: headers,
        responseKind: decoded['responseKind']?.toString() ?? 'text',
        followRedirects: decoded['followRedirects'] != false,
        callTimeout: int.tryParse('${decoded['callTimeout']}'),
        batch: decoded['batch'] == true,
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
  final PreparedJsLibrary? _library;
  bool _initialized = false;
  bool _disposed = false;
  bool _libraryReady = false;
  bool _libraryInvalidated = false;
  bool _libraryLeased = false;
  bool _nestedLibraryRealm = false;

  JsRuntime() : _library = null {
    _runtime = getJavascriptRuntime(xhr: _enableFetchPolyfill);
  }

  JsRuntime._forLibrary(this._library) {
    // This public engine constructor avoids flutter_js's fetch polyfill and
    // its hidden asynchronous client. Source HTTP uses our explicit bridges.
    // The bundled Windows bridge ignores the public timeout argument. Like
    // existing rule execution, this is not a hard CPU/memory sandbox; do not
    // advertise a timeout until a compatible native interrupt is available.
    _runtime = QuickJsRuntime2();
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
    if (_library != null) {
      checkedEvaluate(_libraryRealmPrelude);
    }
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
    if (_disposed) throw StateError('JS runtime has been disposed');
    if (_library != null) return checkedEvaluate(code);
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

  /// Library initialization must distinguish successful undefined completion
  /// from an engine exception; string matching cannot make that distinction.
  String checkedEvaluate(String code) {
    if (_disposed) throw StateError('JS runtime has been disposed');
    final result = _runtime.evaluate(code);
    if (result.isError) {
      _libraryInvalidated = _library != null;
      throw StateError(result.stringResult);
    }
    return result.stringResult;
  }

  void _ensureLibraryReady() {
    final library = _library;
    if (library == null || _libraryReady) return;
    final key = _libraryKey(library);
    if (!_initializingLibraryKeys.add(key)) {
      throw SourceJsLibraryException(
        library.sourceKey,
        -1,
        'Recursive library initialization',
      );
    }
    var index = -1;
    try {
      checkedEvaluate('__legadoLibraryRealm.beginLibrary();');
      for (index = 0; index < library.scripts.length; index++) {
        checkedEvaluate(library.scripts[index]);
      }
      checkedEvaluate('__legadoLibraryRealm.finishLibrary();');
      _libraryReady = true;
    } catch (error) {
      _libraryInvalidated = true;
      throw SourceJsLibraryException(library.sourceKey, index, '$error');
    } finally {
      _initializingLibraryKeys.remove(key);
    }
  }

  dynamic _evaluateCall(String code) {
    if (_library == null) return evaluate(code);
    // Direct eval retains the script's completion value while var/let/const
    // declarations belong to this invocation rather than the cached realm.
    return checkedEvaluate(
      '(function(){ return eval(${json.encode(code)}); }).call(globalThis)',
    );
  }

  dynamic evaluateWithContext(
    String code, {
    Map<String, dynamic> globals = const {},
    String Function(String url)? onAjax,
    String Function(JsHttpRequest request)? onHttp,
    JsHttpResponse? Function(JsHttpRequest request)? onHttpResponse,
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

      if (httpHandler != null || onHttpResponse != null) {
        registeredChannels.add(channelName);
        _runtime.onMessage(channelName, (args) {
          try {
            final request = JsHttpRequest.fromMessage(args);
            if (onHttpResponse != null) {
              final response = onHttpResponse(request);
              return json.encode(
                response == null
                    ? {'state': 'pending'}
                    : {'state': 'ready', 'response': response.toJson()},
              );
            }
            return httpHandler!(request);
          } catch (e) {
            Logger.warning('JS ajax 回调失败', tag: 'Js', error: e);
            return onHttpResponse == null
                ? ''
                : json.encode({'state': 'error', 'message': '$e'});
          }
        });
        final escapedChannel = json.encode(channelName);
        evaluate('''
          if (typeof java === "undefined" || java === null) { var java = {}; }
          var __legadoHttpWaiting = false;
          var __legadoHttpPending = {};
          function __javaHttp(method, url, body, headers, options) {
            options = options || {};
            var raw = sendMessage($escapedChannel, JSON.stringify({
              method: String(method || 'GET').toUpperCase(),
              url: String(url || ''),
              body: body === undefined || body === null ? null : String(body),
              headers: headers || null,
              responseKind: options.responseKind || 'text',
              followRedirects: options.followRedirects !== false,
              callTimeout: options.callTimeout == null ? null : Number(options.callTimeout),
              batch: options.batch === true
            })) || "";
            if (${onHttpResponse != null}) {
              var message = JSON.parse(raw);
              if (message.state === 'pending') {
                __legadoHttpWaiting = true;
                throw __legadoHttpPending;
              }
              if (message.state !== 'ready') throw new Error(message.message || 'HTTP request failed');
              var response = message.response;
              if (options.responseKind === 'jsoup' && response.statusCode >= 400) {
                throw new Error('HTTP status ' + response.statusCode + ': ' + response.url);
              }
              return options.responseKind && options.responseKind !== 'text'
                ? __legadoHttpResponse(response, options.responseKind)
                : response.body;
            }
            return raw;
          }
          java.ajax = function(input, timeout) {
            if (input && typeof input === 'object') {
              return __javaHttp(
                input.method || input.type || 'GET',
                input.url || input.href || '',
                input.body !== undefined ? input.body : input.data,
                input.headers || input.header,
                {callTimeout: timeout}
              );
            }
            return __javaHttp('GET', input, null, null, {callTimeout: timeout});
          };
          java.get = function(url, headers, timeout) {
            return __javaHttp('GET', url, null, headers, {
              responseKind: 'jsoup', followRedirects: false, callTimeout: timeout
            });
          };
          java.post = function(url, body, headers, timeout) {
            return __javaHttp('POST', url, body, headers, {
              responseKind: 'jsoup', followRedirects: false, callTimeout: timeout
            });
          };
          java.head = function(url, headers, timeout) {
            return __javaHttp('HEAD', url, null, headers, {
              responseKind: 'jsoup', followRedirects: false, callTimeout: timeout
            });
          };
          java.connect = function(url, headers, timeout) {
            if (typeof headers === 'string') {
              try { headers = JSON.parse(headers); } catch (_) { headers = null; }
            }
            return __javaHttp('GET', url, null, headers, {
              responseKind: 'str', callTimeout: timeout
            });
          };
          java.ajaxAll = function(urls) {
            if (__legadoHttpWaiting) throw __legadoHttpPending;
            var result = [];
            if (!urls) return result;
            var values = Array.isArray(urls) ? urls : typeof urls === 'object'
              ? Object.keys(urls).map(function(k) { return urls[k]; }) : [urls];
            if (values.length > 64) throw new Error('ajaxAll supports at most 64 requests per batch');
            var waiting = false;
            for (var i = 0; i < values.length; i++) {
              try {
                result.push(__javaHttp('GET', values[i], null, null, {
                  responseKind: 'str', batch: true
                }));
              } catch (error) {
                if (error !== __legadoHttpPending) throw error;
                waiting = true;
              }
            }
            if (waiting) throw __legadoHttpPending;
            return result;
          };
        ''');
        if (onHttpResponse != null) evaluate(_httpResponsePrelude);
      }

      if (prelude != null && prelude.trim().isNotEmpty) {
        evaluate(prelude);
      }

      _ensureLibraryReady();
      return _evaluateCall(code);
    } finally {
      final registered = JavascriptRuntime
          .channelFunctionsRegistered[_runtime.getEngineInstanceId()];
      for (final channel in registeredChannels) {
        registered?.remove(channel);
      }
      if (_library == null) {
        clearGlobals();
      } else {
        _finishLibraryContext();
      }
    }
  }

  dynamic evaluateWithMessageHandlers(
    String code,
    Map<String, String Function(dynamic args)> messageHandlers, {
    String? prelude,
  }) {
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
      if (prelude != null && prelude.trim().isNotEmpty) {
        if (_library == null) return evaluate('$prelude\n$code');
        evaluate(prelude);
      }
      _ensureLibraryReady();
      return _evaluateCall(code);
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
    if (_library != null) {
      checkedEvaluate(
        '__legadoLibraryRealm.remember(${json.encode(name)}); '
        'globalThis[${json.encode(name)}] = ${json.encode(value)};',
      );
      return;
    }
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

  /// Used by the rule bridge for object literals with its existing escaping.
  /// Dedicated realms remember and restore the overwritten call binding.
  void setGlobalExpression(String name, String expression) {
    if (_library == null) {
      evaluate('var $name = $expression;');
      return;
    }
    _globalVars[name] = null;
    checkedEvaluate(
      '__legadoLibraryRealm.remember(${json.encode(name)}); '
      'globalThis[${json.encode(name)}] = ($expression);',
    );
  }

  dynamic getGlobal(String name) {
    return _globalVars[name];
  }

  /// 清除所有用户注入的全局变量（复用时调用）
  void clearGlobals() {
    if (_library != null) {
      checkedEvaluate('__legadoLibraryRealm.clearBindings();');
      _globalVars.clear();
      return;
    }
    for (final key in _globalVars.keys) {
      evaluate(
        'if (typeof $key !== "undefined") { try { delete $key; } catch(e) {} }',
      );
    }
    _globalVars.clear();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final id = _runtime.getEngineInstanceId();
    _runtime.dispose();
    JavascriptRuntime.channelFunctionsRegistered.remove(id);
    _globalVars.clear();
  }

  void _finishLibraryContext() {
    if (_disposed) return;
    try {
      checkedEvaluate('__legadoLibraryRealm.finish();');
      checkedEvaluate('__legadoLibraryRealm.begin();');
    } finally {
      _globalVars.clear();
    }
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
  static final LinkedHashMap<String, JsRuntime> _libraryIdle = LinkedHashMap();
  static final Set<JsRuntime> _libraryActive = {};
  static final Set<String> _initializingLibraryKeys = {};
  static const int _maxIdleLibraries = 4;
  static const int _maxActiveLibraries = 8;

  static String _libraryKey(PreparedJsLibrary library) =>
      json.encode([library.sourceKey, library.cacheKey, library.generation]);

  static JsRuntime _acquireLibrary(PreparedJsLibrary library) {
    final key = _libraryKey(library);
    if (_libraryActive.length >= _maxActiveLibraries) {
      throw SourceJsLibraryException(
        library.sourceKey,
        -1,
        'Nested library realm limit reached',
      );
    }
    if (_initializingLibraryKeys.contains(key)) {
      throw SourceJsLibraryException(
        library.sourceKey,
        -1,
        'Recursive library initialization',
      );
    }
    var runtime = _libraryIdle.remove(key);
    if (runtime != null && (runtime._libraryInvalidated || runtime._disposed)) {
      runtime.dispose();
      runtime = null;
    }
    final nested = _libraryActive.any(
      (active) => _libraryKey(active._library!) == key,
    );
    if (runtime == null) {
      final created = JsRuntime._forLibrary(library);
      try {
        created.init();
        runtime = created;
      } catch (error) {
        created.dispose();
        throw SourceJsLibraryException(library.sourceKey, -1, '$error');
      }
    }
    runtime._nestedLibraryRealm = nested;
    runtime._libraryLeased = true;
    try {
      runtime.checkedEvaluate('__legadoLibraryRealm.begin();');
    } catch (_) {
      runtime.dispose();
      rethrow;
    }
    _libraryActive.add(runtime);
    return runtime;
  }

  /// Invalidating a busy realm never destroys the current native stack.
  /// Its lease can finish, but it cannot re-enter the idle cache afterwards.
  static void invalidateLibrarySource(String sourceKey) {
    for (final entry in _libraryIdle.entries.toList()) {
      if (entry.value._library?.sourceKey == sourceKey) {
        _libraryIdle.remove(entry.key);
        entry.value.dispose();
      }
    }
    for (final runtime in _libraryActive) {
      if (runtime._library?.sourceKey == sourceKey) {
        runtime._libraryInvalidated = true;
      }
    }
  }

  static void invalidateAllLibraries() {
    for (final runtime in _libraryIdle.values) {
      runtime.dispose();
    }
    _libraryIdle.clear();
    for (final runtime in _libraryActive) {
      runtime._libraryInvalidated = true;
    }
  }

  static void resetLibraryCacheForTesting() => invalidateAllLibraries();

  static Map<String, int> get libraryCacheDiagnostics => {
    'idle': _libraryIdle.length,
    'active': _libraryActive.length,
    'maxIdle': _maxIdleLibraries,
  };

  /// 从池中获取一个已初始化的 JsRuntime
  static JsRuntime acquire() {
    final library = SourceJsBinding.current;
    if (library != null) return _acquireLibrary(library);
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
    if (runtime._library != null) {
      if (!runtime._libraryLeased) return;
      runtime._libraryLeased = false;
      _libraryActive.remove(runtime);
      try {
        if (!runtime._disposed) {
          runtime.checkedEvaluate('__legadoLibraryRealm.finish();');
        }
      } catch (_) {
        runtime._libraryInvalidated = true;
      } finally {
        runtime._globalVars.clear();
      }
      if (runtime._disposed ||
          runtime._libraryInvalidated ||
          runtime._nestedLibraryRealm ||
          !runtime._libraryReady) {
        runtime.dispose();
        return;
      }
      final key = _libraryKey(runtime._library);
      final old = _libraryIdle.remove(key);
      if (old != null && !identical(old, runtime)) old.dispose();
      _libraryIdle[key] = runtime;
      while (_libraryIdle.length > _maxIdleLibraries) {
        _libraryIdle.remove(_libraryIdle.keys.first)!.dispose();
      }
      return;
    }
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

  static const _httpResponsePrelude = r'''
    // Only bridge-created responses can be returned to a response consumer.
    // Keep metadata out of the enumerable JS object and reset each invocation.
    var __legadoResponseData = new WeakMap();
    function __legadoHttpResponse(data, kind) {
      var rawHeaders = data.headers || {};
      var keys = Object.keys(rawHeaders);
      function values(name) {
        var lower = String(name).toLowerCase();
        for (var i = 0; i < keys.length; i++) {
          if (keys[i].toLowerCase() === lower) return rawHeaders[keys[i]];
        }
        return [];
      }
      function header(name) {
        var list = values(name);
        return list.length ? list[list.length - 1] : null;
      }
      function mapValue(object, getter) {
        Object.defineProperty(object, 'get', {value: getter, enumerable: false});
        return object;
      }
      var headerMap = {};
      keys.forEach(function(key) {
        headerMap[key] = kind === 'jsoup' ? rawHeaders[key].join(', ') : header(key);
      });
      mapValue(headerMap, function(name) {
        return kind === 'jsoup' ? (values(name).length ? values(name).join(', ') : null) : header(name);
      });
      if (kind === 'str') {
        Object.defineProperty(headerMap, 'values', {value: values});
        Object.defineProperty(headerMap, 'names', {value: function() { return keys.slice(); }});
      }
      var cookies = {};
      values('set-cookie').forEach(function(line) {
        var pair = String(line).split(';')[0];
        var equals = pair.indexOf('=');
        if (equals > 0) Object.defineProperty(cookies, pair.slice(0, equals).trim(), {
          value: pair.slice(equals + 1).trim(), enumerable: true, configurable: true
        });
      });
      mapValue(cookies, function(name) {
        return Object.prototype.hasOwnProperty.call(cookies, name) ? cookies[name] : null;
      });
      var response = {
        body: function() { return data.body; },
        url: function() { return data.url; },
        headers: function() { return headerMap; },
        toString: function() { return data.body; },
        valueOf: function() { return data.body; }
      };
      if (kind === 'jsoup') {
        response.statusCode = function() { return data.statusCode; };
        response.statusMessage = function() { return data.statusMessage; };
        response.header = function(name) { return header(name); };
        response.cookie = function(name) { return cookies.get(String(name)); };
        response.cookies = function() { return cookies; };
      } else {
        response.code = function() { return data.statusCode; };
        response.message = function() { return data.statusMessage; };
        response.isSuccessful = function() { return data.statusCode >= 200 && data.statusCode < 300; };
        response.callTime = function() { return data.callTime; };
      }
      __legadoResponseData.set(response, data);
      return response;
    }
  ''';

  static const _libraryRealmPrelude = r'''
    // Library realms are synchronous. flutter_js timers would outlive both
    // the call's bridge handlers and its source/book bindings.
    globalThis.setTimeout = globalThis.setInterval = function() {
      throw new Error('Asynchronous timers are unavailable in source libraries');
    };
    var __legadoLibraryRealm = (function(g) {
      var own = Object.prototype.hasOwnProperty;
      var baseNames = Object.create(null);
      var libraryNames = Object.create(null);
      var libraryJava = Object.create(null);
      var lease = null;
      var beforeLibrary = null;
      var libraryRequestedHttp = false;
      var libraryHttpMethods = ['ajax', 'ajaxAll', 'get', 'post', 'head', 'connect'];
      function rejectInitializationHttp() {
        libraryRequestedHttp = true;
        throw new Error('HTTP during library initialization is unsupported; '
          + 'perform the request inside a rule helper instead');
      }
      Object.getOwnPropertyNames(g).forEach(function(k) { baseNames[k] = true; });

      function descriptors(object) {
        var values = Object.create(null);
        if (object) Object.getOwnPropertyNames(object).forEach(function(k) {
          values[k] = Object.getOwnPropertyDescriptor(object, k);
        });
        return values;
      }
      function restore(object, key, descriptor) {
        try {
          if (descriptor) Object.defineProperty(object, key, descriptor);
          else if (!delete object[key]) object[key] = undefined;
        } catch (_) {
          try { object[key] = descriptor ? descriptor.value : undefined; }
          catch (_) {}
        }
      }
      function clearBindings() {
        if (!lease) return;
        Object.keys(lease.bindings).forEach(function(k) {
          restore(g, k, lease.bindings[k]);
        });
        lease.bindings = Object.create(null);
      }
      return {
        begin: function() {
          lease = {
            bindings: Object.create(null),
            java: g.java,
            javaDescriptors: descriptors(g.java)
          };
        },
        remember: function(name) {
          if (lease && !own.call(lease.bindings, name)) {
            lease.bindings[name] = Object.getOwnPropertyDescriptor(g, name) || null;
          }
        },
        beginLibrary: function() {
          beforeLibrary = { globals: descriptors(g), java: descriptors(g.java) };
          libraryRequestedHttp = false;
          libraryHttpMethods.forEach(function(k) {
            g.java[k] = rejectInitializationHttp;
          });
        },
        finishLibrary: function() {
          libraryHttpMethods.forEach(function(k) {
            if (g.java[k] === rejectInitializationHttp) {
              restore(g.java, k, beforeLibrary.java[k]);
            }
          });
          if (libraryRequestedHttp) rejectInitializationHttp();
          Object.getOwnPropertyNames(g).forEach(function(k) {
            if (!own.call(beforeLibrary.globals, k)) libraryNames[k] = true;
          });
          Object.getOwnPropertyNames(g.java || {}).forEach(function(k) {
            var next = Object.getOwnPropertyDescriptor(g.java, k);
            var old = beforeLibrary.java[k];
            if (!old || old.value !== next.value || old.get !== next.get ||
                old.set !== next.set) libraryJava[k] = next;
          });
          beforeLibrary = null;
        },
        clearBindings: clearBindings,
        finish: function() {
          if (!lease) return;
          clearBindings();
          var target = lease.java;
          if (target) {
            Object.getOwnPropertyNames(target).forEach(function(k) {
              if (!own.call(lease.javaDescriptors, k) && !own.call(libraryJava, k)) {
                restore(target, k, null);
              }
            });
            Object.keys(lease.javaDescriptors).forEach(function(k) {
              restore(target, k, libraryJava[k] || lease.javaDescriptors[k]);
            });
            Object.keys(libraryJava).forEach(function(k) {
              restore(target, k, libraryJava[k]);
            });
            g.java = target;
          }
          Object.getOwnPropertyNames(g).forEach(function(k) {
            if (!own.call(baseNames, k) && !own.call(libraryNames, k)) {
              restore(g, k, null);
            }
          });
          lease = null;
        }
      };
    })(globalThis);
  ''';
}
