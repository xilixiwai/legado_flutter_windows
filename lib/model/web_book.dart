import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:charset/charset.dart';
import '../data/entities/search_book.dart';
import '../data/entities/book_source.dart';
import '../data/entities/rule/search_rule.dart';
import '../utils/url_utils.dart';
import '../data/entities/rule/explore_rule.dart';
import '../analyzer/analyze_rule.dart';
import '../analyzer/js_runtime.dart';
import '../analyzer/source_js_library.dart';
import '../utils/legado_url_parser.dart';
import '../utils/logger.dart';
import '../utils/source_header_resolver.dart';
import '../utils/source_login_check_evaluator.dart';
import '../utils/source_request_headers.dart';
import '../utils/source_variable_utils.dart';
import 'concurrent_rate_limiter.dart';
import 'source_rate_limiter.dart';
import 'dio_helper.dart';
import 'book_info.dart';
import '../loader/web_view_loader.dart';

class _BodyJsHttpRequest {
  final String method;
  final String url;
  final String? body;
  final Map<String, dynamic>? headers;

  const _BodyJsHttpRequest({
    required this.method,
    required this.url,
    this.body,
    this.headers,
  });

  factory _BodyJsHttpRequest.fromJsRequest(
    JsHttpRequest request, {
    required String baseUrl,
  }) {
    final rawUrl = request.url.trim();
    final url = rawUrl.isEmpty
        ? ''
        : UrlUtils.isHttpUrl(rawUrl)
        ? rawUrl
        : UrlUtils.absolute(rawUrl, baseUrl);
    return _BodyJsHttpRequest(
      method: request.method == 'POST' ? 'POST' : 'GET',
      url: url,
      body: request.body,
      headers: request.headers,
    );
  }

  String get cacheKey =>
      '$method\n$url\n${body ?? ''}\n${headers == null ? '' : json.encode(headers)}';
}

class _ParsedSearchBooks {
  final List<SearchBook> books;
  final Map<String, String> sourceVariables;

  const _ParsedSearchBooks({
    this.books = const [],
    this.sourceVariables = const {},
  });
}

class WebBook {
  static final Dio _dio = DioHelper.create();

  static Future<List<SearchBook>> searchBook({
    required BookSource source,
    required String keyword,
    int page = 1,
    int? pageSize,
    Future<void> Function(Map<String, String> variables)?
    onSourceVariablesStored,
  }) async {
    if (source.searchUrl == null || source.searchUrl!.isEmpty) {
      return [];
    }

    try {
      if (!SourceJsLibrary.isActiveFor(source.bookSourceUrl, source.jsLib)) {
        return await SourceJsLibrary.run(
          sourceKey: source.bookSourceUrl,
          jsLib: source.jsLib,
          action: () => searchBook(
            source: source,
            keyword: keyword,
            page: page,
            pageSize: pageSize,
            onSourceVariablesStored: onSourceVariablesStored,
          ),
        );
      }
      // 调试：打印原始搜索URL
      LogHelper.debug('[搜索] 原始searchUrl: ${source.searchUrl}');
      LogHelper.debug('[搜索] keyword: $keyword');
      LogHelper.debug('[搜索] keyword编码: ${Uri.encodeComponent(keyword)}');

      final rawUrl = source.searchUrl!;

      LogHelper.debug('[搜索] 待解析rawUrl: $rawUrl');
      Logger.module(
        'network',
        '搜索请求: ${source.bookSourceName}, url=$rawUrl',
        tag: 'Network',
      );

      // 解析 Legado URL 格式: /path,{body, method}
      final parsed = _parseLegadoUrl(
        rawUrl,
        source.bookSourceUrl,
        variables: {
          'key': keyword,
          'page': page,
          'source': _sourceToJsMap(source),
        },
      );
      final fullUrl = parsed['url'] as String;
      final method = parsed['method'] as String;
      final body = parsed['body'] as String?;
      final charset = parsed['charset'] as String?;
      final urlHeaders = parsed['headers'] as Map<String, dynamic>?;
      final useWebView = parsed['webView'] as bool? ?? false;
      final retry = parsed['retry'] as int? ?? 0;
      final webJs = parsed['webJs'] as String?;
      final bodyJs = parsed['bodyJs'] as String?;
      final webViewDelayTime = parsed['webViewDelayTime'] as int? ?? 0;

      // 调试：打印请求详情
      LogHelper.debug('[搜索] 解析后URL: $fullUrl');
      LogHelper.debug('[搜索] method: $method');
      LogHelper.debug('[搜索] body: $body');

      final fetched = await _fetchUrl(
        url: fullUrl,
        header: source.header,
        method: method,
        body: body,
        charset: charset ?? _sourceResponseCharset(source.charset),
        urlHeaders: urlHeaders,
        enabledCookieJar: source.enabledCookieJar == true,
        useWebView: useWebView,
        webJs: webJs,
        webViewDelayTime: webViewDelayTime,
        sourceKey: source.bookSourceUrl,
        sourceInfo: _sourceToJsMap(source),
        concurrentRate: source.concurrentRate,
        retry: retry,
      );
      var response = fetched?.body;
      final responseUrl = fetched?.url ?? fullUrl;
      if (response != null) {
        response = await _applyBodyJs(
          bodyJs: bodyJs,
          response: response,
          responseUrl: responseUrl,
          source: source,
          charset: charset ?? _sourceResponseCharset(source.charset),
          variables: {'key': keyword, 'page': page},
        );
      }

      if (response == null) {
        Logger.warning('书源 ${source.bookSourceName}: 响应为null', tag: 'Search');
        return [];
      }
      Logger.module(
        'network',
        '搜索响应: ${source.bookSourceName}, 长度=${response.length}',
        tag: 'Network',
      );

      // 调试：保存响应到文件，便于对比分析
      try {
        if (LogConfig.isDebugEnabled(DebugFlags.webHtmlKey)) {
          final debugDir = 'debug_web_html';
          if (!Directory(debugDir).existsSync()) {
            Directory(debugDir).createSync(recursive: true);
          }
          // 用书源名称和关键词命名，避免覆盖
          final safeName = source.bookSourceName.replaceAll(
            RegExp(r'[^\w]'),
            '_',
          );
          final safeKeyword = keyword.replaceAll(RegExp(r'[^\w]'), '_');
          final fileName = '$debugDir/${safeName}_$safeKeyword.html';
          File(fileName).writeAsStringSync(response);
          LogHelper.debug('[搜索] 响应已保存到: $fileName');
        }
      } catch (e) {
        LogHelper.debug('[搜索] 保存响应失败: $e');
      }

      // 打印响应前200字符辅助调试
      LogHelper.debug(
        '[搜索] 响应前200字符: ${response.substring(0, response.length > 200 ? 200 : response.length)}',
      );

      final searchRule = source.searchRule;
      if (searchRule == null) {
        Logger.warning(
          '书源 ${source.bookSourceName}: searchRule为null',
          tag: 'Search',
        );
        return [];
      }

      if (_isLoginRequiredResponse(
        source: source,
        url: responseUrl,
        body: response,
      )) {
        return [];
      }

      final parsedResults = _parseSearchResults(
        content: response,
        source: source,
        searchRule: searchRule,
        pageUrl: responseUrl,
      );
      await onSourceVariablesStored?.call(parsedResults.sourceVariables);
      return parsedResults.books;
    } catch (e, stackTrace) {
      LogHelper.error(
        '[搜索] ${source.bookSourceName} 异常',
        error: e,
        stackTrace: stackTrace,
      );
      return [];
    }
  }

