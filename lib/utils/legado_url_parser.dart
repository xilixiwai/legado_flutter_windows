import 'dart:convert';

import 'package:charset/charset.dart';

import '../analyzer/js_runtime.dart';
import 'logger.dart';
import 'url_utils.dart';

typedef LegadoJsEvaluator =
    String Function(
      String js, {
      required Map<String, dynamic> variables,
      required String baseUrl,
      Object? result,
      bool asExpression,
    });

class LegadoUrlRequest {
  final String url;
  final String method;
  final Map<String, dynamic>? headers;
  final String? body;
  final String? charset;
  final int retry;
  final bool useWebView;
  final String? webJs;
  final String? bodyJs;
  final String? type;
  final String? proxy;
  final int webViewDelayTime;

  const LegadoUrlRequest({
    required this.url,
    this.method = 'GET',
    this.headers,
    this.body,
    this.charset,
    this.retry = 0,
    this.useWebView = false,
    this.webJs,
    this.bodyJs,
    this.type,
    this.proxy,
    this.webViewDelayTime = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      'url': url,
      'method': method,
      'headers': headers,
      'body': body,
      'charset': charset,
      'retry': retry,
      'webView': useWebView,
      'webJs': webJs,
      'bodyJs': bodyJs,
      'type': type,
      'proxy': proxy,
      'webViewDelayTime': webViewDelayTime,
    };
  }
}

class LegadoUrlParser {
  /// Reads the persisted URL/options boundary without evaluating any scripts.
  /// Used by subscription import/navigation, where evaluating templates would
  /// lose the page context and could repeat source-script side effects.
  static ({String url, Map<String, dynamic> options}) splitOptions(String raw) {
    final parsed = _splitOptions(raw, logFailure: false);
    return (url: parsed.url.trim(), options: parsed.options);
  }

  static LegadoUrlRequest parse(
    String raw, {
    required String baseUrl,
    Map<String, dynamic> variables = const {},
    LegadoJsEvaluator? jsEvaluator,
  }) {
    final cleanBaseUrl = _cleanBaseUrl(baseUrl);
    var ruleUrl = raw.trim();

    ruleUrl = _analyzeJs(ruleUrl, variables, cleanBaseUrl, jsEvaluator);
    ruleUrl = _restoreEncodedTemplateMarkers(ruleUrl);
    final templateCharset = _splitOptions(
      ruleUrl,
      logFailure: false,
    ).options['charset']?.toString();
    ruleUrl = _replaceTemplates(
      ruleUrl,
      variables,
      cleanBaseUrl,
      jsEvaluator,
      charset: templateCharset,
    );
    final rawParsed = _splitOptions(ruleUrl);
    var url = _replacePageSelectors(rawParsed.url, variables['page']);
    url = _restoreEncodedTemplateMarkers(
      _replaceLegacyPlaceholders(url, variables, charset: templateCharset),
    ).trim();
    final options = _replaceLegacyOptionValues(
      rawParsed.options,
      variables,
      charset: templateCharset,
    );

    var method = (options['method']?.toString() ?? 'GET').toUpperCase();
    if (method != 'POST' && method != 'HEAD') method = 'GET';

    final headers = _parseHeaders(options['headers']);
    final body = _bodyToString(options['body']);
    final charset = options['charset']?.toString();
    final retry = _parseRetry(options['retry']);
    final webJs = _stringOrNull(options['webJs']);
    final useWebView = _parseBool(options['webView']) || webJs != null;
    final bodyJs = _stringOrNull(options['bodyJs']);
    // Android's request path checks type != null, so an explicitly empty
    // string still selects the raw-response hex branch.
    final type = options['type']?.toString();
    final proxy = _stringOrNull(options['proxy']);
    final webViewDelayTime = _parseNonNegativeInt(options['webViewDelayTime']);

    if (!UrlUtils.isHttpUrl(url) && !UrlUtils.isSpecialRuleOrScheme(url)) {
      url = UrlUtils.absolute(url, cleanBaseUrl);
    }

    final optionJs = _stringOrNull(options['js']);
    if (optionJs != null) {
      final jsUrl = _evalJs(
        optionJs,
        variables: variables,
        baseUrl: cleanBaseUrl,
        result: url,
        evaluator: jsEvaluator,
      );
      if (jsUrl.isNotEmpty) {
        url = jsUrl;
      }
    }
    if (_usesLegacyRequestCharset(charset)) {
      final queryAt = url.indexOf('?');
      if (queryAt >= 0) {
        final fragmentAt = url.indexOf('#', queryAt);
        final queryEnd = fragmentAt < 0 ? url.length : fragmentAt;
        url =
            '${url.substring(0, queryAt + 1)}'
            '${encodeForm(url.substring(queryAt + 1, queryEnd), charset: charset)}'
            '${url.substring(queryEnd)}';
      }
    }

    return LegadoUrlRequest(
      url: url,
      method: method,
      headers: headers,
      body: body,
      charset: charset,
      retry: retry,
      useWebView: useWebView,
      webJs: webJs,
      bodyJs: bodyJs,
      type: type,
      proxy: proxy,
      webViewDelayTime: webViewDelayTime,
    );
  }

