import 'dart:convert';

import '../analyzer/js_runtime.dart';
import '../analyzer/js_http_response.dart';
import '../analyzer/js_http_script.dart';
import '../data/entities/book_source.dart';
import 'logger.dart';
import 'source_cookie_store.dart';
import 'text_sanitizer.dart';

class SourceLoginCheckResponse {
  final bool? allowed;
  final JsHttpResponse? replacement;

  const SourceLoginCheckResponse({this.allowed, this.replacement});
}

class SourceLoginCheckEvaluator {
  SourceLoginCheckEvaluator._();

  static bool hasCheck(BookSource source) {
    return _unwrapJs(source.loginCheckJs).trim().isNotEmpty;
  }

  static String buildWebViewScript({
    required BookSource source,
    required String currentUrl,
    required String cookie,
  }) {
    final js = _unwrapJs(source.loginCheckJs).trim();
    final sourceJson = json.encode({
      'bookSourceUrl': source.bookSourceUrl,
      'sourceUrl': source.bookSourceUrl,
      'sourceName': source.bookSourceName,
      'loginUrl': source.loginUrl ?? '',
    });
    final urlJson = json.encode(currentUrl);
    final cookieJson = json.encode(cookie);
    final bodyExpr =
        'document.documentElement ? document.documentElement.outerHTML : ""';

    return '''
(function(){
  var source = $sourceJson;
  var result = {
    url: $urlJson || location.href,
    body: $bodyExpr,
    cookie: $cookieJson || document.cookie || ''
  };
  var java = {
    getCookie: function(url, key) {
      var cookie = document.cookie || result.cookie || '';
      if (!key) return cookie;
      var parts = cookie.split(';');
      for (var i = 0; i < parts.length; i++) {
        var item = parts[i].trim();
        var index = item.indexOf('=');
        if (index > 0 && item.substring(0, index).trim() === String(key)) {
          return item.substring(index + 1).trim();
        }
      }
      return '';
    },
    putCookie: function(url, key, value) {
      if (key) document.cookie = String(key) + '=' + String(value || '');
    }
  };
  return (function(){ ${_wrapJsBody(js)} })();
})()
''';
  }

  static bool? parseResult(dynamic result) {
    final value = _normalizeResult(result).trim();
    if (value.isEmpty || value == 'null' || value == 'undefined') return null;
    final lower = value.toLowerCase();
    if (lower == 'true' ||
        lower == '1' ||
        lower == 'ok' ||
        lower == 'success' ||
        lower == 'loggedin' ||
        lower == 'logged_in') {
      return true;
    }
    if (lower == 'false' ||
        lower == '0' ||
        lower == 'fail' ||
        lower == 'failed' ||
        lower == 'error' ||
        lower == 'login' ||
        lower == 'needlogin' ||
        lower == 'need_login') {
      return false;
    }
    if (lower.contains('true')) return true;
    if (lower.contains('false')) return false;
    return null;
  }