  /// 清理 bookSourceUrl 中的 Legado 自定义后缀（##@xxx）
  static String _cleanBaseUrl(String url) {
    final hashIdx = url.indexOf('##');
    if (hashIdx > 0) url = url.substring(0, hashIdx);
    url = url.trim();
    if (url.endsWith('/')) url = url.substring(0, url.length - 1);
    return url;
  }

  /// 解析 Legado URL 格式：/path,{"body":"...","method":"POST","charset":"gbk","headers":{...},"webView":true}
  static Map<String, dynamic> _parseLegadoUrl(
    String raw,
    String bookSourceUrl, {
    Map<String, dynamic> variables = const {},
  }) {
    return LegadoUrlParser.parse(
      raw,
      baseUrl: _cleanBaseUrl(bookSourceUrl),
      variables: variables,
    ).toMap();
  }

  static bool _isDynamicExploreScript(String rawUrl) {
    final lower = rawUrl.trimLeft().toLowerCase();
    return lower.startsWith('@js:') || lower.startsWith('<js>');
  }

  static Future<String> _applyBodyJs({
    required String? bodyJs,
    required String response,
    required String responseUrl,
    required BookSource source,
    required String? charset,
    required Map<String, dynamic> variables,
  }) async {
    if (bodyJs == null || bodyJs.trim().isEmpty) return response;

    final ajaxCache = <String, String>{};
    final requestedHttp = <String, _BodyJsHttpRequest>{};

    String runBodyJs() {
      final runtime = JsRuntime.acquire();
      try {
        final globals = <String, dynamic>{
          ...variables,
          'result': response,
          'baseUrl': responseUrl,
          'source': _sourceToJsMap(source),
        };
        final result = runtime.evaluateWithContext(
          bodyJs,
          globals: globals,
          onHttp: (request) {
            final normalized = _BodyJsHttpRequest.fromJsRequest(
              request,
              baseUrl: responseUrl,
            );
            if (normalized.url.isEmpty) return '';
            requestedHttp[normalized.cacheKey] = normalized;
            return ajaxCache[normalized.cacheKey] ?? '';
          },
        );
        final value = result?.toString();
        if (value == null ||
            value.isEmpty ||
            value.contains('ReferenceError') ||
            value.contains('SyntaxError') ||
            value.contains('TypeError')) {
          return response;
        }
        return value;
      } on SourceJsLibraryException {
        rethrow;
      } catch (e) {
        LogHelper.warning('[URL] bodyJs 执行失败', error: e);
        return response;
      } finally {
        JsRuntime.release(runtime);
      }
    }

    var transformed = runBodyJs();
    for (final request in requestedHttp.values) {
      if (ajaxCache.containsKey(request.cacheKey)) continue;
      final ajaxResponse = await _fetchUrl(
        url: request.url,
        header: source.header,
        method: request.method,
        body: request.body,
        charset: charset,
        urlHeaders: request.headers,
        enabledCookieJar: source.enabledCookieJar == true,
        sourceKey: source.bookSourceUrl,
        sourceInfo: _sourceToJsMap(source),
        concurrentRate: source.concurrentRate,
      );
      if (ajaxResponse != null) {
        ajaxCache[request.cacheKey] = ajaxResponse.body;
      }
    }
    if (ajaxCache.isNotEmpty) {
      transformed = runBodyJs();
    }
    LogHelper.debug(
      '[URL] bodyJs 处理完成: ${response.length} -> ${transformed.length}',
    );
    return transformed;
  }

