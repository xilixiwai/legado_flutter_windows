import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:charset/charset.dart';
import '../data/entities/search_book.dart';
import '../data/entities/book_source.dart';
import '../data/entities/rule/search_rule.dart';
import '../utils/url_utils.dart';
import '../data/entities/rule/explore_rule.dart';
import '../analyzer/analyze_rule.dart';
import '../analyzer/js_runtime.dart';
import '../utils/logger.dart';
import 'concurrent_rate_limiter.dart';
import 'dio_helper.dart';
import '../loader/web_view_loader.dart';

class WebBook {
  static final Dio _dio = DioHelper.create();

  static Future<List<SearchBook>> searchBook({
    required BookSource source,
    required String keyword,
    int page = 1,
    int? pageSize,
  }) async {
    if (source.searchUrl == null || source.searchUrl!.isEmpty) {
      return [];
    }

    try {
      // 调试：打印原始搜索URL
      LogHelper.debug('[搜索] 原始searchUrl: ${source.searchUrl}');
      LogHelper.debug('[搜索] keyword: $keyword');
      LogHelper.debug('[搜索] keyword编码: ${Uri.encodeComponent(keyword)}');

      // 替换关键词和页码（支持复杂表达式）
      var rawUrl = source.searchUrl!;
      rawUrl = _replaceKeyword(rawUrl, keyword);

      // 处理 <,{{page}}> 特殊格式（page=1 时输出空字符串）
      rawUrl = _restoreEncodedTemplateMarkers(rawUrl);
      rawUrl = _processSpecialPageFormat(rawUrl, page);

      // 处理 {{...}} 页码表达式
      rawUrl = _processPageExpressions(rawUrl, page);

      LogHelper.debug('[搜索] 替换后rawUrl: $rawUrl');
      Logger.module(
        'network',
        '搜索请求: ${source.bookSourceName}, url=$rawUrl',
        tag: 'Network',
      );

      // 解析 Legado URL 格式: /path,{body, method}
      final parsed = _parseLegadoUrl(
        rawUrl,
        source.bookSourceUrl,
        variables: {'key': keyword, 'page': page},
      );
      final fullUrl = parsed['url'] as String;
      final method = parsed['method'] as String;
      final body = parsed['body'] as String?;
      final charset = parsed['charset'] as String?;
      final urlHeaders = parsed['headers'] as Map<String, dynamic>?;
      final useWebView = parsed['webView'] as bool? ?? false;
      final retry = parsed['retry'] as int? ?? 0;
      final bodyJs = parsed['bodyJs'] as String?;

      // 调试：打印请求详情
      LogHelper.debug('[搜索] 解析后URL: $fullUrl');
      LogHelper.debug('[搜索] method: $method');
      LogHelper.debug('[搜索] body: $body');

      var response = await _fetchUrl(
        url: fullUrl,
        header: source.header,
        method: method,
        body: body,
        charset: charset ?? _sourceResponseCharset(source.charset),
        urlHeaders: urlHeaders,
        useWebView: useWebView,
        retry: retry,
      );
      if (response != null) {
        response = await _applyBodyJs(
          bodyJs: bodyJs,
          response: response,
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
        final debugDir = 'debug_search';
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

      return _parseSearchResults(
        content: response,
        source: source,
        searchRule: searchRule,
      );
    } catch (e, stackTrace) {
      LogHelper.error(
        '[搜索] ${source.bookSourceName} 异常',
        error: e,
        stackTrace: stackTrace,
      );
      return [];
    }
  }

  static const _defaultHeaders = {
    'User-Agent':
        'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 Safari/604.1 Edg/149.0.0.0',
  };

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
    String url;
    String method = 'GET';
    String? body;
    String? charset;
    Map<String, dynamic>? urlHeaders;
    bool useWebView = false;
    int retry = 0;
    String? bodyJs;
    String? js;

    // 查找 JSON 部分（以 },{ 开头的逗号分隔）
    final braceIdx = raw.indexOf(',{');
    if (braceIdx > 0) {
      url = raw.substring(0, braceIdx).trim();
      final jsonPart = raw.substring(braceIdx + 1).trim();
      try {
        final options = json.decode(jsonPart) as Map<String, dynamic>;
        method = (options['method']?.toString() ?? 'GET').toUpperCase();
        body = options['body']?.toString();
        charset = options['charset']?.toString();
        retry = _parseRetry(options['retry']);
        bodyJs = options['bodyJs']?.toString();
        js = options['js']?.toString();
        if (options['headers'] is Map) {
          urlHeaders = Map<String, dynamic>.from(options['headers'] as Map);
        }
        // 解析 webView 参数
        if (options.containsKey('webView')) {
          final webView = options['webView'];
          useWebView = webView == true || webView == 'true';
        }
      } catch (_) {}
    } else {
      url = raw.trim();
    }

    // 相对路径转绝对 URL
    if (js != null && js.isNotEmpty) {
      final jsUrl = _executeUrlJs(js, url, variables);
      if (jsUrl != null && jsUrl.isNotEmpty) {
        url = jsUrl;
      }
    }

    if (!url.startsWith('http')) {
      final cleanBase = _cleanBaseUrl(bookSourceUrl);
      final baseUri = Uri.tryParse(cleanBase);
      final origin = baseUri != null
          ? '${baseUri.scheme}://${baseUri.host}'
          : cleanBase;
      url = '$origin${url.startsWith('/') ? '' : '/'}$url';
    }

    return {
      'url': url,
      'method': method,
      'body': body,
      'charset': charset,
      'headers': urlHeaders,
      'webView': useWebView,
      'retry': retry,
      'bodyJs': bodyJs,
    };
  }

  static int _parseRetry(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value < 0 ? 0 : value;
    return int.tryParse(value.toString()) ?? 0;
  }

  static bool _isDynamicExploreScript(String rawUrl) {
    final lower = rawUrl.trimLeft().toLowerCase();
    return lower.startsWith('@js:') || lower.startsWith('<js>');
  }

  static String? _executeUrlJs(
    String js,
    String currentUrl,
    Map<String, dynamic> variables,
  ) {
    final runtime = JsRuntime.acquire();
    try {
      final globals = <String, dynamic>{...variables, 'result': currentUrl};
      final result = runtime.evaluateWithContext(js, globals: globals);
      final value = result?.toString();
      if (value == null ||
          value.isEmpty ||
          value.contains('ReferenceError') ||
          value.contains('SyntaxError') ||
          value.contains('TypeError')) {
        return null;
      }
      return value;
    } catch (e) {
      LogHelper.warning('[URL] js 执行失败', error: e);
      return null;
    } finally {
      JsRuntime.release(runtime);
    }
  }

  static Future<String> _applyBodyJs({
    required String? bodyJs,
    required String response,
    required BookSource source,
    required String? charset,
    required Map<String, dynamic> variables,
  }) async {
    if (bodyJs == null || bodyJs.trim().isEmpty) return response;

    final ajaxCache = <String, String>{};
    final requestedUrls = <String>{};

    String runBodyJs() {
      final runtime = JsRuntime.acquire();
      try {
        final globals = <String, dynamic>{...variables, 'result': response};
        final result = runtime.evaluateWithContext(
          bodyJs,
          globals: globals,
          onAjax: (url) {
            if (url.isEmpty) return '';
            requestedUrls.add(url);
            return ajaxCache[url] ?? '';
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
      } catch (e) {
        LogHelper.warning('[URL] bodyJs 执行失败', error: e);
        return response;
      } finally {
        JsRuntime.release(runtime);
      }
    }

    var transformed = runBodyJs();
    for (final ajaxUrl in requestedUrls) {
      if (ajaxCache.containsKey(ajaxUrl)) continue;
      final ajaxResponse = await _fetchUrl(
        url: ajaxUrl,
        header: source.header,
        charset: charset,
      );
      if (ajaxResponse != null) {
        ajaxCache[ajaxUrl] = ajaxResponse;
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

  /// 处理 <,{{page}}> 特殊格式
  /// 当 page == 1 时，输出空字符串
  /// 否则输出逗号和页码
  static String _processSpecialPageFormat(String url, int page) {
    // 匹配 <,{{page}}> 或 <,{{page-1}}> 等格式
    final pattern = RegExp(r'<,?\s*\{\{([^}]+)\}\}>');
    return url.replaceAllMapped(pattern, (match) {
      final expr = match.group(1) ?? '';
      final value = _evaluatePageExpression(expr, page);
      if (value == 1 || value == 0) {
        return ''; // page=1 或 page=0 时输出空
      }
      return value.toString();
    });
  }

  /// 处理 {{...}} 页码表达式
  /// 支持: {{page}}, {{page-1}}, {{page+1}}, {{(page-1)*20}}, {{page*20}} 等
  static String _processPageExpressions(String url, int page) {
    // 匹配 {{...}} 表达式
    final pattern = RegExp(r'\{\{([^}]+)\}\}');
    return url.replaceAllMapped(pattern, (match) {
      final expr = match.group(1) ?? '';
      final value = _evaluatePageExpression(expr, page);
      return value.toString();
    });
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

  /// 计算页码表达式
  /// 支持: page, page-1, page+1, (page-1)*20, page*20, page/2 等
  static num _evaluatePageExpression(String expr, int page) {
    // 替换 page 为实际值
    var processed = expr.replaceAll('page', page.toString());

    try {
      // 简单的算术表达式计算
      // 支持: +, -, *, /, ()
      return _calculate(processed);
    } catch (e) {
      // 计算失败，返回原始值
      return page;
    }
  }

  /// 简单的算术表达式计算器
  static num _calculate(String expr) {
    // 移除空格
    expr = expr.replaceAll(' ', '');

    // 处理括号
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

  /// 计算简单表达式（无括号）
  static num _calculateSimple(String expr) {
    // 处理负号
    if (expr.startsWith('-')) {
      expr = '0$expr';
    }

    // 分割数字和运算符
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

    // 先处理乘除
    var i = 0;
    while (i < operators.length) {
      if (operators[i] == '*' || operators[i] == '/') {
        final left = numbers[i];
        final right = numbers[i + 1];
        num result;
        if (operators[i] == '*') {
          result = left * right;
        } else {
          result = right != 0 ? left / right : 0;
        }
        numbers[i] = result;
        numbers.removeAt(i + 1);
        operators.removeAt(i);
      } else {
        i++;
      }
    }

    // 再处理加减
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

  static Future<String?> _fetchUrl({
    required String url,
    String? header,
    String method = 'GET',
    String? body,
    String? charset,
    Map<String, dynamic>? urlHeaders, // URL 级别 headers
    bool useWebView = false, // 是否使用 WebView 加载
    int retry = 0,
  }) async {
    try {
      // 如果使用 WebView 加载
      if (useWebView) {
        LogHelper.info('使用 WebView 加载: $url');
        final result = await WebViewLoader.tryLoad(url);

        if (result.success && result.html != null) {
          LogHelper.info('WebView 加载成功');
          return result.html;
        }

        // 降级：WebView 失败，使用普通 HTTP
        LogHelper.warning('WebView 加载失败: ${result.error}，降级到 HTTP 请求');
        // 继续执行下面的 HTTP 请求
      }

      final headers = _parseHeaders(header);
      // 合并 URL 级别 headers（优先级高于书源 headers）
      if (urlHeaders != null) {
        headers.addAll(urlHeaders);
      }
      if (!headers.containsKey('User-Agent') &&
          !headers.containsKey('user-agent')) {
        headers.addAll(_defaultHeaders);
      }
      headers.putIfAbsent(
        'Accept',
        () => 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      );
      headers.putIfAbsent('Cache-Control', () => 'no-cache');
      headers.putIfAbsent('Connection', () => 'Keep-Alive');

      // 如果是 POST 请求且未设置 Content-Type，自动设置为 form-urlencoded
      if (method == 'POST' && body != null && body.isNotEmpty) {
        if (!headers.containsKey('Content-Type') &&
            !headers.containsKey('content-type')) {
          headers['Content-Type'] = 'application/x-www-form-urlencoded';
          LogHelper.debug(
            '[HTTP] 自动设置Content-Type: application/x-www-form-urlencoded',
          );
        }
      }

      final options = Options(
        headers: headers,
        method: method,
        receiveTimeout: const Duration(seconds: 30),
        responseType: ResponseType.bytes,
        validateStatus: (_) => true,
      );

      // 调试：打印请求headers和body
      LogHelper.debug('[HTTP] method: $method');
      LogHelper.debug('[HTTP] headers: $headers');
      if (method == 'POST') {
        LogHelper.debug('[HTTP] body: $body');
      }

      Response response;
      if (method == 'POST') {
        response = await _dio.post(url, data: body, options: options);
      } else {
        response = await _dio.get(url, options: options);
      }

      // 调试：打印HTTP响应详情
      LogHelper.debug('[HTTP] 请求URL: $url');
      LogHelper.debug('[HTTP] 状态码: ${response.statusCode}');
      LogHelper.debug('[HTTP] 最终URL: ${response.realUri}');
      if ((response.statusCode ?? 0) >= 400) {
        LogHelper.warning('[HTTP] 非成功状态码: ${response.statusCode} | $url');
      }
      if (response.redirects.isNotEmpty) {
        LogHelper.debug(
          '[HTTP] 重定向: ${response.redirects.map((r) => r.location).toList()}',
        );
      }

      return _decodeResponseData(
        response.data,
        charset: charset,
        contentType: response.headers.value(Headers.contentTypeHeader),
      );
    } catch (e) {
      if (retry > 0) {
        LogHelper.debug('[HTTP] 重试剩余次数: $retry | $url');
        await Future.delayed(const Duration(milliseconds: 500));
        return _fetchUrl(
          url: url,
          header: header,
          method: method,
          body: body,
          charset: charset,
          urlHeaders: urlHeaders,
          useWebView: useWebView,
          retry: retry - 1,
        );
      }
      final shortUrl = url.length > 100 ? '${url.substring(0, 100)}...' : url;
      LogHelper.warning('请求失败: $shortUrl | $e');
      return null;
    }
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

  static List<SearchBook> _parseSearchResults({
    required String content,
    required BookSource source,
    required SearchRule searchRule,
  }) {
    final results = <SearchBook>[];
    final cleanBaseUrl = _cleanBaseUrl(source.bookSourceUrl);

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
        return [];
      }

      final bookListElements = rule.getElementHtmlList(bookListRule);
      if (bookListElements.isEmpty) {
        LogHelper.warning(
          '[搜索] ${source.bookSourceName}: bookList规则未匹配 ($bookListRule), HTML长度=${content.length}',
        );

        // 调试：检查是否是JSON格式
        final trimmedContent = content.trim();
        if (trimmedContent.startsWith('{') || trimmedContent.startsWith('[')) {
          LogHelper.debug('[搜索] 内容是JSON格式，bookList规则: $bookListRule');
        }

        // 调试：检查HTML中的目标元素
        if (trimmedContent.startsWith('<')) {
          LogHelper.debug('[搜索] 内容是HTML格式');

          // 检查规则中的class是否存在
          final classMatch = RegExp(r'\.(\w+)').firstMatch(bookListRule);
          if (classMatch != null) {
            final className = classMatch.group(1)!;
            final exists = content.contains(className);
            LogHelper.debug('[搜索] 规则中的class "$className" 是否存在: $exists');

            // 统计出现次数
            if (exists) {
              final count = RegExp(className).allMatches(content).length;
              LogHelper.debug('[搜索] class "$className" 出现次数: $count');
            }
          }

          // 打印页面中所有class（便于对比）
          final classRegex = RegExp(r'class="([^"]*)"');
          final allClasses = classRegex
              .allMatches(content)
              .map((m) => m.group(1))
              .where((c) => c != null && c.isNotEmpty)
              .toSet()
              .take(30)
              .toList();
          LogHelper.debug('[搜索] 页面中的class列表: $allClasses');

          // 打印HTML尾部内容（看搜索结果区域）
          final tailLength = content.length > 1000 ? 1000 : content.length;
          LogHelper.debug(
            '[搜索] HTML尾部$tailLength字符:\n${content.substring(content.length - tailLength)}',
          );
        }
      } else {
        LogHelper.info(
          '[搜索] ${source.bookSourceName}: bookList匹配 ${bookListElements.length} 个元素',
        );
        // 调试：打印第一个匹配元素的内容
        if (bookListElements.isNotEmpty) {
          final firstElement = bookListElements.first;
          LogHelper.debug(
            '[搜索] bookList[0]内容: ${firstElement.length > 300 ? firstElement.substring(0, 300) : firstElement}',
          );

          // 尝试解析为JSON，打印keys和items长度
          try {
            final jsonObj = json.decode(firstElement);
            if (jsonObj is Map) {
              LogHelper.debug(
                '[搜索] bookList[0] keys: ${jsonObj.keys.toList()}',
              );
              // 检查是否有items字段
              for (final key in [
                'items',
                'books',
                'rows',
                'list',
                'dataList',
              ]) {
                if (jsonObj.containsKey(key) && jsonObj[key] is List) {
                  LogHelper.debug(
                    '[搜索] bookList[0].$key 长度: ${(jsonObj[key] as List).length}',
                  );
                }
              }
            }
          } catch (e) {
            // 不是JSON格式，忽略
          }
        }
      }

      for (var i = 0; i < bookListElements.length; i++) {
        try {
          final bookRule = AnalyzeRule(baseUrl: cleanBaseUrl);
          bookRule.setContent(bookListElements[i]);

          // 使用继承后的规则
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

          // 前3条详细日志，帮助定位解析问题
          if (i < 3) {
            LogHelper.debug(
              '[搜索] #$i: bookUrl=$bookUrl, name=$name, author=$author',
            );
          }

          if (bookUrl.isNotEmpty && name.isNotEmpty) {
            // 补全相对 URL
            final absoluteBookUrl = UrlUtils.absolute(bookUrl, cleanBaseUrl);
            final absoluteCoverUrl = UrlUtils.absolute(coverUrl, cleanBaseUrl);

            results.add(
              SearchBook(
                bookUrl: absoluteBookUrl,
                origin: source.bookSourceUrl,
                originName: source.bookSourceName,
                name: name,
                author: author,
                coverUrl: absoluteCoverUrl.isNotEmpty ? absoluteCoverUrl : null,
                intro: intro.isNotEmpty ? intro : null,
                kind: kind.isNotEmpty ? kind : null,
                latestChapterTitle: lastChapter.isNotEmpty ? lastChapter : null,
              ),
            );
          }
        } catch (_) {}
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
    return results;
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

  static String _replaceKeyword(String url, String keyword) {
    final encoded = Uri.encodeComponent(keyword);
    return url
        .replaceAll('{{key}}', encoded)
        .replaceAll('{key}', encoded)
        .replaceAll('{{keyword}}', encoded)
        .replaceAll('{keyword}', encoded);
  }

  /// 发现页：从书源的 exploreUrl 获取书籍列表
  static Future<List<SearchBook>> exploreBooks({
    required BookSource source,
    int page = 1,
    String? exploreUrl,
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

      var rawUrl = _restoreEncodedTemplateMarkers(urlToUse);
      rawUrl = _processSpecialPageFormat(rawUrl, page);
      rawUrl = _processPageExpressions(rawUrl, page);
      if (_isDynamicExploreScript(rawUrl)) {
        LogHelper.warning(
          '[发现] ${source.bookSourceName}: 动态 @js 发现页暂未完整支持，已跳过 HTTP 请求',
        );
        return [];
      }

      final parsed = _parseLegadoUrl(
        rawUrl,
        source.bookSourceUrl,
        variables: {'page': page},
      );
      final url = parsed['url'] as String;
      final method = parsed['method'] as String;
      final body = parsed['body'] as String?;
      final charset = parsed['charset'] as String?;
      final urlHeaders = parsed['headers'] as Map<String, dynamic>?;
      final useWebView = parsed['webView'] as bool? ?? false;
      final retry = parsed['retry'] as int? ?? 0;
      final bodyJs = parsed['bodyJs'] as String?;

      final logUrl = url.length > 200 ? '${url.substring(0, 200)}...' : url;
      LogHelper.debug('发现页请求: $logUrl');
      var response = await _fetchUrl(
        url: url,
        header: source.header,
        method: method,
        body: body,
        charset: charset ?? _sourceResponseCharset(source.charset),
        urlHeaders: urlHeaders,
        useWebView: useWebView,
        retry: retry,
      );
      if (response != null) {
        response = await _applyBodyJs(
          bodyJs: bodyJs,
          response: response,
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

      return _parseExploreResults(
        content: response,
        source: source,
        exploreRule: exploreRule,
      );
    } catch (e, stackTrace) {
      LogHelper.error(
        '发现页加载失败: ${source.bookSourceName}',
        error: e,
        stackTrace: stackTrace,
      );
      return [];
    }
  }

  static List<SearchBook> _parseExploreResults({
    required String content,
    required BookSource source,
    required ExploreRule exploreRule,
  }) {
    final results = <SearchBook>[];
    final cleanBaseUrl = _cleanBaseUrl(source.bookSourceUrl);

    try {
      final rule = AnalyzeRule(baseUrl: cleanBaseUrl);
      rule.setContent(content);

      final bookListRule = exploreRule.bookList;
      if (bookListRule == null || bookListRule.isEmpty) {
        LogHelper.warning('[发现] bookList规则为空');
        return [];
      }
      LogHelper.info('[发现] bookList规则: $bookListRule');

      final bookListElements = rule.getElementHtmlList(bookListRule);
      LogHelper.info('[发现] bookList匹配: ${bookListElements.length}个元素');
      if (bookListElements.isEmpty) {
        LogHelper.warning(
          '[发现] bookList未匹配, HTML前200字符: ${content.length > 200 ? content.substring(0, 200) : content}',
        );
        return [];
      }

      for (var i = 0; i < bookListElements.length; i++) {
        final bookElement = bookListElements[i];
        try {
          final bookRule = AnalyzeRule(baseUrl: cleanBaseUrl);
          bookRule.setContent(bookElement);

          final bookUrl = _extractField(
            bookRule,
            exploreRule.bookUrl,
            'bookUrl',
          );
          final name = _extractField(bookRule, exploreRule.name, 'name');
          final author = _extractField(bookRule, exploreRule.author, 'author');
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

          // 前3条打印详细日志
          if (i < 3) {
            LogHelper.info(
              '[发现] #${i + 1}: name="$name" | author="$author" | url="$bookUrl"',
            );
          }

          if (bookUrl.isNotEmpty && name.isNotEmpty) {
            // 补全相对 URL
            final absoluteBookUrl = UrlUtils.absolute(bookUrl, cleanBaseUrl);
            final absoluteCoverUrl = UrlUtils.absolute(coverUrl, cleanBaseUrl);

            results.add(
              SearchBook(
                bookUrl: absoluteBookUrl,
                origin: source.bookSourceUrl,
                originName: source.bookSourceName,
                name: name,
                author: author,
                coverUrl: absoluteCoverUrl.isNotEmpty ? absoluteCoverUrl : null,
                intro: intro.isNotEmpty ? intro : null,
                kind: kind.isNotEmpty ? kind : null,
                latestChapterTitle: lastChapter.isNotEmpty ? lastChapter : null,
              ),
            );
          }
        } catch (_) {}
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
    return results;
  }
}