  static bool? evaluateHttpResponse({
    required BookSource source,
    required String url,
    required String body,
    String cookie = '',
    bool throwOnError = false,
    Map<String, dynamic> sourceInfo = const {},
  }) {
    final js = _unwrapJs(source.loginCheckJs).trim();
    if (js.isEmpty) return null;

    JsRuntime? runtime;
    try {
      runtime = JsRuntime.acquire();
      final sourceMap = {
        'bookSourceUrl': source.bookSourceUrl,
        'sourceUrl': source.bookSourceUrl,
        'bookSourceName': source.bookSourceName,
        'sourceName': source.bookSourceName,
        'loginUrl': source.loginUrl ?? '',
        'header': source.header ?? '',
        'variable': source.variable ?? '',
        ...sourceInfo,
      };
      final effectiveCookie = cookie.isNotEmpty
          ? cookie
          : SourceCookieStore.getCookie(url);
      final resultMap = {'url': url, 'body': body, 'cookie': effectiveCookie};
      LogHelper.debug(
        '[登录] 开始 loginCheckJs: source=${source.bookSourceName}, url=$url, bodyLength=${body.length}, cookieLength=${effectiveCookie.length}',
        module: DebugFlags.loginKey,
      );
      final cookieJson = json.encode(effectiveCookie);
      final urlJson = json.encode(url);
      final prelude =
          '''
var document = {
  cookie: $cookieJson,
  documentElement: { outerHTML: result.body || "" }
};
var location = { href: result.url || $urlJson };
var __loginCheckCookie = $cookieJson;
if (typeof java !== "undefined" && java !== null) {
  var __oldLoginCheckGetCookie = java.getCookie;
  java.getCookie = function(url, key) {
    var cookie = __loginCheckCookie || "";
    if (!cookie && typeof __oldLoginCheckGetCookie === "function") {
      cookie = __oldLoginCheckGetCookie(url || result.url || "", key) || "";
    }
    if (!key) return cookie;
    var parts = String(cookie || "").split(";");
    for (var i = 0; i < parts.length; i++) {
      var item = parts[i].trim();
      var index = item.indexOf("=");
      if (index > 0 && item.substring(0, index).trim() === String(key)) {
        return item.substring(index + 1).trim();
      }
    }
    return "";
  };
}
''';
      final script = '(function(){ ${_wrapJsBody(js)} })()';
      // The legacy non-library runtime returns JS errors as strings. A JSON
      // envelope catches both execution and syntax errors without guessing
      // from an error message that might also be legitimate response text.
      final checkedScript =
          '''
(function() {
  try { return JSON.stringify({ok:true, value:eval(${json.encode(script)})}); }
  catch (_) { return JSON.stringify({ok:false}); }
})()
''';
      var result = runtime.evaluateWithContext(
        throwOnError ? checkedScript : script,
        globals: {'source': sourceMap, 'result': resultMap},
        prelude: prelude,
      );
      if (throwOnError) {
        final envelope = json.decode(result.toString());
        if (envelope is! Map || envelope['ok'] != true) {
          throw StateError('登录检查脚本执行失败，请检查订阅源配置');
        }
        result = envelope['value'];
      }
      LogHelper.debug(
        '[登录] loginCheckJs 结果: ${_normalizeResult(result)}',
        module: DebugFlags.loginKey,
      );
      return parseResult(result);
    } on SourceJsLibraryException {
      rethrow;
    } catch (e, stackTrace) {
      LogHelper.warning(
        '[登录] loginCheckJs 响应校验失败: ${source.bookSourceName}',
        error: e,
        stackTrace: stackTrace,
      );
      if (throwOnError) rethrow;
      return null;
    } finally {
      if (runtime != null) {
        JsRuntime.release(runtime);
      }
    }
  }

