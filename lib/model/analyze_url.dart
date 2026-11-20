// ignore_for_file: constant_identifier_names

import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:charset/charset.dart';
import '../analyzer/js_runtime.dart';
import '../utils/legado_url_parser.dart';
import '../utils/logger.dart';
import '../utils/source_request_headers.dart';
import '../utils/url_utils.dart';
import 'dio_helper.dart';
import 'source_rate_limiter.dart';

/// URL 请求方法
enum RequestMethod { GET, POST, HEAD }

/// AnalyzeUrl - URL 规则引擎
/// 解析 URL 配置，执行请求，返回响应
class AnalyzeUrl {
  final String rawUrl;
  final String? baseUrl;
  final Map<String, String>? headerMap;
  final Map<String, String>? bookInfo;
  final Map<String, String>? chapterInfo;
  final Map<String, String>? sourceInfo;

  /// 书源地址，作为限流的分组 key。不传则不限流。
  final String? sourceKey;

  /// 书源声明的 `concurrentRate`。不传则不限流。
  final String? concurrentRate;

  late String url;
  late String urlNoQuery;
  late RequestMethod method;
  late Map<String, String> headers;
  String? body;
  String? charset;
  String? bodyJs;
  String? type;
  String? encodedForm;
  String? encodedQuery;
  int retry = 0;
  bool useWebView = false;
  String? webJs;
  int webViewDelayTime = 0;
  String? proxy;
  String? _responseUrl;

  /// Address of this request's HTTP response, falling back to the request URL
  /// for failures and WebView paths that do not expose a final address.
  String get responseUrl => _responseUrl ?? url;

  AnalyzeUrl({
    required this.rawUrl,
    this.baseUrl,
    this.headerMap,
    this.bookInfo,
    this.chapterInfo,
    this.sourceInfo,
    this.sourceKey,
    this.concurrentRate,
  }) {
    _init();
  }

  /// 书源声明的限流。所有请求都要过这一道，与上游把限流器接在 AnalyzeUrl
  /// 上的位置一致。
  SourceRateLimiter get _rateLimiter =>
      SourceRateLimiter(sourceKey: sourceKey, concurrentRate: concurrentRate);

  /// 初始化：解析 URL 和配置
  void _init() {
    // 1. 合并默认 headers
    headers = SourceRequestHeaders.defaultHtml().map(
      (key, value) => MapEntry(key, value.toString()),
    );
    if (headerMap != null) {
      headers.addAll(_withoutProxyHeader(headerMap!));
      proxy = _proxyFromHeaders(headerMap!);
    }

    // 2. 解析 URL 配置
    _parseUrl();
  }

  /// 解析 URL，提取基础 URL 和配置
  /// 格式: url,{"method":"POST","headers":{},"body":"..."}
  void _parseUrl() {
    final parsed = LegadoUrlParser.parse(
      rawUrl,
      baseUrl: baseUrl ?? '',
      variables: {
        if (bookInfo != null) 'book': bookInfo,
        if (chapterInfo != null) 'chapter': chapterInfo,
        if (sourceInfo != null) 'source': sourceInfo,
      },
    );
    url = parsed.url;
    urlNoQuery = url;
    _applyParsedOption(parsed);
  }

  void _applyParsedOption(LegadoUrlRequest option) {
    method = switch (option.method) {
      'POST' => RequestMethod.POST,
      'HEAD' => RequestMethod.HEAD,
      _ => RequestMethod.GET,
    };

    if (option.headers != null) {
      option.headers!.forEach((key, value) {
        if (_isProxyHeader(key)) {
          proxy = value.toString();
        } else {
          headers[key] = value.toString();
        }
      });
    }

    body = option.body;
    charset = option.charset;
    bodyJs = option.bodyJs;
    type = option.type;
    retry = option.retry;
    useWebView = option.useWebView;
    webJs = option.webJs;
    webViewDelayTime = option.webViewDelayTime;
    proxy = option.proxy ?? proxy;

    _preparePostBody();

    Logger.module('network', 'requestUrl=$url', tag: 'Network');
    if (body != null) {
      Logger.module('network', 'requestBody长度=${body!.length}', tag: 'Network');
    }
  }

