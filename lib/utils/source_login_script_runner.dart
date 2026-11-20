import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../analyzer/js_http_script.dart';
import '../analyzer/source_js_library.dart';
import '../data/dao/cache_dao.dart';
import '../data/entities/book_source.dart';
import '../model/analyze_url.dart';
import 'logger.dart';
import 'source_login_header_store.dart';
import 'source_login_info_store.dart';

class SourceLoginScriptResult {
  final String? value;
  final int requestCount;
  final bool savedLoginHeader;
  final bool savedLoginInfo;

  const SourceLoginScriptResult({
    this.value,
    this.requestCount = 0,
    this.savedLoginHeader = false,
    this.savedLoginInfo = false,
  });
}

class SourceLoginScriptRunner {
  SourceLoginScriptRunner._();

  static Future<SourceLoginScriptResult> run({
    required BookSource source,
    required CacheDao cacheDao,
    required String script,
    required Map<String, String> loginInfo,
    String? currentUrl,
  }) async {
    return _runWithStores(
      source: source,
      script: script,
      loginInfo: loginInfo,
      currentUrl: currentUrl,
      loadLoginHeader: () =>
          SourceLoginHeaderStore.load(cacheDao, source.bookSourceUrl),
      saveLoginInfo: (info) =>
          SourceLoginInfoStore.save(cacheDao, source.bookSourceUrl, info),
      saveLoginHeader: (header) =>
          SourceLoginHeaderStore.save(cacheDao, source.bookSourceUrl, header),
    );
  }

  @visibleForTesting
  static Future<SourceLoginScriptResult> runForTest({
    required BookSource source,
    required String script,
    required Map<String, String> loginInfo,
    String? currentUrl,
    Future<Map<String, String>> Function()? loadLoginHeader,
    Future<void> Function(Map<String, String> info)? saveLoginInfo,
    Future<void> Function(Map<String, String> header)? saveLoginHeader,
  }) {
    return _runWithStores(
      source: source,
      script: script,
      loginInfo: loginInfo,
      currentUrl: currentUrl,
      loadLoginHeader: loadLoginHeader ?? () async => const {},
      saveLoginInfo: saveLoginInfo ?? (_) async {},
      saveLoginHeader: saveLoginHeader ?? (_) async {},
    );
  }

  static Future<SourceLoginScriptResult> _runWithStores({
    required BookSource source,
    required String script,
    required Map<String, String> loginInfo,
    required Future<Map<String, String>> Function() loadLoginHeader,
    required Future<void> Function(Map<String, String> info) saveLoginInfo,
    required Future<void> Function(Map<String, String> header) saveLoginHeader,
    String? currentUrl,
  }) async {
    if (!SourceJsLibrary.isActiveFor(source.bookSourceUrl, source.jsLib)) {
      return SourceJsLibrary.run(
        sourceKey: source.bookSourceUrl,
        jsLib: source.jsLib,
        action: () => _runWithStores(
          source: source,
          script: script,
          loginInfo: loginInfo,
          currentUrl: currentUrl,
          loadLoginHeader: loadLoginHeader,
          saveLoginInfo: saveLoginInfo,
          saveLoginHeader: saveLoginHeader,
        ),
      );
    }
    await loadLoginHeader();

    final baseUrl = _baseUrl(
      currentUrl?.trim().isNotEmpty == true
          ? currentUrl!
          : source.bookSourceUrl,
    );
    var requestCount = 0;
    Map<String, String>? pendingLoginInfo;
    Map<String, String>? pendingLoginHeader;

    final sourceInfo = {
      'bookSourceUrl': source.bookSourceUrl,
      'sourceUrl': source.bookSourceUrl,
      'sourceName': source.bookSourceName,
      'bookSourceName': source.bookSourceName,
      'sourceGroup': source.bookSourceGroup ?? '',
      'bookSourceGroup': source.bookSourceGroup ?? '',
      'jsLib': source.jsLib ?? '',
    };
    final value = await JsHttpScript.run(
      script: script,
      globals: {'result': loginInfo, 'source': sourceInfo},
      fetch: (http) {
        requestCount++;
        final request = AnalyzeUrl.fromJsRequest(
          http,
          baseUrl: baseUrl,
          sourceInfo: sourceInfo,
          sourceKey: source.bookSourceUrl,
          concurrentRate: source.concurrentRate,
        );
        return request.requestJsResponse(http);
      },
      messageHandlers: {
        'loginInfo': (args) {
          final message = _BridgeMessage.from(args);
          if (message.action == 'put') {
            pendingLoginInfo = _stringMap(message.value);
            return 'true';
          }
          if (message.action == 'remove' || message.action == 'delete') {
            pendingLoginInfo = const {};
            return 'true';
          }
          return json.encode(pendingLoginInfo ?? loginInfo);
        },
        'loginHeader': (args) {
          final message = _BridgeMessage.from(args);
          if (message.action == 'put') {
            pendingLoginHeader = SourceLoginHeaderStore.parseHeaders(
              message.value,
            );
            SourceLoginHeaderStore.saveInMemory(
              source.bookSourceUrl,
              pendingLoginHeader!,
            );
            return 'true';
          }
          if (message.action == 'remove' || message.action == 'delete') {
            pendingLoginHeader = const {};
            SourceLoginHeaderStore.saveInMemory(source.bookSourceUrl, const {});
            return 'true';
          }
          return json.encode(
            pendingLoginHeader ??
                SourceLoginHeaderStore.headersForSourceUrl(
                  source.bookSourceUrl,
                ),
          );
        },
      },
      prelude: _loginBridgePrelude,
    );
    if (value == null) {
      // Preserve the existing explicit put/remove contract. Those operations
      // can already change the shared cookie/header store during evaluation;
      // a failed script is not a transaction or a rollback boundary.
      LogHelper.warning('[登录] loginUi JS 失败或超过重放上限；显式状态写入沿用原行为');
    }

    var savedLoginInfo = false;
    if (pendingLoginInfo != null) {
      await saveLoginInfo(pendingLoginInfo!);
      savedLoginInfo = true;
    }

    var savedLoginHeader = false;
    if (pendingLoginHeader != null) {
      await saveLoginHeader(pendingLoginHeader!);
      savedLoginHeader = true;
    }

    return SourceLoginScriptResult(
      value: value,
      requestCount: requestCount,
      savedLoginHeader: savedLoginHeader,
      savedLoginInfo: savedLoginInfo,
    );
  }