  static String resolveText(
    String raw, {
    required String baseUrl,
    Map<String, dynamic> variables = const {},
    LegadoJsEvaluator? jsEvaluator,
  }) {
    final cleanBaseUrl = _cleanBaseUrl(baseUrl);
    var text = raw;
    text = _analyzeJs(text, variables, cleanBaseUrl, jsEvaluator);
    text = _restoreEncodedTemplateMarkers(text);
    text = _replaceTemplates(text, variables, cleanBaseUrl, jsEvaluator);
    text = _replaceLegacyPlaceholders(text, variables);
    return _restoreEncodedTemplateMarkers(text);
  }

  static _ParsedUrl _splitOptions(String raw, {bool logFailure = true}) {
    final matcher = RegExp(
      r'\s*,\s*(?=(?:\{|%7b))',
      caseSensitive: false,
    ).firstMatch(raw);
    if (matcher == null) {
      return _ParsedUrl(raw, const {});
    }

    final url = raw.substring(0, matcher.start);
    final jsonPart = raw.substring(matcher.end).trim();
    final decodedOptions = _decodeEncodedOptions(jsonPart);
    if (decodedOptions != null) return _ParsedUrl(url, decodedOptions);
    try {
      final decoded = json.decode(jsonPart);
      if (decoded is Map<String, dynamic>) {
        return _ParsedUrl(url, decoded);
      }
      if (decoded is Map) {
        return _ParsedUrl(url, Map<String, dynamic>.from(decoded));
      }
    } catch (e) {
      // 截断：规则失配时这里可能收到整页 HTML，全文打进日志会把有用信息冲掉。
      final preview = jsonPart.length > 200
          ? '${jsonPart.substring(0, 200).replaceAll('\n', '\\n')}...（共 ${jsonPart.length} 字符）'
          : jsonPart.replaceAll('\n', '\\n');
      if (logFailure) {
        LogHelper.warning('[URL] URL配置JSON解析失败: $preview', error: e);
      }
    }
    return _ParsedUrl(url, const {});
  }

