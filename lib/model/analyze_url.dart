// ignore_for_file: constant_identifier_names

import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:charset/charset.dart';
import '../analyzer/js_runtime.dart';
import '../analyzer/js_http_response.dart';
import '../analyzer/js_http_script.dart';
import '../utils/legado_url_parser.dart';
import '../utils/gb18030_decoder.dart';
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

  /// Inherited by auxiliary bodyJs requests as well as the main request.
  final bool enabledCookieJar;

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
    this.enabledCookieJar = true,
  }) {
    _init();
  }

  /// Accepts an already evaluated URL rule and resolved headers. Subscription
  /// callers prepare page/source bindings once; retries must not rerun them.
  AnalyzeUrl.fromParsed(
    LegadoUrlRequest request, {
    required Map<String, String> requestHeaders,
    this.baseUrl,
    this.sourceInfo,
    this.sourceKey,
    this.concurrentRate,
    this.enabledCookieJar = true,
    this.proxy,
  }) : rawUrl = request.url,
       headerMap = requestHeaders,
       bookInfo = null,
       chapterInfo = null {
    headers = Map.of(requestHeaders);
    url = request.url;
    urlNoQuery = url;
    _applyParsedOption(request, headersResolved: true);
  }

  factory AnalyzeUrl.fromJsRequest(
    JsHttpRequest request, {
    required String baseUrl,
    Map<String, String>? headerMap,
    Map<String, String>? bookInfo,
    Map<String, String>? chapterInfo,
    Map<String, String>? sourceInfo,
    String? sourceKey,
    String? concurrentRate,
    bool enabledCookieJar = true,
  }) {
    final jsoup = request.responseKind == 'jsoup';
    final result = AnalyzeUrl(
      // Jsoup accepts a URL and an explicit request body, not URL-rule options.
      rawUrl: jsoup ? '' : request.url,
      baseUrl: baseUrl,
      headerMap: {
        if (!jsoup) ...?headerMap,
        ...?request.headers?.map((key, value) => MapEntry(key, '$value')),
      },
      bookInfo: bookInfo,
      chapterInfo: chapterInfo,
      sourceInfo: sourceInfo,
      sourceKey: sourceKey,
      concurrentRate: concurrentRate,
      enabledCookieJar: enabledCookieJar,
    );
    if (jsoup) {
      result.url = UrlUtils.absolute(request.url, baseUrl);
      result.urlNoQuery = result.url;
      result.method = RequestMethod.values.byName(request.method);
      result.body = request.body;
      if (request.method == 'POST' &&
          !result.headers.keys.any(
            (key) => key.toLowerCase() == 'content-type',
          )) {
        result.headers['Content-Type'] =
            'application/x-www-form-urlencoded; charset=UTF-8';
      }
      return result;
    }
    // connect/ajax honor options embedded in the URL. Jsoup entry points use
    // their explicit method instead, including HEAD and redirect policy.
    if (request.method != 'GET') {
      result.method = RequestMethod.values.byName(request.method);
    }
    if (request.method == 'POST') {
      result.body = request.body ?? result.body;
      result._preparePostBody();
    }
    return result;
  }

  /// Buffered response for the existing source-script consumers. It is not a
  /// native Jsoup/OkHttp connection and does not expose Java streams/builders.
  Future<JsHttpResponse?> requestJsResponse(JsHttpRequest request) {
    return _rateLimiter.withLimit(() => _requestJsResponseInner(request));
  }

  Future<JsHttpResponse?> _requestJsResponseInner(JsHttpRequest request) async {
    if (!UrlUtils.isHttpUrl(url)) return null;
    final dio = DioHelper.create(proxy: proxy);
    final cancel = CancelToken();
    final elapsed = Stopwatch()..start();
    final timeout = request.callTimeout;
    final timer = timeout != null && timeout > 0
        ? Timer(Duration(milliseconds: timeout), () {
            cancel.cancel('Source HTTP call timeout');
          })
        : null;
    _responseUrl = null;
    try {
      Response<List<int>>? response;
      for (var attempt = 0; attempt <= retry; attempt++) {
        try {
          response = await dio.request<List<int>>(
            url,
            data: method == RequestMethod.POST ? body : null,
            options: Options(
              method: method.name,
              headers: headers,
              extra: {'enabledCookieJar': enabledCookieJar},
              responseType: ResponseType.bytes,
              followRedirects: request.followRedirects,
              validateStatus: (_) => true,
            ),
            cancelToken: cancel,
          );
          break;
        } catch (_) {
          if (cancel.isCancelled || attempt == retry) rethrow;
          await Future<void>.delayed(const Duration(seconds: 1));
        }
      }
      if (response == null) return null;
      _responseUrl = DioHelper.responseUri(response).toString();
      var text = type != null
          ? (response.data ?? const <int>[])
                .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
                .join()
          : _decodeResponseData(
                  response.data,
                  charset: charset,
                  contentType: response.headers.value(
                    Headers.contentTypeHeader,
                  ),
                ) ??
                '';
      if (type == null && request.responseKind != 'jsoup') {
        text = await _applyBodyJs(text, responseUrl);
      }
      if (cancel.isCancelled) return null;
      return JsHttpResponse(
        body: text,
        url: responseUrl,
        statusCode: response.statusCode ?? 0,
        statusMessage: response.statusMessage ?? '',
        headers: response.headers.map,
        callTime: elapsed.elapsedMilliseconds,
      );
    } catch (error) {
      _responseUrl = null;
      LogHelper.warning('[JS HTTP] 请求失败: $url', error: error);
      return null;
    } finally {
      timer?.cancel();
      dio.close(force: true);
    }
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

  void _applyParsedOption(
    LegadoUrlRequest option, {
    bool headersResolved = false,
  }) {
    method = switch (option.method) {
      'POST' => RequestMethod.POST,
      'HEAD' => RequestMethod.HEAD,
      _ => RequestMethod.GET,
    };

    if (!headersResolved && option.headers != null) {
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
    final prepared = LegadoUrlParser.preparePostBody(
      body!,
      headers,
      charset: charset,
    );
    body = prepared.body;
    encodedForm = prepared.encodedForm;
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
          extra: {'enabledCookieJar': enabledCookieJar},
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

  /// Subscription response with the common decoding/bodyJs semantics and
  /// original HTTP metadata. Login checks can opt into receiving HTTP errors;
  /// only transport failures consume the declared retry allowance.
  Future<Response<String>> requestTextResponse({bool allowHttpErrors = false}) {
    _responseUrl = null;
    if (!UrlUtils.isHttpUrl(url)) {
      throw StateError('订阅请求地址必须为 HTTP 或 HTTPS');
    }
    return _rateLimiter.withLimit(() async {
      final dio = DioHelper.create(proxy: proxy);
      final elapsed = Stopwatch()..start();
      try {
        Response<List<int>> response;
        var attempt = 0;
        while (true) {
          try {
            response = await dio.request<List<int>>(
              url,
              data: method == RequestMethod.POST ? body : null,
              options: Options(
                method: method.name,
                headers: headers,
                extra: {'enabledCookieJar': enabledCookieJar},
                responseType: ResponseType.bytes,
                receiveTimeout: const Duration(seconds: 30),
                validateStatus: allowHttpErrors ? (_) => true : null,
              ),
            );
            break;
          } on DioException catch (error) {
            if (error.type == DioExceptionType.badResponse ||
                error.type == DioExceptionType.cancel ||
                attempt++ >= retry) {
              rethrow;
            }
            await Future<void>.delayed(const Duration(seconds: 1));
          }
        }
        _responseUrl = DioHelper.responseUri(response).toString();
        var text = type != null
            ? (response.data ?? const <int>[])
                  .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
                  .join()
            : _decodeResponseData(
                    response.data,
                    charset: charset,
                    contentType: response.headers.value(
                      Headers.contentTypeHeader,
                    ),
                  ) ??
                  '';
        // Error pages are available to loginCheck, never silently recovered
        // by bodyJs. Unconfigured callers keep Dio's normal rejection policy.
        if (type == null &&
            (response.statusCode ?? 0) >= 200 &&
            (response.statusCode ?? 0) < 300) {
          text = await _applyBodyJs(text, responseUrl);
        }
        return Response<String>(
          data: text,
          requestOptions: response.requestOptions,
          headers: response.headers,
          statusCode: response.statusCode,
          statusMessage: response.statusMessage,
          isRedirect: response.isRedirect,
          redirects: response.redirects,
          extra: {...response.extra, 'callTime': elapsed.elapsedMilliseconds},
        );
      } finally {
        dio.close(force: true);
      }
    });
  }

  /// Fetch the response as raw bytes for file-source downloads.
  ///
  /// Unlike [request], this path never decodes text, applies `bodyJs`, or turns
  /// a `type` response into hex; it retains the source URL's method, headers,
  /// retry and proxy settings and exposes status/redirect metadata to callers.
  Future<Response<List<int>>?> requestByteResponse({
    CancelToken? cancelToken,
  }) async {
    _responseUrl = null;
    if (!UrlUtils.isHttpUrl(url)) {
      LogHelper.warning('[AnalyzeUrl] 跳过非 HTTP 文件下载: $url');
      return null;
    }
    return _rateLimiter.withLimit(
      () => _requestByteResponseInner(cancelToken ?? CancelToken()),
    );
  }

  Future<Response<List<int>>?> _requestByteResponseInner(
    CancelToken cancelToken,
  ) async {
    final dio = DioHelper.create(proxy: proxy);
    try {
      for (var attempt = 0; attempt <= retry; attempt++) {
        _responseUrl = null;
        try {
          final response = await dio.request<List<int>>(
            url,
            data: method == RequestMethod.POST ? body : null,
            cancelToken: cancelToken,
            onReceiveProgress: (received, total) {
              // FilePicker's save API requires a buffered Uint8List. Bound
              // downloads instead of letting a file source exhaust memory.
              if (received > 128 * 1024 * 1024 || total > 128 * 1024 * 1024) {
                cancelToken.cancel('文件超过 128 MiB 下载上限');
              }
            },
            options: Options(
              method: method.name,
              headers: headers,
              extra: {'enabledCookieJar': enabledCookieJar},
              responseType: ResponseType.bytes,
              receiveTimeout: const Duration(seconds: 30),
              validateStatus: (_) => true,
            ),
          );
          _responseUrl = DioHelper.responseUri(response).toString();
          return response;
        } catch (error) {
          _responseUrl = null;
          LogHelper.networkError(url, error);
          if (cancelToken.isCancelled || attempt >= retry) rethrow;
          await Future<void>.delayed(const Duration(seconds: 1));
        }
      }
      return null;
    } finally {
      dio.close(force: true);
    }
  }

  Future<Response?> _requestResponseInner() async {
    final dio = DioHelper.create(proxy: proxy);

    for (int i = 0; i <= retry; i++) {
      _responseUrl = null;
      try {
        final options = Options(
          headers: headers,
          extra: {'enabledCookieJar': enabledCookieJar},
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

  /// Reuses the parent rate-limit slot while replaying auxiliary requests.
  Future<String> _applyBodyJs(String response, String responseUrl) async {
    final script = bodyJs;
    if (script == null || script.trim().isEmpty) return response;
    final transformed = await JsHttpScript.run(
      script: script,
      // This evaluation borrows a parent source slot; do not introduce batch
      // parallelism behind the source's concurrentRate declaration.
      maxConcurrency: 1,
      globals: {
        'result': response,
        'baseUrl': responseUrl,
        'source': sourceInfo ?? {'bookSourceUrl': sourceKey ?? baseUrl ?? url},
        if (bookInfo != null) 'book': bookInfo,
        if (chapterInfo != null) 'chapter': chapterInfo,
      },
      fetch: (http) {
        final request = AnalyzeUrl.fromJsRequest(
          http,
          baseUrl: responseUrl,
          headerMap: headerMap,
          bookInfo: bookInfo,
          chapterInfo: chapterInfo,
          sourceInfo: sourceInfo,
          sourceKey: sourceKey,
          enabledCookieJar: enabledCookieJar,
        );
        request.proxy ??= proxy;
        // The enclosing request owns concurrentRate=1 until bodyJs finishes.
        // Reacquiring that source slot would deadlock.
        return request._requestJsResponseInner(http);
      },
    );
    if (transformed == null) {
      LogHelper.warning('[AnalyzeUrl] bodyJs 失败或超过重放上限，保留原响应');
    }
    return transformed ?? response;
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
        return GbkCodec(allowMalformed: true).decode(bytes);
      case 'gb18030':
        return const Gb18030Decoder(allowMalformed: true).convert(bytes);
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