  static Map<String, String> _stringMap(Object? value) {
    if (value is Map) {
      return value.map(
        (key, item) => MapEntry(key.toString(), item?.toString() ?? ''),
      )..removeWhere((key, item) => key.trim().isEmpty || item.trim().isEmpty);
    }
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty || text == 'null') return {};
    try {
      final decoded = json.decode(text);
      if (decoded is Map) return _stringMap(decoded);
    } catch (_) {}
    return {};
  }

  static String _baseUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme.isEmpty || uri.host.isEmpty) return url;
    return uri.replace(path: '/', query: '', fragment: '').toString();
  }

  static const String _loginBridgePrelude = r'''
    (function() {
      if (typeof java === "undefined" || java === null) { java = {}; }
      function bridgeSend(name, payload) {
        try {
          if (typeof sendMessage === 'function' && typeof __dartChannels !== 'undefined' && __dartChannels[name]) {
            return sendMessage(__dartChannels[name], JSON.stringify(payload || {})) || '';
          }
        } catch(e) {}
        return '';
      }
      function parseObject(text) {
        try { return JSON.parse(text || '{}'); } catch(e) { return {}; }
      }
      function stringifyObject(value) {
        return typeof value === 'string' ? value : JSON.stringify(value || {});
      }
      function replaceResult(value) {
        var object = typeof value === 'string' ? parseObject(value) : (value || {});
        if (typeof result !== 'object' || result === null) { result = {}; }
        for (var oldKey in result) {
          if (Object.prototype.hasOwnProperty.call(result, oldKey)) {
            delete result[oldKey];
          }
        }
        for (var key in object) {
          if (Object.prototype.hasOwnProperty.call(object, key)) {
            result[key] = object[key] == null ? '' : String(object[key]);
          }
        }
        return result;
      }
      java.getLoginInfo = function() {
        return bridgeSend('loginInfo', { action: 'get' }) || JSON.stringify(result || {});
      };
      java.getLoginInfoMap = function() {
        return parseObject(java.getLoginInfo());
      };
      java.putLoginInfo = function(info) {
        var text = stringifyObject(info);
        var ok = bridgeSend('loginInfo', { action: 'put', value: text }) === 'true';
        if (ok) { replaceResult(text); }
        return ok;
      };
      java.removeLoginInfo = function() {
        var ok = bridgeSend('loginInfo', { action: 'remove' }) === 'true';
        if (ok) { replaceResult({}); }
        return ok;
      };
      java.getLoginHeader = function() {
        return bridgeSend('loginHeader', { action: 'get' });
      };
      java.getLoginHeaderMap = function() {
        return parseObject(java.getLoginHeader());
      };
      java.putLoginHeader = function(header) {
        return bridgeSend('loginHeader', { action: 'put', value: typeof header === 'string' ? header : JSON.stringify(header || {}) }) === 'true';
      };
      java.removeLoginHeader = function() {
        return bridgeSend('loginHeader', { action: 'remove' }) === 'true';
      };
      if (typeof source === 'object' && source !== null) {
        source.getKey = function() { return source.bookSourceUrl || source.sourceUrl || ''; };
        source.getTag = function() { return source.bookSourceName || source.sourceName || ''; };
        source.getLoginInfo = java.getLoginInfo;
        source.getLoginInfoMap = java.getLoginInfoMap;
        source.putLoginInfo = java.putLoginInfo;
        source.removeLoginInfo = java.removeLoginInfo;
        source.getLoginHeader = java.getLoginHeader;
        source.getLoginHeaderMap = java.getLoginHeaderMap;
        source.putLoginHeader = java.putLoginHeader;
        source.removeLoginHeader = java.removeLoginHeader;
        source.login = function() {
          if (typeof login === 'function') {
            return login.apply(this, arguments);
          }
          throw 'Function login not implements!!!';
        };
      }
    })();
  ''';
}

class _BridgeMessage {
  final String action;
  final Object? value;

  const _BridgeMessage({required this.action, this.value});

  factory _BridgeMessage.from(dynamic args) {
    try {
      final decoded = args is Map
          ? args
          : args is String
          ? json.decode(args)
          : json.decode(args.toString());
      if (decoded is Map) {
        return _BridgeMessage(
          action: decoded['action']?.toString() ?? 'get',
          value: decoded['value'] ?? decoded['header'] ?? decoded['info'],
        );
      }
    } catch (_) {}
    return const _BridgeMessage(action: 'get');
  }
}