  static Future<({String body, String url})?> _fetchUrl({
    required String url,
    String? header,
    String method = 'GET',
    String? body,
    String? charset,
    Map<String, dynamic>? urlHeaders, // URL 级别 headers
    bool enabledCookieJar = false,
    bool useWebView = false, // 是否使用 WebView 加载
    String? webJs,
    int webViewDelayTime = 0,
    int retry = 0,
    String? sourceKey,
    Map<String, String>? sourceInfo,
    String? concurrentRate,
  }) {
    // 书源声明的限流对搜索同样生效，与上游一致（上游所有请求都过 AnalyzeUrl）。
    return SourceRateLimiter(
      sourceKey: sourceKey,
      concurrentRate: concurrentRate,
    ).withLimit(
      () => _fetchUrlInner(
        url: url,
        header: header,
        method: method,
        body: body,
        charset: charset,
        urlHeaders: urlHeaders,
        enabledCookieJar: enabledCookieJar,
        useWebView: useWebView,
        webJs: webJs,
        webViewDelayTime: webViewDelayTime,
        retry: retry,
        sourceInfo: sourceInfo,
      ),
    );
  }

  static Future<({String body, String url})?> _fetchUrlInner({
    required String url,
    String? header,
    String method = 'GET',
    String? body,
    String? charset,
    Map<String, dynamic>? urlHeaders,
    bool enabledCookieJar = false,
    bool useWebView = false,
    String? webJs,
    int webViewDelayTime = 0,
    int retry = 0,
    Map<String, String>? sourceInfo,
  }) async {
    if (!UrlUtils.isHttpUrl(url)) {
      LogHelper.warning('[HTTP] 跳过非 HTTP 请求: $url');
      return null;
    }

    try {
      final headers = SourceHeaderResolver.parse(
        header,
        baseUrl: url,
        variables: {'source': ?sourceInfo},
      );
      // 合并 URL 级别 headers（优先级高于书源 headers）
      if (urlHeaders != null) {
        headers.addAll(urlHeaders);
      }
      final proxy = SourceRequestHeaders.proxyFromMetadata(headers);
      SourceRequestHeaders.applyDefaults(headers);

      // 如果是 POST 请求且未设置 Content-Type，自动设置为 form-urlencoded
      if (method == 'POST' && body != null && body.isNotEmpty) {
        if (!headers.containsKey('Content-Type') &&
            !headers.containsKey('content-type')) {
          final contentType = _inferPostContentType(body);
          headers['Content-Type'] = contentType;
          LogHelper.debug('[HTTP] 自动设置Content-Type: $contentType');
        }
      }

      final requestHeaders = SourceRequestHeaders.withCookie(
        headers: headers,
        url: url,
        enabledCookieJar: enabledCookieJar,
      );

      // 如果使用 WebView 加载
      if (useWebView && WebViewLoader.isChallengeBlocked(url)) {
        // 该站点刚刚证明无头环境过不了安全验证，跳过探测直接走 HTTP。
        LogHelper.warning('WebView 站点无法通过无头安全验证，直接改用 HTTP 请求: $url');
      } else if (useWebView) {
        LogHelper.info('使用 WebView 加载: $url');
        final result = await WebViewLoader.tryLoad(
          url,
          webJs: webJs,
          headers: requestHeaders.map(
            (key, value) => MapEntry(key, value.toString()),
          ),
          proxy: proxy,
          waitForJs: _webViewWaitForJs(webViewDelayTime),
        );

        if (result.success && result.html != null) {
          LogHelper.info('WebView 加载成功');
          // WebViewLoader currently exposes HTML only, not the final URL.
          return (body: result.html!, url: url);
        }

        // 降级：WebView 失败，使用普通 HTTP
        LogHelper.warning('WebView 加载失败: ${result.error}，降级到 HTTP 请求');
        // 继续执行下面的 HTTP 请求
      }

      final options = Options(
        headers: requestHeaders,
        method: method,
        receiveTimeout: const Duration(seconds: 30),
        responseType: ResponseType.bytes,
        validateStatus: (_) => true,
      );

      // 调试：打印请求headers和body
      LogHelper.debug('[HTTP] method: $method');
      LogHelper.debug('[HTTP] headers: $requestHeaders');
      if (method == 'POST') {
        LogHelper.debug('[HTTP] body: $body');
      }

      Response response;
      final dio = proxy == null ? _dio : DioHelper.create(proxy: proxy);
      if (method == 'POST') {
        response = await dio.post(url, data: body, options: options);
      } else {
        response = await dio.get(url, options: options);
      }

      // 调试：打印HTTP响应详情
      LogHelper.debug('[HTTP] 请求URL: $url');
      LogHelper.debug('[HTTP] 状态码: ${response.statusCode}');
      final responseUrl = DioHelper.responseUri(response).toString();
      LogHelper.debug('[HTTP] 最终URL: $responseUrl');
      if ((response.statusCode ?? 0) >= 400) {
        LogHelper.warning('[HTTP] 非成功状态码: ${response.statusCode} | $url');
      }
      if (response.redirects.isNotEmpty) {
        LogHelper.debug(
          '[HTTP] 重定向: ${response.redirects.map((r) => r.location).toList()}',
        );
      }

      final decoded = _decodeResponseData(
        response.data,
        charset: charset,
        contentType: response.headers.value(Headers.contentTypeHeader),
      );
      return decoded == null ? null : (body: decoded, url: responseUrl);
    } catch (e) {
      if (retry > 0) {
        LogHelper.debug('[HTTP] 重试剩余次数: $retry | $url');
        await Future.delayed(const Duration(milliseconds: 500));
        // 递归调 Inner 而非 _fetchUrl：重试要在同一次限流配额内完成。
        // 调外层包装会在配额未释放时再次申请，间隔模式下必然自锁。
        return _fetchUrlInner(
          url: url,
          header: header,
          method: method,
          body: body,
          charset: charset,
          urlHeaders: urlHeaders,
          enabledCookieJar: enabledCookieJar,
          useWebView: useWebView,
          webJs: webJs,
          webViewDelayTime: webViewDelayTime,
          retry: retry - 1,
        );
      }
      final shortUrl = url.length > 100 ? '${url.substring(0, 100)}...' : url;
      LogHelper.warning('请求失败: $shortUrl | $e');
      return null;
    }
  }