  /// Subscription checks retain Windows body/url string properties on their
  /// input. Returned connect/ajaxAll responses use the existing method facade.
  /// The complete script result is encoded before bounded replay releases JS.
  static Future<SourceLoginCheckResponse> evaluateResponse({
    required BookSource source,
    required Map<String, dynamic> sourceInfo,
    required JsHttpResponse response,
    required Future<JsHttpResponse?> Function(JsHttpRequest) fetch,
  }) async {
    final js = _unwrapJs(source.loginCheckJs).trim();
    if (js.isEmpty) return const SourceLoginCheckResponse();
    final cookie = SourceCookieStore.getCookie(response.url);
    final encoded = await JsHttpScript.run(
      script: js,
      globals: {
        'source': {
          'bookSourceUrl': source.bookSourceUrl,
          'bookSourceName': source.bookSourceName,
          ...sourceInfo,
        },
        '__loginCheckResponse': response.toJson(),
        '__loginCheckCookie': cookie,
        'result': {
          'body': response.body,
          'url': response.url,
          'cookie': cookie,
        },
        'document': {
          'cookie': cookie,
          'documentElement': {'outerHTML': response.body},
        },
        'location': {'href': response.url},
        'baseUrl': response.url,
      },
      prelude: r'''
var inputResponse = __legadoHttpResponse(__loginCheckResponse, 'str');
Object.keys(inputResponse).forEach(function(key) {
  if (key !== 'body' && key !== 'url') result[key] = inputResponse[key];
});
__legadoResponseData.set(result, __loginCheckResponse);
''',
      resultEncoder: r'''function(value) {
  if (value !== null && (typeof value === 'object' || typeof value === 'function')) {
    var response = __legadoResponseData.get(value);
    if (!response) throw new Error('loginCheck must return an HTTP response or boolean');
    return JSON.stringify({response: response});
  }
  return JSON.stringify({value: value});
}''',
      fetch: fetch,
      maxConcurrency: 1,
    );
    if (encoded == null) {
      throw StateError('登录检查脚本执行失败，请检查订阅源配置');
    }
    final decoded = json.decode(encoded) as Map<String, dynamic>;
    final data = decoded['response'];
    if (data is Map<String, dynamic>) {
      return SourceLoginCheckResponse(
        replacement: JsHttpResponse(
          body: data['body'] as String,
          url: data['url'] as String,
          statusCode: data['statusCode'] as int,
          statusMessage: data['statusMessage'] as String,
          headers: (data['headers'] as Map<String, dynamic>).map(
            (key, values) => MapEntry(key, (values as List).cast<String>()),
          ),
          callTime: data['callTime'] as int,
        ),
      );
    }
    return SourceLoginCheckResponse(allowed: parseResult(decoded['value']));
  }

  static bool isLoginRequiredHttpResponse({
    required BookSource source,
    required String url,
    required String body,
    String cookie = '',
  }) {
    final checked = evaluateHttpResponse(
      source: source,
      url: url,
      body: body,
      cookie: cookie,
    );
    if (checked == false) {
      LogHelper.warning(
        '[登录] loginCheckJs 判定需要登录: source=${source.bookSourceName}, url=$url',
      );
      return true;
    }
    LogHelper.debug(
      '[登录] loginCheckJs 判定无需登录: source=${source.bookSourceName}, url=$url, result=$checked',
      module: DebugFlags.loginKey,
    );
    return false;
  }

  static String _unwrapJs(String? text) {
    final raw = TextSanitizer.displayText(text).trim();
    if (raw.startsWith('@js:')) return raw.substring(4).trim();
    if (raw.toLowerCase().startsWith('<js>')) {
      final lower = raw.toLowerCase();
      final end = lower.lastIndexOf('</js>');
      if (end > 4) return raw.substring(4, end).trim();
    }
    return raw;
  }

  static String _wrapJsBody(String js) {
    final trimmed = js.trim();
    if (trimmed.contains('return')) return trimmed;
    if (_looksLikeExpression(trimmed)) return 'return ($trimmed);';
    return '$trimmed; return null;';
  }

  static bool _looksLikeExpression(String js) {
    if (js.isEmpty || js.contains(';')) return false;
    final lower = js.trimLeft().toLowerCase();
    return !lower.startsWith('var ') &&
        !lower.startsWith('let ') &&
        !lower.startsWith('const ') &&
        !lower.startsWith('if ') &&
        !lower.startsWith('for ') &&
        !lower.startsWith('while ') &&
        !lower.startsWith('function ');
  }

  static String _normalizeResult(dynamic result) {
    if (result == null) return '';
    var value = TextSanitizer.displayText(result.toString()).trim();
    if (value.length >= 2 &&
        ((value.startsWith('"') && value.endsWith('"')) ||
            (value.startsWith("'") && value.endsWith("'")))) {
      value = value.substring(1, value.length - 1);
      value = value
          .replaceAll(r'\"', '"')
          .replaceAll(r"\'", "'")
          .replaceAll(r'\n', '\n')
          .replaceAll(r'\r', '\r')
          .replaceAll(r'\t', '\t')
          .replaceAll(r'\\', '\\');
    }
    return value;
  }
}