  static Map<String, dynamic>? _decodeEncodedOptions(String jsonPart) {
    final candidates = <String>[];
    try {
      final decoded = Uri.decodeFull(jsonPart);
      if (decoded != jsonPart) candidates.add(decoded);
    } catch (_) {}
    try {
      final decoded = Uri.decodeComponent(jsonPart);
      if (decoded != jsonPart && !candidates.contains(decoded)) {
        candidates.add(decoded);
      }
    } catch (_) {}

    for (final candidate in candidates) {
      try {
        final decoded = json.decode(candidate);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return null;
  }

  static String _analyzeJs(
    String raw,
    Map<String, dynamic> variables,
    String baseUrl,
    LegadoJsEvaluator? evaluator,
  ) {
    final trimmed = raw.trim();
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('@js:')) {
      return _evalJs(
        trimmed.substring(4),
        variables: variables,
        baseUrl: baseUrl,
        result: raw,
        evaluator: evaluator,
      );
    }
    if (lower.startsWith('js:')) {
      return _evalJs(
        trimmed.substring(3),
        variables: variables,
        baseUrl: baseUrl,
        result: raw,
        evaluator: evaluator,
      );
    }
    if (lower.startsWith('<js>') && lower.endsWith('</js>')) {
      return _evalJs(
        trimmed.substring(4, trimmed.length - 5),
        variables: variables,
        baseUrl: baseUrl,
        result: raw,
        evaluator: evaluator,
      );
    }

    final pattern = RegExp(
      r'<js>(.*?)</js>',
      dotAll: true,
      caseSensitive: false,
    );
    if (!pattern.hasMatch(raw)) return raw;
    return raw.replaceAllMapped(pattern, (match) {
      return _evalJs(
        match.group(1) ?? '',
        variables: variables,
        baseUrl: baseUrl,
        result: raw,
        evaluator: evaluator,
      );
    });
  }

  static String _replaceTemplates(
    String raw,
    Map<String, dynamic> variables,
    String baseUrl,
    LegadoJsEvaluator? evaluator, {
    String? charset,
  }) {
    final pattern = RegExp(r'\{\{(.*?)\}\}', dotAll: true);
    if (!pattern.hasMatch(raw)) return raw;
    return raw.replaceAllMapped(pattern, (match) {
      final expr = (match.group(1) ?? '').trim();
      if (expr.isEmpty) return '';
      if (expr == 'key' || expr == 'keyword') {
        return _encodeComponent(variables[expr]?.toString() ?? '', charset);
      }
      final simpleValue = _evaluateSimpleTemplate(expr, variables);
      if (simpleValue != null) return simpleValue;
      final value = _evalJs(
        expr,
        variables: variables,
        baseUrl: baseUrl,
        result: raw,
        asExpression: true,
        evaluator: evaluator,
      );
      return value;
    });
  }

  static String? _evaluateSimpleTemplate(
    String expr,
    Map<String, dynamic> variables,
  ) {
    if (variables.containsKey(expr)) {
      return variables[expr]?.toString() ?? '';
    }

    final page = _toPage(variables['page']);
    if (page == null || !expr.contains('page')) return null;
    final replaced = expr.replaceAll('page', page.toString());
    if (!RegExp(r'^[\d+\-*/().\s]+$').hasMatch(replaced)) return null;
    try {
      final value = _calculate(replaced);
      if (value % 1 == 0) return value.toInt().toString();
      return value.toString();
    } catch (_) {
      return null;
    }
  }

  static String _replacePageSelectors(String raw, dynamic pageValue) {
    final page = _toPage(pageValue);
    if (page == null) return raw;
    final pattern = RegExp(r'<([^<>]*)>');
    return raw.replaceAllMapped(pattern, (match) {
      final values = (match.group(1) ?? '').split(',');
      if (values.isEmpty) return '';
      if (page < values.length) {
        return values[page - 1].trim();
      }
      return values.last.trim();
    });
  }

  static String _replaceLegacyPlaceholders(
    String raw,
    Map<String, dynamic> variables, {
    String? charset,
    bool replaceAnglePlaceholders = true,
  }) {
    var result = raw;
    for (final entry in variables.entries) {
      final value = entry.value?.toString() ?? '';
      final encoded = (entry.key == 'key' || entry.key == 'keyword')
          ? _encodeComponent(value, charset)
          : value;
      result = result.replaceAll('{${entry.key}}', encoded);
      if (replaceAnglePlaceholders) {
        result = result.replaceAll('<${entry.key}>', encoded);
      }
    }
    return result;
  }

  static Map<String, dynamic> _replaceLegacyOptionValues(
    Map<String, dynamic> options,
    Map<String, dynamic> variables, {
    String? charset,
  }) {
    return options.map((key, value) {
      if (key == 'body') {
        final isXmlBody = value is String && value.trimLeft().startsWith('<');
        return MapEntry(
          key,
          _replaceLegacyOptionValue(
            value,
            variables,
            charset: charset,
            replaceAnglePlaceholders: !isXmlBody,
          ),
        );
      }
      return MapEntry(
        key,
        _replaceLegacyOptionValue(value, variables, charset: charset),
      );
    });
  }

  static dynamic _replaceLegacyOptionValue(
    dynamic value,
    Map<String, dynamic> variables, {
    String? charset,
    bool replaceAnglePlaceholders = true,
  }) {
    if (value is String) {
      final replaceAngles =
          replaceAnglePlaceholders && !value.trimLeft().startsWith('<');
      return _restoreEncodedTemplateMarkers(
        _replaceLegacyPlaceholders(
          value,
          variables,
          charset: charset,
          replaceAnglePlaceholders: replaceAngles,
        ),
      );
    }
    if (value is List) {
      return value
          .map(
            (item) => _replaceLegacyOptionValue(
              item,
              variables,
              charset: charset,
              replaceAnglePlaceholders: replaceAnglePlaceholders,
            ),
          )
          .toList();
    }
    if (value is Map) {
      return value.map(
        (key, item) => MapEntry(
          key,
          _replaceLegacyOptionValue(
            item,
            variables,
            charset: charset,
            replaceAnglePlaceholders: replaceAnglePlaceholders,
          ),
        ),
      );
    }
    return value;
  }

  /// Prepares an already parsed POST body without evaluating URL rules again.
  /// Explicit nonempty Content-Type keeps the body unchanged. XML uses the
  /// existing Windows MIME policy; otherwise infer JSON or encode form fields.
  static ({String body, String? encodedForm}) preparePostBody(
    String body,
    Map<String, dynamic> headers, {
    String? charset,
  }) {
    final contentTypeKeys = headers.keys
        .where((key) => key.toLowerCase() == 'content-type')
        .toList();
    if (contentTypeKeys.any(
      (key) => headers[key]?.toString().isNotEmpty ?? false,
    )) {
      return (body: body, encodedForm: null);
    }
    for (final key in contentTypeKeys) {
      headers.remove(key);
    }
    final trimmed = body.trimLeft();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      headers['Content-Type'] = 'application/json';
    } else if (trimmed.startsWith('<')) {
      headers['Content-Type'] = 'application/xml';
    } else {
      headers['Content-Type'] = 'application/x-www-form-urlencoded';
      final encoded = encodeForm(body, charset: charset);
      return (body: encoded, encodedForm: encoded);
    }
    return (body: body, encodedForm: null);
  }

