import 'dart:convert';
import 'package:flutter_js/flutter_js.dart';
import 'js_extensions.dart';
import '../utils/logger.dart';

class JsRuntime {
  late final JavascriptRuntime _runtime;
  final Map<String, dynamic> _globalVars = {};
  bool _initialized = false;

  JsRuntime() {
    _runtime = getJavascriptRuntime();
  }

  void init() {
    if (_initialized) return;
    _registerExtensions();
    _initialized = true;
  }

  void _registerExtensions() {
    JsExtensions.register(this);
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

      if (onAjax != null) {
        registeredChannels.add(channelName);
        _runtime.onMessage(channelName, (args) {
          try {
            final list = args is List ? args : json.decode(args.toString());
            final url = list is List && list.isNotEmpty
                ? list.first.toString()
                : '';
            return onAjax(url);
          } catch (e) {
            Logger.warning('JS ajax 回调失败', tag: 'Js', error: e);
            return '';
          }
        });
        final escapedChannel = json.encode(channelName);
        evaluate('''
          if (typeof java === "undefined" || java === null) { var java = {}; }
          java.ajax = function(url) {
            return sendMessage($escapedChannel, JSON.stringify([String(url)])) || "";
          };
          java.get = java.ajax;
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

  // === 对象池 ===
  static final List<JsRuntime> _pool = [];
  static const int _maxPoolSize = 4;

  /// 从池中获取一个已初始化的 JsRuntime
  static JsRuntime acquire() {
    if (_pool.isNotEmpty) {
      final runtime = _pool.removeLast();
      runtime.clearGlobals();
      return runtime;
    }
    final runtime = JsRuntime()..init();
    return runtime;
  }

  /// 归还 JsRuntime 到池中
  static void release(JsRuntime runtime) {
    if (_pool.length < _maxPoolSize) {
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
