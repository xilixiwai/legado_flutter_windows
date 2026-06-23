import 'dart:convert';
import 'package:dio/dio.dart';
import '../data/entities/search_book.dart';
import '../data/entities/book_source.dart';
import '../data/entities/rule/search_rule.dart';
import '../utils/url_utils.dart';
import '../data/entities/rule/explore_rule.dart';
import '../analyzer/analyze_rule.dart';
import '../analyzer/analyze_url.dart';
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
      // 替换关键词和页码（支持复杂表达式）
      var rawUrl = source.searchUrl!
          .replaceAll('{{key}}', Uri.encodeComponent(keyword));

      // 处理 <,{{page}}> 特殊格式（page=1 时输出空字符串）
      rawUrl = _processSpecialPageFormat(rawUrl, page);

      // 处理 {{...}} 页码表达式
      rawUrl = _processPageExpressions(rawUrl, page);

      Logger.module('network', '搜索请求: ${source.bookSourceName}, url=$rawUrl', tag: 'Network');

      // 解析 Legado URL 格式: /path,{body, method}
      final parsed = _parseLegadoUrl(rawUrl, source.bookSourceUrl);
      final fullUrl = parsed['url'] as String;
      final method = parsed['method'] as String;
      final body = parsed['body'] as String?;
      final urlHeaders = parsed['headers'] as Map<String, dynamic>?;
      final useWebView = parsed['webView'] as bool? ?? false;

      final response = await _fetchUrl(
        url: fullUrl,
        header: source.header,
        method: method,
        body: body,
        urlHeaders: urlHeaders,
        useWebView: useWebView,
      );

      if (response == null) {
        Logger.warning('书源 ${source.bookSourceName}: 响应为null', tag: 'Search');
        return [];
      }
      Logger.module('network', '搜索响应: ${source.bookSourceName}, 长度=${response.length}', tag: 'Network');

      final searchRule = source.searchRule;
      if (searchRule == null) {
        Logger.warning('书源 ${source.bookSourceName}: searchRule为null', tag: 'Search');
        return [];
      }

      return _parseSearchResults(
        content: response,
        source: source,
        searchRule: searchRule,
      );
    } catch (e, stackTrace) {
      LogHelper.error('[搜索] ${source.bookSourceName} 异常', error: e, stackTrace: stackTrace);
      return [];
    }
  }

  static const _defaultHeaders = {
    'User-Agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 Safari/604.1 Edg/149.0.0.0',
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
  static Map<String, dynamic> _parseLegadoUrl(String raw, String bookSourceUrl) {
    String url;
    String method = 'GET';
    String? body;
    String? charset;
    Map<String, dynamic>? urlHeaders;
    bool useWebView = false;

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
    if (!url.startsWith('http')) {
      final cleanBase = _cleanBaseUrl(bookSourceUrl);
      final baseUri = Uri.tryParse(cleanBase);
      final origin = baseUri != null ? '${baseUri.scheme}://${baseUri.host}' : cleanBase;
      url = '$origin${url.startsWith('/') ? '' : '/'}$url';
    }

    return {'url': url, 'method': method, 'body': body, 'charset': charset, 'headers': urlHeaders, 'webView': useWebView};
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
    Map<String, dynamic>? urlHeaders, // URL 级别 headers
    bool useWebView = false, // 是否使用 WebView 加载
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
      if (!headers.containsKey('User-Agent') && !headers.containsKey('user-agent')) {
        headers.addAll(_defaultHeaders);
      }

      final options = Options(
        headers: headers,
        method: method,
        receiveTimeout: const Duration(seconds: 30),
      );

      Response response;
      if (method == 'POST') {
        response = await _dio.post(url, data: body, options: options);
      } else {
        response = await _dio.get(url, options: options);
      }

      return response.data?.toString();
    } catch (e) {
      final shortUrl = url.length > 100 ? '${url.substring(0, 100)}...' : url;
      LogHelper.warning('请求失败: $shortUrl | $e');
      return null;
    }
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
          headers[trimmed.substring(0, colonIdx).trim()] = trimmed.substring(colonIdx + 1).trim();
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
      final rule = AnalyzeRule(baseUrl: cleanBaseUrl);
      rule.setContent(content);

      final bookListRule = searchRule.bookList;
      if (bookListRule == null || bookListRule.isEmpty) {
        LogHelper.warning('[搜索] ${source.bookSourceName}: bookList规则为空');
        return [];
      }

      final bookListElements = rule.getStringList(bookListRule);
      if (bookListElements.isEmpty) {
        LogHelper.warning('[搜索] ${source.bookSourceName}: bookList规则未匹配 (${bookListRule}), HTML长度=${content.length}');
        // 输出响应前500字符辅助调试
        final preview = content.length > 500 ? content.substring(0, 500) : content;
        LogHelper.debug('[搜索] 响应预览: $preview');
      } else {
        LogHelper.info('[搜索] ${source.bookSourceName}: bookList匹配 ${bookListElements.length} 个元素');
      }

      for (var i = 0; i < bookListElements.length; i++) {
        try {
          final bookRule = AnalyzeRule(baseUrl: cleanBaseUrl);
          bookRule.setContent(bookListElements[i]);

          final bookUrl = _extractField(bookRule, searchRule.bookUrl, 'bookUrl');
          final name = _extractField(bookRule, searchRule.name, 'name');
          final author = _extractField(bookRule, searchRule.author, 'author');
          final coverUrl = _extractField(bookRule, searchRule.coverUrl, 'coverUrl');
          final intro = _extractField(bookRule, searchRule.intro, 'intro');
          final kind = _extractField(bookRule, searchRule.kind, 'kind');
          final lastChapter = _extractField(bookRule, searchRule.lastChapter, 'lastChapter');

          // 前3条详细日志，帮助定位解析问题
          if (i < 3) {
            LogHelper.debug('[搜索] #$i: bookUrl=$bookUrl, name=$name, author=$author');
          }

          if (bookUrl.isNotEmpty && name.isNotEmpty) {
            // 补全相对 URL
            final absoluteBookUrl = UrlUtils.absolute(bookUrl, cleanBaseUrl);
            final absoluteCoverUrl = UrlUtils.absolute(coverUrl, cleanBaseUrl);

            results.add(SearchBook(
              bookUrl: absoluteBookUrl,
              origin: source.bookSourceUrl,
              originName: source.bookSourceName,
              name: name,
              author: author,
              coverUrl: absoluteCoverUrl.isNotEmpty ? absoluteCoverUrl : null,
              intro: intro.isNotEmpty ? intro : null,
              kind: kind.isNotEmpty ? kind : null,
              latestChapterTitle: lastChapter.isNotEmpty ? lastChapter : null,
            ));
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
        LogHelper.info('  ${i + 1}. ${b.name} | ${b.author} | ${b.latestChapterTitle ?? ""}');
      }
    }
    return results;
  }

  static String _extractField(AnalyzeRule rule, String? ruleStr, String fieldName) {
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
    final validSources = sources.where((s) =>
        s.enabled && s.searchUrl != null && s.searchUrl!.isNotEmpty
    ).toList();
    Logger.module('network', '总书源=${sources.length}, 有效书源=${validSources.length}', tag: 'Network');

    // 使用并发限速器执行搜索
    final limiter = ConcurrentRateLimiter(maxConcurrent: maxConcurrent);
    final futures = validSources.map((source) =>
      limiter.run(() async {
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
      })
    ).toList();

    final resultsList = await Future.wait(futures);
    for (final results in resultsList) {
      allResults.addAll(results);
    }

    LogHelper.searchComplete(allResults.length);
    LogHelper.info('搜索统计: 成功=$successCount, 失败=$failCount, 总结果=${allResults.length}');

    return allResults;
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
        LogHelper.warning('[发现] ${source.bookSourceName}: 无可用规则 (ruleExplore和ruleSearch都为空)');
        return [];
      }

      final rawUrl = AnalyzeUrl.buildExploreUrl(
        exploreUrl: urlToUse,
        page: page,
      );

      // 相对路径转绝对 URL
      String url;
      if (rawUrl.startsWith('http')) {
        url = rawUrl;
      } else {
        final cleanBase = _cleanBaseUrl(source.bookSourceUrl);
        final baseUri = Uri.tryParse(cleanBase);
        final origin = baseUri != null ? '${baseUri.scheme}://${baseUri.host}' : cleanBase;
        url = '$origin${rawUrl.startsWith('/') ? '' : '/'}$rawUrl';
      }

      final logUrl = url.length > 200 ? '${url.substring(0, 200)}...' : url;
      LogHelper.debug('发现页请求: $logUrl');
      final response = await _fetchUrl(url: url, header: source.header);
      if (response == null) {
        LogHelper.warning('[发现] ${source.bookSourceName}: 请求返回空');
        return [];
      }
      LogHelper.info('[发现] ${source.bookSourceName}: 获取HTML ${response.length}字符');

      return _parseExploreResults(
        content: response,
        source: source,
        exploreRule: exploreRule,
      );
    } catch (e, stackTrace) {
      LogHelper.error('发现页加载失败: ${source.bookSourceName}', error: e, stackTrace: stackTrace);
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

      final bookListElements = rule.getStringList(bookListRule);
      LogHelper.info('[发现] bookList匹配: ${bookListElements.length}个元素');
      if (bookListElements.isEmpty) {
        LogHelper.warning('[发现] bookList未匹配, HTML前200字符: ${content.length > 200 ? content.substring(0, 200) : content}');
        return [];
      }

      for (var i = 0; i < bookListElements.length; i++) {
        final bookElement = bookListElements[i];
        try {
          final bookRule = AnalyzeRule(baseUrl: cleanBaseUrl);
          bookRule.setContent(bookElement);

          final bookUrl = _extractField(bookRule, exploreRule.bookUrl, 'bookUrl');
          final name = _extractField(bookRule, exploreRule.name, 'name');
          final author = _extractField(bookRule, exploreRule.author, 'author');
          final coverUrl = _extractField(bookRule, exploreRule.coverUrl, 'coverUrl');
          final intro = _extractField(bookRule, exploreRule.intro, 'intro');
          final kind = _extractField(bookRule, exploreRule.kind, 'kind');
          final lastChapter = _extractField(bookRule, exploreRule.lastChapter, 'lastChapter');

          // 前3条打印详细日志
          if (i < 3) {
            LogHelper.info('[发现] #${i + 1}: name="$name" | author="$author" | url="$bookUrl"');
          }

          if (bookUrl.isNotEmpty && name.isNotEmpty) {
            // 补全相对 URL
            final absoluteBookUrl = UrlUtils.absolute(bookUrl, cleanBaseUrl);
            final absoluteCoverUrl = UrlUtils.absolute(coverUrl, cleanBaseUrl);

            results.add(SearchBook(
              bookUrl: absoluteBookUrl,
              origin: source.bookSourceUrl,
              originName: source.bookSourceName,
              name: name,
              author: author,
              coverUrl: absoluteCoverUrl.isNotEmpty ? absoluteCoverUrl : null,
              intro: intro.isNotEmpty ? intro : null,
              kind: kind.isNotEmpty ? kind : null,
              latestChapterTitle: lastChapter.isNotEmpty ? lastChapter : null,
            ));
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