  /// Encodes form fields without double-encoding an already escaped value.
  /// Keep splitting on the first '=' so Base64/padding stays in the value.
  static String encodeForm(String fields, {String? charset}) {
    String encode(String value) {
      final out = StringBuffer();
      var offset = 0;
      for (final match in RegExp(r'%[0-9a-fA-F]{2}|\+').allMatches(value)) {
        out.write(
          _encodeComponent(
            value.substring(offset, match.start),
            charset,
            form: true,
          ),
        );
        out.write(match.group(0));
        offset = match.end;
      }
      out.write(_encodeComponent(value.substring(offset), charset, form: true));
      return out.toString();
    }

    return fields
        .split('&')
        .map((field) {
          final equals = field.indexOf('=');
          if (equals < 0) return encode(field);
          return '${encode(field.substring(0, equals))}=${encode(field.substring(equals + 1))}';
        })
        .join('&');
  }

  static bool _usesLegacyRequestCharset(String? charset) {
    final normalized = charset?.toLowerCase().replaceAll('_', '-');
    return const {
      'gbk',
      'gb2312',
      'gb18030',
      'latin1',
      'iso-8859-1',
    }.contains(normalized);
  }

  static String _encodeComponent(
    String value,
    String? charset, {
    bool form = false,
  }) {
    if (!_usesLegacyRequestCharset(charset)) {
      return form
          ? Uri.encodeQueryComponent(value)
          : Uri.encodeComponent(value);
    }
    final name = charset!.toLowerCase().replaceAll('_', '-');
    final bytes = name == 'latin1' || name == 'iso-8859-1'
        ? latin1.encode(value)
        : GbkCodec(allowMalformed: true).encode(value);
    final result = StringBuffer();
    for (final byte in bytes) {
      if ((byte >= 0x30 && byte <= 0x39) ||
          (byte >= 0x41 && byte <= 0x5a) ||
          (byte >= 0x61 && byte <= 0x7a) ||
          const [0x2d, 0x2e, 0x5f, 0x7e].contains(byte)) {
        result.writeCharCode(byte);
      } else if (form && byte == 0x20) {
        result.write('+');
      } else {
        result.write(
          '%${byte.toRadixString(16).toUpperCase().padLeft(2, '0')}',
        );
      }
    }
    return result.toString();
  }

  static String _evalJs(
    String js, {
    required Map<String, dynamic> variables,
    required String baseUrl,
    Object? result,
    bool asExpression = false,
    LegadoJsEvaluator? evaluator,
  }) {
    if (js.trim().isEmpty) return '';
    if (evaluator != null) {
      return evaluator(
        js,
        variables: variables,
        baseUrl: baseUrl,
        result: result,
        asExpression: asExpression,
      );
    }
    JsRuntime? runtime;
    try {
      runtime = JsRuntime.acquire();
      final globals = <String, dynamic>{
        ...variables,
        'baseUrl': baseUrl,
        'result': result?.toString() ?? '',
      };
      final escapedName = '__legado_url_result__';
      final trimmed = js.trim();
      final code = asExpression
          ? 'var $escapedName = ($trimmed); $escapedName;'
          : _wrapJs(trimmed, escapedName);
      final evalResult = runtime.evaluateWithContext(code, globals: globals);
      final value = evalResult?.toString() ?? '';
      if (_isJsError(value)) return '';
      if (value == 'null' || value == 'undefined') return '';
      return value;
    } on SourceJsLibraryException {
      rethrow;
    } catch (e) {
      LogHelper.warning('[URL] URL阶段JS执行失败', error: e);
      return '';
    } finally {
      if (runtime != null) {
        JsRuntime.release(runtime);
      }
    }
  }