  void _preparePostBody() {
    if (method != RequestMethod.POST || body == null) return;
    final contentTypeKeys = headers.keys.where(
      (key) => key.toLowerCase() == 'content-type',
    );
    if (contentTypeKeys.any((key) => headers[key]!.isNotEmpty)) return;
    final trimmed = body!.trimLeft();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      headers['Content-Type'] = 'application/json';
    } else if (trimmed.startsWith('<')) {
      headers['Content-Type'] = 'application/xml';
    } else {
      headers['Content-Type'] = 'application/x-www-form-urlencoded';
      encodedForm = LegadoUrlParser.encodeForm(body!, charset: charset);
      body = encodedForm;
    }
  }

  /// 执行请求，返回响应字符串
  Future<String?> request() async {
    _responseUrl = null;
    if (!UrlUtils.isHttpUrl(url)) {
      LogHelper.warning('[AnalyzeUrl] 跳过非 HTTP 请求: $url');
      return null;
    }
    return _rateLimiter.withLimit(_requestInner);
  }

  Future<String?> _requestInner() async {
    final dio = DioHelper.create(proxy: proxy);

    for (int i = 0; i <= retry; i++) {
      _responseUrl = null;
      try {
        final options = Options(
          headers: headers,
          receiveTimeout: const Duration(seconds: 30),
          responseType: ResponseType.bytes,
          validateStatus: (_) => true,
        );

        LogHelper.networkRequest(method.name, url);
        final response = await dio.request(
          url,
          data: method == RequestMethod.POST ? body : null,
          options: options.copyWith(method: method.name),
        );
        _responseUrl = DioHelper.responseUri(response).toString();

        if (type != null) {
          final bytes = response.data as List<int>? ?? const <int>[];
          return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
        }

        final responseStr =
            _decodeResponseData(
              response.data,
              charset: charset,
              contentType: response.headers.value(Headers.contentTypeHeader),
            ) ??
            '';
        Logger.module(
          'network',
          '响应: statusCode=${response.statusCode}, 长度=${responseStr.length}',
          tag: 'Network',
        );
        return _applyBodyJs(responseStr, responseUrl);
      } catch (e) {
        _responseUrl = null;
        LogHelper.networkError(url, e);
        if (i < retry) {
          LogHelper.debug('[AnalyzeUrl] 重试 ${i + 1}/$retry');
          await Future.delayed(const Duration(seconds: 1));
        } else {
          LogHelper.error('[AnalyzeUrl] 请求失败', error: e);
        }
      }
    }
    return null;
  }

  /// 执行请求，返回 Response 对象
  Future<Response?> requestResponse() async {
    _responseUrl = null;
    if (!UrlUtils.isHttpUrl(url)) {
      LogHelper.warning('[AnalyzeUrl] 跳过非 HTTP 请求: $url');
      return null;
    }
    return _rateLimiter.withLimit(_requestResponseInner);
  }

  Future<Response?> _requestResponseInner() async {
    final dio = DioHelper.create(proxy: proxy);

    for (int i = 0; i <= retry; i++) {
      _responseUrl = null;
      try {
        final options = Options(
          headers: headers,
          receiveTimeout: const Duration(seconds: 30),
        );

        LogHelper.networkRequest(method.name, url);
        final response = await dio.request(
          url,
          data: method == RequestMethod.POST ? body : null,
          options: options.copyWith(method: method.name),
        );
        _responseUrl = DioHelper.responseUri(response).toString();
        return response;
      } catch (e) {
        _responseUrl = null;
        LogHelper.networkError(url, e);
        if (i < retry) {
          LogHelper.debug('[AnalyzeUrl] 重试 ${i + 1}/$retry');
          await Future.delayed(const Duration(seconds: 1));
        } else {
          LogHelper.error('[AnalyzeUrl] 请求失败', error: e);
        }
      }
    }
    return null;
  }

  /// Reuses the existing JS HTTP channel. A request signature is executed only
  /// once while replaying dependent requests; this is bounded replay, not a
  /// synchronous Java HTTP implementation.
  Future<String> _applyBodyJs(String response, String responseUrl) async {
    final script = bodyJs;
    if (script == null || script.trim().isEmpty) return response;
    final cache = <String, String>{};
    const maxRounds = 6;
    for (var round = 0; round <= maxRounds; round++) {
      final pending = <String, AnalyzeUrl>{};
      final runtime = JsRuntime.acquire();
      Map<String, dynamic>? outcome;
      try {
        // The first cache miss unwinds the current script before a dependent
        // request can be constructed with an empty result. The sentinel and
        // result envelope are local to this evaluation, not source body text.
        final scriptLiteral = json.encode(script);
        final value = runtime
            .evaluateWithContext(
              '''
                  (function() {
                    var pendingRequest = {};
                    var sendHttp = __javaHttp;
                    __javaHttp = function(method, url, body, headers) {
                      var message = JSON.parse(sendHttp(method, url, body, headers));
                      if (message.state !== 'ready') throw pendingRequest;
                      return message.body;
                    };
                    try {
                      var value;
                      try {
                        value = eval($scriptLiteral);
                      } catch (error) {
                        // Direct eval rejects top-level return before executing
                        // anything; support this source syntax as a function.
                        if (error instanceof SyntaxError &&
                            /return not in a function|Illegal return statement|return.*outside.*function/i.test(error.message)) {
                          value = (new Function($scriptLiteral))();
                        } else {
                          throw error;
                        }
                      }
                      return JSON.stringify({state:'complete', body:value == null ? '' : String(value)});
                    } catch (error) {
                      return JSON.stringify({state:error === pendingRequest ? 'pending' : 'error'});
                    } finally {
                      __javaHttp = sendHttp;
                    }
                  })()
                  ''',
              globals: {
                'result': response,
                'baseUrl': responseUrl,
                'source':
                    sourceInfo ??
                    {'bookSourceUrl': sourceKey ?? baseUrl ?? url},
                if (bookInfo != null) 'book': bookInfo,
                if (chapterInfo != null) 'chapter': chapterInfo,
              },
              onHttp: (http) {
                // A source may catch JS exceptions itself. It must still
                // not enqueue later requests after the first cache miss.
                if (pending.isNotEmpty) {
                  return '{"state":"pending"}';
                }
                final request = AnalyzeUrl(
                  rawUrl: http.url,
                  baseUrl: responseUrl,
                  headerMap: {
                    ...?headerMap,
                    if (http.headers != null)
                      ...http.headers!.map(
                        (key, value) => MapEntry(key, '$value'),
                      ),
                  },
                  bookInfo: bookInfo,
                  chapterInfo: chapterInfo,
                  sourceInfo: sourceInfo,
                  sourceKey: sourceKey,
                );
                request.proxy ??= proxy;
                if (http.method == 'POST') {
                  request.method = RequestMethod.POST;
                  request.body = http.body ?? request.body;
                  request._preparePostBody();
                }
                final key = json.encode([
                  request.method.name,
                  request.url,
                  request.body,
                  request.headers,
                ]);
                if (!cache.containsKey(key)) {
                  pending[key] = request;
                  return '{"state":"pending"}';
                }
                return json.encode({'state': 'ready', 'body': cache[key]});
              },
            )
            ?.toString();
        final decoded = json.decode(value ?? 'null');
        if (decoded is Map<String, dynamic>) outcome = decoded;
      } on SourceJsLibraryException {
        rethrow;
      } catch (_) {
        LogHelper.warning('[AnalyzeUrl] bodyJs 执行失败，保留原响应');
        return response;
      } finally {
        JsRuntime.release(runtime);
      }
      if (pending.isEmpty) {
        if (outcome?['state'] != 'complete') {
          LogHelper.warning('[AnalyzeUrl] bodyJs 执行失败，保留原响应');
          return response;
        }
        return outcome?['body']?.toString() ?? '';
      }
      if (round == maxRounds) break;
      final entry = pending.entries.single;
      // The enclosing request already owns its source rate-limit slot.
      // Reacquiring the same slot here would deadlock concurrentRate=1.
      cache[entry.key] = await entry.value._requestInner() ?? '';
    }
    LogHelper.warning('[AnalyzeUrl] bodyJs 请求链超过 $maxRounds 轮，保留原响应');
    return response;
  }

  static String? _decodeResponseData(
    dynamic data, {
    String? charset,
    String? contentType,
  }) {
    if (data == null) return null;
    if (data is String) return data;
    if (data is Map) return json.encode(data);

    final bytes = data is List<int>
        ? data
        : data is List
        ? data.every((e) => e is int)
              ? data.cast<int>()
              : null
        : null;
    if (bytes == null && data is List) return json.encode(data);
    if (bytes == null) return data.toString();
    if (bytes.isEmpty) return '';

    final charsetName =
        _normalizeCharset(charset) ??
        _charsetFromContentType(contentType) ??
        _charsetFromHtml(bytes);
    return _decodeBytes(bytes, charsetName);
  }

  static String _decodeBytes(List<int> bytes, String? charsetName) {
    switch (_normalizeCharset(charsetName)) {
      case 'gbk':
      case 'gb2312':
      case 'gb18030':
        return GbkCodec(allowMalformed: true).decode(bytes);
      case 'latin1':
      case 'iso-8859-1':
        return latin1.decode(bytes, allowInvalid: true);
      default:
        return utf8.decode(bytes, allowMalformed: true);
    }
  }

  static String? _charsetFromContentType(String? contentType) {
    if (contentType == null) return null;
    final match = RegExp(
      r"""charset\s*=\s*["']?([^;"']+)""",
      caseSensitive: false,
    ).firstMatch(contentType);
    return _normalizeCharset(match?.group(1));
  }

  static String? _charsetFromHtml(List<int> bytes) {
    final sample = latin1.decode(bytes.take(4096).toList(), allowInvalid: true);
    final match = RegExp(
      r"""<meta[^>]+charset\s*=\s*["']?\s*([^"'\s/>;]+)""",
      caseSensitive: false,
    ).firstMatch(sample);
    return _normalizeCharset(match?.group(1));
  }

  static String? _normalizeCharset(String? charset) {
    final value = charset?.trim().toLowerCase();
    if (value == null || value.isEmpty || value == 'auto' || value == '自动检测') {
      return null;
    }
    return value.replaceAll('_', '-');
  }

  /// 获取用户代理
  String getUserAgent() {
    return headers['User-Agent'] ?? SourceRequestHeaders.defaultUserAgent;
  }

  /// 是否为 POST 请求
  bool isPost() {
    return method == RequestMethod.POST;
  }

  static Map<String, String> _withoutProxyHeader(Map<String, String> values) {
    final result = <String, String>{};
    for (final entry in values.entries) {
      if (_isProxyHeader(entry.key)) continue;
      result[entry.key] = entry.value;
    }
    return result;
  }

  static String? _proxyFromHeaders(Map<String, String> values) {
    for (final entry in values.entries) {
      if (_isProxyHeader(entry.key)) return entry.value;
    }
    return null;
  }

  static bool _isProxyHeader(String key) => key.toLowerCase() == 'proxy';
}