  static String _inferPostContentType(String body) {
    final trimmed = body.trimLeft();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      return 'application/json';
    }
    return 'application/x-www-form-urlencoded';
  }

  static Duration _webViewWaitForJs(int delayTimeMs) {
    if (delayTimeMs <= 0) return const Duration(seconds: 2);
    return Duration(milliseconds: 1000 + delayTimeMs);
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

  static String? _sourceResponseCharset(String? charset) {
    final normalized = _normalizeCharset(charset);
    if (normalized == 'utf-8' || normalized == 'utf8') return null;
    return normalized;
  }

  // ignore: unused_element
  static Map<String, dynamic> _parseHeaders(String? header) {
    if (header == null || header.isEmpty) {
      return {};
    }

    // 尝试 JSON 格式
    try {
      final headers = json.decode(header) as Map<String, dynamic>;
      return headers;
    } catch (_) {}

    // 尝试 HTTP 头部格式: Key: Value（每行一个）
    try {
      final headers = <String, dynamic>{};
      for (final line in header.split('\n')) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        final colonIdx = trimmed.indexOf(':');
        if (colonIdx > 0) {
          headers[trimmed.substring(0, colonIdx).trim()] = trimmed
              .substring(colonIdx + 1)
              .trim();
        }
      }
      if (headers.isNotEmpty) return headers;
    } catch (_) {}

    return {};
  }

  static Map<String, String> _sourceToJsMap(BookSource source) {
    return {
      'bookSourceUrl': source.bookSourceUrl,
      'bookSourceName': source.bookSourceName,
      'bookSourceGroup': source.bookSourceGroup ?? '',
      'bookSourceType': '${source.bookSourceType}',
      'bookUrlPattern': source.bookUrlPattern ?? '',
      'header': source.header ?? '',
      'loginUrl': source.loginUrl ?? '',
      'loginUi': source.loginUi ?? '',
      'loginCheckJs': source.loginCheckJs ?? '',
      'jsLib': source.jsLib ?? '',
      'variable': source.variable ?? '',
    };
  }

  @visibleForTesting
  static List<SearchBook> parseSearchBooksForTest({
    required String content,
    required BookSource source,
    required SearchRule searchRule,
  }) {
    return _parseSearchResults(
      content: content,
      source: source,
      searchRule: searchRule,
    ).books;
  }

  @visibleForTesting
  static Map<String, String> parseSearchSourceVariablesForTest({
    required String content,
    required BookSource source,
    required SearchRule searchRule,
  }) {
    return _parseSearchResults(
      content: content,
      source: source,
      searchRule: searchRule,
    ).sourceVariables;
  }

  @visibleForTesting
  static List<SearchBook> parseExploreBooksForTest({
    required String content,
    required BookSource source,
    required ExploreRule exploreRule,
  }) {
    return _parseExploreResults(
      content: content,
      source: source,
      exploreRule: exploreRule,
    ).books;
  }

  @visibleForTesting
  static Map<String, String> parseExploreSourceVariablesForTest({
    required String content,
    required BookSource source,
    required ExploreRule exploreRule,
  }) {
    return _parseExploreResults(
      content: content,
      source: source,
      exploreRule: exploreRule,
    ).sourceVariables;
  }

  static List<String> _bookListCandidates(String bookListRule) {
    final trimmed = bookListRule.trimLeft();
    final isWholeJsRule =
        UrlUtils.isDynamicScriptRule(trimmed) || trimmed.startsWith('+');
    if (isWholeJsRule || !bookListRule.contains('||')) {
      return <String>[bookListRule];
    }

    return bookListRule
        .split('||')
        .map((candidate) => candidate.trim())
        .where((candidate) => candidate.isNotEmpty)
        .toList();
  }

  static _ParsedSearchBooks _parseSearchResults({
    required String content,
    required BookSource source,
    required SearchRule searchRule,
    String? pageUrl,
  }) {
    final results = <SearchBook>[];
    var sourceVariables = <String, String>{};
    final cleanBaseUrl = pageUrl ?? _cleanBaseUrl(source.bookSourceUrl);
    var sourceMap = _sourceToJsMap(source);

    void collectSourceVariables(AnalyzeRule rule) {
      final variables = rule.storedSourceVariables;
      if (variables.isEmpty) return;
      sourceVariables = {...sourceVariables, ...variables};
      sourceMap = {
        ...sourceMap,
        'variable':
            SourceVariableUtils.merge(sourceMap['variable'], variables) ?? '',
      };
    }

    try {
      // 调试：打印搜索规则详情
      LogHelper.debug('[搜索] ${source.bookSourceName} 搜索规则详情:');
      LogHelper.debug('[搜索]   bookListRule: ${searchRule.bookList ?? "(空)"}');
      LogHelper.debug('[搜索]   nameRule: ${searchRule.name ?? "(空)"}');
      LogHelper.debug('[搜索]   authorRule: ${searchRule.author ?? "(空)"}');
      LogHelper.debug('[搜索]   bookUrlRule: ${searchRule.bookUrl ?? "(空)"}');

      // 调试：检查返回内容的根节点类型
      final trimmedContent = content.trim();
      if (trimmedContent.startsWith('{') || trimmedContent.startsWith('[')) {
        LogHelper.debug('[搜索] 内容是JSON格式，长度: ${content.length}');
        try {
          final jsonObj = json.decode(trimmedContent);
          LogHelper.debug('[搜索] JSON根节点类型: ${jsonObj.runtimeType}');

          // 打印根节点内容（截取前500字符）
          final rootStr = json.encode(jsonObj);
          LogHelper.debug(
            '[搜索] JSON根节点内容: ${rootStr.length > 500 ? rootStr.substring(0, 500) : rootStr}',
          );

          // 如果是List，打印第一个元素
          if (jsonObj is List && jsonObj.isNotEmpty) {
            LogHelper.debug('[搜索] List[0]类型: ${jsonObj[0].runtimeType}');
            final firstStr = json.encode(jsonObj[0]);
            LogHelper.debug(
              '[搜索] List[0]内容: ${firstStr.length > 500 ? firstStr.substring(0, 500) : firstStr}',
            );
          }

          // 如果是Map，检查常见字段
          if (jsonObj is Map) {
            LogHelper.debug('[搜索] Map keys: ${jsonObj.keys.toList()}');
            // 检查是否有嵌套的数组
            for (final key in jsonObj.keys) {
              final value = jsonObj[key];
              if (value is List) {
                LogHelper.debug('[搜索] Map.$key 是List, 长度: ${value.length}');
                if (value.isNotEmpty) {
                  LogHelper.debug(
                    '[搜索] Map.$key[0]类型: ${value[0].runtimeType}',
                  );
                  final itemStr = json.encode(value[0]);
                  LogHelper.debug(
                    '[搜索] Map.$key[0]内容: ${itemStr.length > 500 ? itemStr.substring(0, 500) : itemStr}',
                  );
                }
              }
            }
          }
        } catch (e) {
          LogHelper.debug('[搜索] JSON解析失败: $e');
        }
      }

      final rule = AnalyzeRule(baseUrl: cleanBaseUrl);
      rule.setContent(content);
      rule.setSource(sourceMap);

      // 获取搜索规则，支持从发现页规则继承
      String? bookListRule = searchRule.bookList;
      String? nameRule = searchRule.name;
      String? authorRule = searchRule.author;
      String? bookUrlRule = searchRule.bookUrl;
      String? coverUrlRule = searchRule.coverUrl;
      String? introRule = searchRule.intro;

      // 检查是否需要从发现页规则继承
      final exploreRule = source.exploreRule;
      if (exploreRule != null) {
        LogHelper.debug('[搜索] ${source.bookSourceName} 发现页规则:');
        LogHelper.debug(
          '[搜索]   explore.bookList: ${exploreRule.bookList ?? "(空)"}',
        );
        LogHelper.debug('[搜索]   explore.name: ${exploreRule.name ?? "(空)"}');
        LogHelper.debug(
          '[搜索]   explore.author: ${exploreRule.author ?? "(空)"}',
        );

        // Fallback 机制：搜索规则为空时，从发现页规则继承
        if (bookListRule == null || bookListRule.isEmpty) {
          bookListRule = exploreRule.bookList;
          LogHelper.debug('[搜索] bookList规则为空，从发现页继承: $bookListRule');
        }
        if (nameRule == null || nameRule.isEmpty) {
          nameRule = exploreRule.name;
          LogHelper.debug('[搜索] name规则为空，从发现页继承: $nameRule');
        }
        if (authorRule == null || authorRule.isEmpty) {
          authorRule = exploreRule.author;
          LogHelper.debug('[搜索] author规则为空，从发现页继承: $authorRule');
        }
        if (bookUrlRule == null || bookUrlRule.isEmpty) {
          bookUrlRule = exploreRule.bookUrl;
          LogHelper.debug('[搜索] bookUrl规则为空，从发现页继承: $bookUrlRule');
        }
        if (coverUrlRule == null || coverUrlRule.isEmpty) {
          coverUrlRule = exploreRule.coverUrl;
          LogHelper.debug('[搜索] coverUrl规则为空，从发现页继承: $coverUrlRule');
        }
        if (introRule == null || introRule.isEmpty) {
          introRule = exploreRule.intro;
          LogHelper.debug('[搜索] intro规则为空，从发现页继承: $introRule');
        }
      }

      LogHelper.debug('[搜索] ${source.bookSourceName} 最终使用的规则:');
      LogHelper.debug('[搜索]   bookListRule: $bookListRule');
      LogHelper.debug('[搜索]   nameRule: $nameRule');
      LogHelper.debug('[搜索]   authorRule: $authorRule');

      if (bookListRule == null || bookListRule.isEmpty) {
        LogHelper.warning(
          '[搜索] ${source.bookSourceName}: bookList规则为空（已尝试从发现页继承）',
        );
        return _ParsedSearchBooks(sourceVariables: sourceVariables);
      }

      final bookListCandidates = _bookListCandidates(bookListRule);
      var hasMatchedElements = false;

      for (final candidate in bookListCandidates) {
        final bookListElements = rule.getElementHtmlList(candidate);
        collectSourceVariables(rule);
        hasMatchedElements = hasMatchedElements || bookListElements.isNotEmpty;
        LogHelper.info(
          '[搜索] bookList候选 "$candidate" 匹配: ${bookListElements.length}个元素',
        );
        if (bookListElements.isEmpty) continue;

        final candidateResults = <SearchBook>[];
        for (var i = 0; i < bookListElements.length; i++) {
          try {
            final bookRule = AnalyzeRule(baseUrl: cleanBaseUrl);
            bookRule.setContent(bookListElements[i]);
            bookRule.setSource(sourceMap);

            final bookUrl = _extractField(bookRule, bookUrlRule, 'bookUrl');
            final name = _extractField(bookRule, nameRule, 'name');
            final author = _extractField(bookRule, authorRule, 'author');
            final coverUrl = _extractField(bookRule, coverUrlRule, 'coverUrl');
            final intro = _extractField(bookRule, introRule, 'intro');
            final kind = _extractField(bookRule, searchRule.kind, 'kind');
            final lastChapter = _extractField(
              bookRule,
              searchRule.lastChapter,
              'lastChapter',
            );
            collectSourceVariables(bookRule);

            if (i < 3) {
              LogHelper.debug(
                '[搜索] #$i: bookUrl=$bookUrl, name=$name, author=$author',
              );
            }

            if (bookUrl.isNotEmpty && name.isNotEmpty) {
              final absoluteBookUrl = UrlUtils.absolute(bookUrl, cleanBaseUrl);
              final absoluteCoverUrl = UrlUtils.absolute(
                coverUrl,
                cleanBaseUrl,
              );

              candidateResults.add(
                SearchBook(
                  bookUrl: absoluteBookUrl,
                  origin: source.bookSourceUrl,
                  originName: source.bookSourceName,
                  name: name,
                  author: author,
                  coverUrl: absoluteCoverUrl.isNotEmpty
                      ? absoluteCoverUrl
                      : null,
                  intro: intro.isNotEmpty ? intro : null,
                  kind: kind.isNotEmpty ? kind : null,
                  latestChapterTitle: lastChapter.isNotEmpty
                      ? lastChapter
                      : null,
                ),
              );
            }
          } catch (_) {}
        }

        if (candidateResults.isNotEmpty) {
          results.addAll(candidateResults);
          if (candidate != bookListRule) {
            LogHelper.info('[搜索] 使用有效的 bookList 候选规则: $candidate');
          }
          break;
        }
      }

      if (results.isEmpty) {
        // Android's BookList accepts a detail-page response as one result when
        // the source does not declare a dedicated detail URL pattern.
        if (source.bookUrlPattern == null || source.bookUrlPattern!.isEmpty) {
          final directBook = BookInfoService.parseSearchBookFromResponse(
            content: content,
            source: source,
            bookUrl: cleanBaseUrl,
          );
          if (directBook != null) {
            results.add(directBook);
            LogHelper.info(
              '[Search] detail-page response used as a single result: ${source.bookSourceName}',
            );
          }
        }
        if (results.isEmpty) {
          LogHelper.warning(
            !hasMatchedElements
                ? '[Search] bookList did not match: ${source.bookSourceName}, rule=$bookListRule, length=${content.length}'
                : '[Search] bookList matched but no valid name/detail URL was parsed',
          );
        }
      }
    } catch (e) {
      LogHelper.error('搜索解析失败: ${source.bookSourceName}', error: e);
    }

    if (results.isNotEmpty) {
      LogHelper.info('[搜索] ${source.bookSourceName}: ${results.length}个结果');
      for (var i = 0; i < results.length && i < 3; i++) {
        final b = results[i];
        LogHelper.info(
          '  ${i + 1}. ${b.name} | ${b.author} | ${b.latestChapterTitle ?? ""}',
        );
      }
    }
    return _ParsedSearchBooks(books: results, sourceVariables: sourceVariables);
  }

  static String _extractField(
    AnalyzeRule rule,
    String? ruleStr,
    String fieldName,
  ) {
    if (ruleStr == null || ruleStr.isEmpty) return '';

    try {
      final result = rule.getString(ruleStr);
      return result;
    } catch (_) {
      return '';
    }
  }

  static Future<List<SearchBook>> searchBookFromMultipleSources({
    required List<BookSource> sources,
    required String keyword,
    int page = 1,
    Function(BookSource source, List<SearchBook> results)? onSourceComplete,
    Future<void> Function(BookSource source, Map<String, String> variables)?
    onSourceVariablesStored,
    int maxConcurrent = 5,
  }) async {
    LogHelper.searchStart(keyword, sources.length);

    final allResults = <SearchBook>[];
    var successCount = 0;
    var failCount = 0;

    // 过滤有效的书源
    final validSources = sources
        .where(
          (s) => s.enabled && s.searchUrl != null && s.searchUrl!.isNotEmpty,
        )
        .toList();
    Logger.module(
      'network',
      '总书源=${sources.length}, 有效书源=${validSources.length}',
      tag: 'Network',
    );

    // 使用并发限速器执行搜索
    final limiter = ConcurrentRateLimiter(maxConcurrent: maxConcurrent);
    final futures = validSources
        .map(
          (source) => limiter.run(() async {
            try {
              final results = await searchBook(
                source: source,
                keyword: keyword,
                page: page,
                onSourceVariablesStored: (variables) async {
                  await onSourceVariablesStored?.call(source, variables);
                },
              );
              if (results.isNotEmpty) {
                successCount++;
                onSourceComplete?.call(source, results);
              }
              return results;
            } catch (e) {
              failCount++;
              LogHelper.searchSourceFailed(source.bookSourceName, e);
              return <SearchBook>[];
            }
          }),
        )
        .toList();

    final resultsList = await Future.wait(futures);
    for (final results in resultsList) {
      allResults.addAll(results);
    }

    LogHelper.searchComplete(allResults.length);
    LogHelper.info(
      '搜索统计: 成功=$successCount, 失败=$failCount, 总结果=${allResults.length}',
    );

    return allResults;
  }

  /// 发现页：从书源的 exploreUrl 获取书籍列表
  static Future<List<SearchBook>> exploreBooks({
    required BookSource source,
    int page = 1,
    String? exploreUrl,
    Future<void> Function(Map<String, String> variables)?
    onSourceVariablesStored,
  }) async {
    try {
      final urlToUse = exploreUrl ?? source.exploreUrl;
      if (urlToUse == null || urlToUse.isEmpty) return [];

      // JSON 数组格式的 exploreUrl 不能直接请求，需要指定具体 URL
      if (urlToUse.trim().startsWith('[')) return [];

      final exploreRule = source.effectiveExploreRule;
      if (exploreRule == null) {
        LogHelper.warning(
          '[发现] ${source.bookSourceName}: 无可用规则 (ruleExplore和ruleSearch都为空)',
        );
        return [];
      }

      if (!SourceJsLibrary.isActiveFor(source.bookSourceUrl, source.jsLib)) {
        return await SourceJsLibrary.run(
          sourceKey: source.bookSourceUrl,
          jsLib: source.jsLib,
          action: () => exploreBooks(
            source: source,
            page: page,
            exploreUrl: exploreUrl,
            onSourceVariablesStored: onSourceVariablesStored,
          ),
        );
      }

      final rawUrl = urlToUse;

      final parsed = _parseLegadoUrl(
        rawUrl,
        source.bookSourceUrl,
        variables: {'page': page, 'source': _sourceToJsMap(source)},
      );
      final url = parsed['url'] as String;
      if (!UrlUtils.isHttpUrl(url)) {
        if (_isDynamicExploreScript(url)) {
          LogHelper.warning(
            '[发现] ${source.bookSourceName}: 动态 @js 发现页暂未完整支持，已跳过 HTTP 请求',
          );
        }
        return [];
      }
      final method = parsed['method'] as String;
      final body = parsed['body'] as String?;
      final charset = parsed['charset'] as String?;
      final urlHeaders = parsed['headers'] as Map<String, dynamic>?;
      final useWebView = parsed['webView'] as bool? ?? false;
      final retry = parsed['retry'] as int? ?? 0;
      final webJs = parsed['webJs'] as String?;
      final bodyJs = parsed['bodyJs'] as String?;
      final webViewDelayTime = parsed['webViewDelayTime'] as int? ?? 0;

      final logUrl = url.length > 200 ? '${url.substring(0, 200)}...' : url;
      LogHelper.debug('发现页请求: $logUrl');
      final fetched = await _fetchUrl(
        url: url,
        header: source.header,
        method: method,
        body: body,
        charset: charset ?? _sourceResponseCharset(source.charset),
        urlHeaders: urlHeaders,
        enabledCookieJar: source.enabledCookieJar == true,
        useWebView: useWebView,
        webJs: webJs,
        webViewDelayTime: webViewDelayTime,
        retry: retry,
        sourceKey: source.bookSourceUrl,
        sourceInfo: _sourceToJsMap(source),
        concurrentRate: source.concurrentRate,
      );
      var response = fetched?.body;
      final responseUrl = fetched?.url ?? url;
      if (response != null) {
        response = await _applyBodyJs(
          bodyJs: bodyJs,
          response: response,
          responseUrl: responseUrl,
          source: source,
          charset: charset ?? _sourceResponseCharset(source.charset),
          variables: {'page': page},
        );
      }
      if (response == null) {
        LogHelper.warning('[发现] ${source.bookSourceName}: 请求返回空');
        return [];
      }
      LogHelper.info(
        '[发现] ${source.bookSourceName}: 获取HTML ${response.length}字符',
      );

      if (LogConfig.isDebugEnabled(DebugFlags.webHtmlKey)) {
        try {
          final debugDir = 'debug_web_html';
          if (!Directory(debugDir).existsSync()) {
            Directory(debugDir).createSync(recursive: true);
          }
          final safeName = source.bookSourceName.replaceAll(
            RegExp(r'[^\w]'),
            '_',
          );
          final fileName = '$debugDir/${safeName}_explore_$page.html';
          File(fileName).writeAsStringSync(response);
          LogHelper.debug(
            '[发现] HTML响应已保存到: $fileName',
            module: DebugFlags.webHtmlKey,
          );
        } catch (e) {
          LogHelper.debug('[发现] 保存HTML响应失败: $e', module: DebugFlags.webHtmlKey);
        }
      }

      if (_isLoginRequiredResponse(
        source: source,
        url: responseUrl,
        body: response,
      )) {
        return [];
      }

      final parsedResults = _parseExploreResults(
        content: response,
        source: source,
        exploreRule: exploreRule,
        pageUrl: responseUrl,
      );
      await onSourceVariablesStored?.call(parsedResults.sourceVariables);
      return parsedResults.books;
    } catch (e, stackTrace) {
      LogHelper.error(
        '发现页加载失败: ${source.bookSourceName}',
        error: e,
        stackTrace: stackTrace,
      );
      return [];
    }
  }

  static _ParsedSearchBooks _parseExploreResults({
    required String content,
    required BookSource source,
    required ExploreRule exploreRule,
    String? pageUrl,
  }) {
    final results = <SearchBook>[];
    var sourceVariables = <String, String>{};
    final cleanBaseUrl = pageUrl ?? _cleanBaseUrl(source.bookSourceUrl);
    var sourceMap = _sourceToJsMap(source);

    void collectSourceVariables(AnalyzeRule rule) {
      final variables = rule.storedSourceVariables;
      if (variables.isEmpty) return;
      sourceVariables = {...sourceVariables, ...variables};
      sourceMap = {
        ...sourceMap,
        'variable':
            SourceVariableUtils.merge(sourceMap['variable'], variables) ?? '',
      };
    }

    try {
      final rule = AnalyzeRule(baseUrl: cleanBaseUrl);
      rule.setContent(content);
      rule.setSource(sourceMap);

      final bookListRule = exploreRule.bookList;
      if (bookListRule == null || bookListRule.isEmpty) {
        LogHelper.warning('[发现] bookList规则为空');
        return _ParsedSearchBooks(sourceVariables: sourceVariables);
      }
      LogHelper.info('[发现] bookList规则: $bookListRule');

      final bookListCandidates = _bookListCandidates(bookListRule);
      var hasMatchedElements = false;

      for (final candidate in bookListCandidates) {
        final bookListElements = rule.getElementHtmlList(candidate);
        collectSourceVariables(rule);
        hasMatchedElements = hasMatchedElements || bookListElements.isNotEmpty;
        LogHelper.info(
          '[发现] bookList候选 "$candidate" 匹配: ${bookListElements.length}个元素',
        );
        if (bookListElements.isEmpty) continue;

        final candidateResults = <SearchBook>[];
        for (var i = 0; i < bookListElements.length; i++) {
          final bookElement = bookListElements[i];
          try {
            final bookRule = AnalyzeRule(baseUrl: cleanBaseUrl);
            bookRule.setContent(bookElement);
            bookRule.setSource(sourceMap);

            final bookUrl = _extractField(
              bookRule,
              exploreRule.bookUrl,
              'bookUrl',
            );
            final name = _extractField(bookRule, exploreRule.name, 'name');
            final author = _extractField(
              bookRule,
              exploreRule.author,
              'author',
            );
            final coverUrl = _extractField(
              bookRule,
              exploreRule.coverUrl,
              'coverUrl',
            );
            final intro = _extractField(bookRule, exploreRule.intro, 'intro');
            final kind = _extractField(bookRule, exploreRule.kind, 'kind');
            final lastChapter = _extractField(
              bookRule,
              exploreRule.lastChapter,
              'lastChapter',
            );
            collectSourceVariables(bookRule);

            if (i < 3) {
              LogHelper.info(
                '[发现] #${i + 1}: name="$name" | author="$author" | url="$bookUrl"',
              );
            }

            if (bookUrl.isNotEmpty && name.isNotEmpty) {
              final absoluteBookUrl = UrlUtils.absolute(bookUrl, cleanBaseUrl);
              final absoluteCoverUrl = UrlUtils.absolute(
                coverUrl,
                cleanBaseUrl,
              );

              candidateResults.add(
                SearchBook(
                  bookUrl: absoluteBookUrl,
                  origin: source.bookSourceUrl,
                  originName: source.bookSourceName,
                  name: name,
                  author: author,
                  coverUrl: absoluteCoverUrl.isNotEmpty
                      ? absoluteCoverUrl
                      : null,
                  intro: intro.isNotEmpty ? intro : null,
                  kind: kind.isNotEmpty ? kind : null,
                  latestChapterTitle: lastChapter.isNotEmpty
                      ? lastChapter
                      : null,
                ),
              );
            }
          } catch (_) {}
        }

        if (candidateResults.isNotEmpty) {
          results.addAll(candidateResults);
          if (candidate != bookListRule) {
            LogHelper.info('[发现] 使用有效的 bookList 候选规则: $candidate');
          }
          break;
        }
      }

      if (results.isEmpty) {
        LogHelper.warning(
          !hasMatchedElements
              ? '[发现] bookList未匹配, HTML前200字符: ${content.length > 200 ? content.substring(0, 200) : content}'
              : '[发现] bookList已匹配元素，但未解析出有效书名和详情地址',
        );
      }
    } catch (e) {
      LogHelper.error('发现页解析失败: ${source.bookSourceName}', error: e);
    }

    if (results.isNotEmpty) {
      LogHelper.info('[发现] ${source.bookSourceName}: ${results.length}本书');
      for (var i = 0; i < results.length && i < 3; i++) {
        final b = results[i];
        LogHelper.info('  ${i + 1}. ${b.name} | ${b.author}');
      }
    }
    return _ParsedSearchBooks(books: results, sourceVariables: sourceVariables);
  }

  static bool _isLoginRequiredResponse({
    required BookSource source,
    required String url,
    required String body,
  }) {
    return SourceLoginCheckEvaluator.isLoginRequiredHttpResponse(
      source: source,
      url: url,
      body: body,
    );
  }
}