  static String _wrapJs(String js, String resultName) {
    if (js.startsWith('(function') && js.endsWith(')()')) {
      return 'var $resultName = $js; $resultName;';
    }
    return 'var $resultName = (function(){ $js })(); $resultName;';
  }

  static bool _isJsError(String value) {
    return value.contains('ReferenceError') ||
        value.contains('SyntaxError') ||
        value.contains('TypeError');
  }

  static Map<String, dynamic>? _parseHeaders(dynamic value) {
    if (value == null) return null;
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    if (value is String && value.trim().isNotEmpty) {
      try {
        final decoded = json.decode(value);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  static String? _bodyToString(dynamic value) {
    if (value == null) return null;
    if (value is String) return value;
    return json.encode(value);
  }

  static String? _stringOrNull(dynamic value) {
    final text = value?.toString();
    if (text == null || text.trim().isEmpty) return null;
    return text;
  }

  static int _parseRetry(dynamic value) {
    return _parseNonNegativeInt(value);
  }

  static int _parseNonNegativeInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value < 0 ? 0 : value;
    final parsed = int.tryParse(value.toString());
    if (parsed == null || parsed < 0) return 0;
    return parsed;
  }

  static int? _toPage(dynamic value) {
    if (value == null) return null;
    if (value is int && value > 0) return value;
    final parsed = int.tryParse(value.toString());
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  static num _calculate(String expr) {
    expr = expr.replaceAll(' ', '');

    while (expr.contains('(')) {
      final start = expr.lastIndexOf('(');
      final end = expr.indexOf(')', start);
      if (end == -1) break;

      final inner = expr.substring(start + 1, end);
      final result = _calculateSimple(inner);
      expr = '${expr.substring(0, start)}$result${expr.substring(end + 1)}';
    }

    return _calculateSimple(expr);
  }

  static num _calculateSimple(String expr) {
    if (expr.startsWith('-')) {
      expr = '0$expr';
    }

    final numbers = <num>[];
    final operators = <String>[];

    var current = '';
    for (var i = 0; i < expr.length; i++) {
      final char = expr[i];
      if (char == '+' || char == '-' || char == '*' || char == '/') {
        if (current.isNotEmpty) {
          numbers.add(num.parse(current));
          current = '';
        }
        operators.add(char);
      } else {
        current += char;
      }
    }
    if (current.isNotEmpty) {
      numbers.add(num.parse(current));
    }
    if (numbers.isEmpty) return 0;

    var i = 0;
    while (i < operators.length) {
      if (operators[i] == '*' || operators[i] == '/') {
        final left = numbers[i];
        final right = numbers[i + 1];
        numbers[i] = operators[i] == '*'
            ? left * right
            : right != 0
            ? left / right
            : 0;
        numbers.removeAt(i + 1);
        operators.removeAt(i);
      } else {
        i++;
      }
    }

    var result = numbers[0];
    for (i = 0; i < operators.length; i++) {
      if (operators[i] == '+') {
        result += numbers[i + 1];
      } else if (operators[i] == '-') {
        result -= numbers[i + 1];
      }
    }

    return result;
  }

  static bool _parseBool(dynamic value) {
    if (value == null || value == '' || value == false) return false;
    return value.toString().toLowerCase() != 'false';
  }

  static String _cleanBaseUrl(String url) {
    final hashIdx = url.indexOf('##');
    if (hashIdx > 0) url = url.substring(0, hashIdx);
    url = url.trim();
    if (url.endsWith('/')) url = url.substring(0, url.length - 1);
    return url;
  }

  static String _restoreEncodedTemplateMarkers(String url) {
    final lowerUrl = url.toLowerCase();
    if (!lowerUrl.contains('%7b%7b') && !lowerUrl.contains('%7d%7d')) {
      return url;
    }
    return url
        .replaceAll(RegExp('%7B%7B', caseSensitive: false), '{{')
        .replaceAll(RegExp('%7D%7D', caseSensitive: false), '}}');
  }
}

class _ParsedUrl {
  final String url;
  final Map<String, dynamic> options;

  const _ParsedUrl(this.url, this.options);
}
