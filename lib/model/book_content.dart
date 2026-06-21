import 'package:dio/dio.dart';
import 'package:crypto/crypto.dart';
import 'package:html/parser.dart' as html_parser;
import 'dart:convert';
import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../utils/url_utils.dart';
import '../data/entities/book_source.dart';
import '../data/entities/rule/content_rule.dart';
import '../data/dao/cache_dao.dart';
import '../analyzer/analyze_rule.dart';
import '../utils/logger.dart';
import '../utils/image_url_extractor.dart';
import '../loader/web_view_loader.dart';
import 'dio_helper.dart';

class BookContentService {
  static final Dio _dio = DioHelper.create();

  /// 正在进行中的请求（防止同一章节并发重复请求）
  static final Map<String, Future<String?>> _inflightRequests = {};

  /// 生成正文缓存 key
  static String _cacheKey(String bookUrl, String chapterUrl) {
    final hash = md5.convert(utf8.encode('$bookUrl|$chapterUrl')).toString().substring(0, 12);
    return 'content_$hash';
  }

  /// 获取章节内容（支持持久化缓存）
  /// [cacheDao] 传入时启用缓存；[forceRefresh] 为 true 时跳过缓存
  static Future<String?> getContent({
    required BookSource source,
    required Book book,
    required BookChapter chapter,
    CacheDao? cacheDao,
    bool forceRefresh = false,
  }) async {
    LogHelper.info('获取章节内容: chapter=${chapter.title}, url=${chapter.url}');

    // 检查缓存
    if (cacheDao != null && !forceRefresh) {
      final key = _cacheKey(book.bookUrl, chapter.url);
      final cached = await cacheDao.getCacheValue(key);
      if (cached != null) {
        LogHelper.info('[正文缓存] 命中持久化缓存: ${chapter.title} (${cached.length} 字符)');
        return cached;
      }
    }

    // 请求去重：如果同一章节已在请求中，等待其结果
    final inflightKey = '${book.bookUrl}|${chapter.url}';
    if (_inflightRequests.containsKey(inflightKey)) {
      LogHelper.debug('等待已有请求完成: ${chapter.title}');
      return _inflightRequests[inflightKey];
    }

    final future = _fetchContent(
      source: source,
      book: book,
      chapter: chapter,
      cacheDao: cacheDao,
    );

    _inflightRequests[inflightKey] = future;
    try {
      return await future;
    } finally {
      _inflightRequests.remove(inflightKey);
    }
  }

  static Future<String?> _fetchContent({
    required BookSource source,
    required Book book,
    required BookChapter chapter,
    CacheDao? cacheDao,
  }) async {
    final contentRule = source.contentRule;
    if (contentRule == null) {
      LogHelper.warning('书源未配置 ContentRule: ${source.bookSourceUrl}');
      return null;
    }

    LogHelper.debug('ContentRule: content=${contentRule.content}, nextContentUrl=${contentRule.nextContentUrl}');

    // 构建 book/chapter Map 供 JS 规则使用
    final bookMap = _bookToJsMap(book);
    final chapterMap = _chapterToJsMap(chapter);

    // 解析章节 URL 中的 webView 参数
    final parsedChapterUrl = _parseChapterUrl(chapter.url);
    final useWebView = parsedChapterUrl['webView'] as bool;
    final cleanChapterUrl = parsedChapterUrl['url'] as String;

    final contentParts = <String>[];
    var currentUrl = cleanChapterUrl;
    var pageCount = 0;
    const maxPages = 10;

    while (currentUrl.isNotEmpty && pageCount < maxPages) {
      pageCount++;
      LogHelper.debug('获取内容第 $pageCount 页: $currentUrl (webView=$useWebView)');

      try {
        String? response;

        if (useWebView) {
          // 使用 WebView 加载（JS 动态渲染的页面）
          LogHelper.info('[WebView] 使用 WebView 加载: $currentUrl');
          response = await WebViewLoader.load(currentUrl);
        } else {
          // 普通 HTTP 请求
          response = await _fetchUrl(
            url: currentUrl,
            header: source.header,
          );
        }

        if (response == null) {
          LogHelper.warning('内容页面响应为空: $currentUrl');
          break;
        }

        LogHelper.networkResponse(currentUrl, 200, response.length);

        final pageContent = _parseContent(
          content: response,
          contentRule: contentRule,
          baseUrl: currentUrl,
          bookMap: bookMap,
          chapterMap: chapterMap,
        );

        if (pageContent.isNotEmpty) {
          contentParts.add(pageContent);
          LogHelper.debug('解析到内容: ${pageContent.length} 字符');
        }

        // 检查是否有下一页内容
        final nextUrls = _getNextContentUrls(
          content: response,
          contentRule: contentRule,
          baseUrl: currentUrl,
        );

        if (nextUrls.isEmpty) {
          LogHelper.debug('没有更多内容页');
          break;
        }

        if (nextUrls.length == 1) {
          // 单个URL，继续循环
          final nextUrl = nextUrls.first;
          if (nextUrl == currentUrl) break;
          LogHelper.debug('存在下一页内容: $nextUrl');
          currentUrl = nextUrl;
        } else {
          // URL数组，依次请求并拼接内容
          LogHelper.debug('存在多个内容URL: ${nextUrls.length} 个');
          for (final url in nextUrls) {
            if (url == currentUrl) continue;
            try {
              final extraResponse = await _fetchUrl(url: url, header: source.header);
              if (extraResponse != null) {
                final extraContent = _parseContent(
                  content: extraResponse,
                  contentRule: contentRule,
                  baseUrl: url,
                  bookMap: bookMap,
                  chapterMap: chapterMap,
                );
                if (extraContent.isNotEmpty) {
                  contentParts.add(extraContent);
                  LogHelper.debug('数组URL内容: $url (${extraContent.length} 字符)');
                }
              }
            } catch (e) {
              LogHelper.warning('数组URL请求失败: $url', error: e);
            }
          }
          break;  // URL数组处理完毕后不再继续翻页
        }
      } catch (e, stackTrace) {
        LogHelper.error('获取内容页失败: $currentUrl', error: e, stackTrace: stackTrace);
        break;
      }
    }

    if (contentParts.isEmpty) {
      LogHelper.warning('未获取到内容');
      return null;
    }

    final fullContent = contentParts.join('\n\n');
    LogHelper.info('内容获取完成: ${fullContent.length} 字符, $pageCount 页');

    // 写入持久化缓存（永不过期）
    if (cacheDao != null && fullContent.isNotEmpty) {
      final key = _cacheKey(book.bookUrl, cleanChapterUrl);
      await cacheDao.saveCache(key, fullContent, 0);  // deadline=0 永不过期
      LogHelper.debug('[正文缓存] 已写入: ${chapter.title} (${fullContent.length} 字符)');
    }

    return fullContent;
  }

  static const _defaultUA = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 Safari/604.1';

  static final Map<String, dynamic> _defaultHeaders = {
    'User-Agent': _defaultUA,
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
    'Accept-Encoding': 'gzip, deflate',
    'Connection': 'keep-alive',
  };

  static Future<String?> _fetchUrl({
    required String url,
    String? header,
  }) async {
    try {
      final headers = Map<String, dynamic>.from(_defaultHeaders);
      // 合并书源自定义 headers
      final customHeaders = _parseHeaders(header);
      headers.addAll(customHeaders);
      LogHelper.debug('请求头: $headers');

      final options = Options(
        headers: headers,
        receiveTimeout: const Duration(seconds: 30),
      );

      LogHelper.networkRequest('GET', url);
      final response = await _dio.get(url, options: options);

      LogHelper.debug('HTTP响应状态码: ${response.statusCode}');

      return response.data?.toString();
    } catch (e, stackTrace) {
      LogHelper.networkError(url, e);
      LogHelper.error('HTTP请求失败', error: e, stackTrace: stackTrace);
      return null;
    }
  }

  static Map<String, dynamic> _parseHeaders(String? header) {
    if (header == null || header.isEmpty) {
      LogHelper.debug('请求头为空');
      return {};
    }

    try {
      final headers = <String, dynamic>{};
      for (final line in header.split('\n')) {
        final parts = line.split(':');
        if (parts.length >= 2) {
          headers[parts[0].trim()] = parts.sublist(1).join(':').trim();
        }
      }
      LogHelper.debug('解析请求头成功: $headers');
      return headers;
    } catch (e) {
      LogHelper.warning('解析请求头失败: $header', error: e);
      return {};
    }
  }

  static String _parseContent({
    required String content,
    required ContentRule contentRule,
    required String baseUrl,
    Map<String, String>? bookMap,
    Map<String, String>? chapterMap,
  }) {
    try {
      LogHelper.debug('开始解析内容，长度: ${content.length}');

      final rule = AnalyzeRule(baseUrl: baseUrl);
      rule.setContent(content);

      // 注入 book/chapter 对象供 JS 规则使用
      if (bookMap != null) rule.setBook(bookMap);
      if (chapterMap != null) rule.setChapter(chapterMap);

      final contentRuleStr = contentRule.content;
      if (contentRuleStr == null || contentRuleStr.isEmpty) {
        LogHelper.warning('内容规则为空');
        return '';
      }

      LogHelper.debug('解析内容，规则: $contentRuleStr');
      final result = rule.getString(contentRuleStr);

      LogHelper.debug('[正文] 解析结果长度: ${result.length}');

      // 清理 HTML 标签，保留纯文本
      var cleaned = result;
      if (cleaned.contains('<') && cleaned.contains('>')) {
        cleaned = _stripHtmlTags(cleaned);
        LogHelper.debug('[正文] 清理HTML后长度: ${cleaned.length}');
      }

      // ===== 临时禁用替换规则，用于测试 =====
      // final replaceRegex = contentRule.replaceRegex;
      // if (replaceRegex != null && replaceRegex.isNotEmpty && result.isNotEmpty) {
      //   // 逐行过滤逻辑...
      // }
      // ===== 临时禁用结束 =====

      LogHelper.debug('内容解析完成: ${cleaned.length} 字符');
      return cleaned;
    } catch (e, stackTrace) {
      LogHelper.error('解析内容失败', error: e, stackTrace: stackTrace);
      return '';
    }
  }

  /// 获取下一页内容URL列表，支持单个URL和URL数组格式
  static List<String> _getNextContentUrls({
    required String content,
    required ContentRule contentRule,
    required String baseUrl,
  }) {
    if (contentRule.nextContentUrl == null || contentRule.nextContentUrl!.isEmpty) {
      LogHelper.debug('未配置 nextContentUrl 规则');
      return [];
    }

    final ruleStr = contentRule.nextContentUrl!;

    try {
      LogHelper.debug('解析下一页内容URL，规则: $ruleStr');

      final rule = AnalyzeRule(baseUrl: baseUrl);
      rule.setContent(content);

      // 检查是否为 JSON 数组格式
      if (ruleStr.startsWith('[') && ruleStr.endsWith(']')) {
        try {
          final urls = (json.decode(ruleStr) as List<dynamic>)
              .map((e) => e.toString())
              .where((u) => u.isNotEmpty)
              .map((u) => _getAbsoluteUrl(u, baseUrl))
              .toList();
          LogHelper.debug('从数组获取下一页URL: ${urls.length} 个');
          return urls;
        } catch (e) {
          LogHelper.warning('解析URL数组失败: $ruleStr', error: e);
        }
      }

      // 单个URL
      final nextUrl = rule.getString(ruleStr, isUrl: true);

      if (nextUrl.isEmpty) {
        LogHelper.debug('下一页内容URL为空');
        return [];
      }

      final absoluteUrl = _getAbsoluteUrl(nextUrl, baseUrl);
      LogHelper.debug('下一页内容URL: $absoluteUrl');

      return [absoluteUrl];
    } catch (e, stackTrace) {
      LogHelper.error('解析下一页内容URL失败', error: e, stackTrace: stackTrace);
      return [];
    }
  }

  static String _getAbsoluteUrl(String url, String baseUrl) {
    return UrlUtils.absolute(url, baseUrl);
  }

  /// 将 Book 对象转为 Map，供 JS 中 book.xxx 访问
  static Map<String, String> _bookToJsMap(Book book) {
    return {
      'bookUrl': book.bookUrl,
      'tocUrl': book.tocUrl,
      'origin': book.origin,
      'originName': book.originName,
      'name': book.name,
      'author': book.author,
      'kind': book.kind ?? '',
      'customTag': book.customTag ?? '',
      'coverUrl': book.coverUrl ?? '',
      'customCoverUrl': book.customCoverUrl ?? '',
      'intro': book.intro ?? '',
      'customIntro': book.customIntro ?? '',
      'charset': book.charset ?? '',
      'type': '${book.type}',
      'group': '${book.group}',
      'latestChapterTitle': book.latestChapterTitle ?? '',
      'latestChapterTime': '${book.latestChapterTime}',
      'lastCheckTime': '${book.lastCheckTime}',
      'lastCheckCount': '${book.lastCheckCount}',
      'totalChapterNum': '${book.totalChapterNum}',
      'durChapterTitle': book.durChapterTitle ?? '',
      'durChapterIndex': '${book.durChapterIndex}',
      'durChapterPos': '${book.durChapterPos}',
      'durChapterTime': '${book.durChapterTime}',
      'canUpdate': '${book.canUpdate}',
      'order': '${book.order}',
      'originOrder': '${book.originOrder}',
      'variable': book.variable ?? '',
    };
  }

  /// 将 BookChapter 对象转为 Map，供 JS 中 chapter.xxx 访问
  static Map<String, String> _chapterToJsMap(BookChapter chapter) {
    return {
      'url': chapter.url,
      'title': chapter.title,
      'baseUrl': chapter.baseUrl,
      'bookUrl': chapter.bookUrl,
      'index': '${chapter.index}',
      'resourceUrl': chapter.resourceUrl ?? '',
      'tag': chapter.tag ?? '',
      'start': chapter.start != null ? '${chapter.start}' : '',
      'end': chapter.end != null ? '${chapter.end}' : '',
      'variable': chapter.variable ?? '',
    };
  }

  /// 解析章节 URL 中的 webView 参数
  /// 格式: https://example.com/chapter/1,{"webView":true}
  /// 返回: {'url': 'https://example.com/chapter/1', 'webView': true}
  static Map<String, dynamic> _parseChapterUrl(String rawUrl) {
    final braceIdx = rawUrl.indexOf(',{');
    if (braceIdx > 0) {
      final url = rawUrl.substring(0, braceIdx).trim();
      final jsonPart = rawUrl.substring(braceIdx + 1).trim();
      try {
        final options = json.decode(jsonPart) as Map<String, dynamic>;
        final useWebView = options['webView'] == true || options['webView'] == 'true';
        if (useWebView) {
          LogHelper.debug('[WebView] 检测到 webView 参数: $rawUrl');
        }
        return {'url': url, 'webView': useWebView};
      } catch (_) {
        // JSON 解析失败，返回原始 URL
      }
    }
    return {'url': rawUrl.trim(), 'webView': false};
  }

  /// 清理 HTML 标签，保留纯文本
  static String _stripHtmlTags(String html) {
    try {
      final document = html_parser.parse(html);
      document.querySelectorAll('script, style, noscript').forEach((e) => e.remove());
      final text = document.body?.text ?? '';
      if (text.isNotEmpty) {
        return text.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
      }
      LogHelper.warning('[HTML清理] html包解析返回空文本，使用降级正则');
    } catch (e) {
      LogHelper.warning('[HTML清理] html包解析异常: $e，使用降级正则');
    }

    // 降级正则清理
    LogHelper.debug('[HTML清理] 降级正则清理，原始HTML长度: ${html.length}');
    var cleaned = html;

    // 移除 script 标签
    final scriptRemoved = cleaned.replaceAll(RegExp(r'<script[^>]*>.*?</script>', dotAll: true, caseSensitive: false), '');
    if (scriptRemoved.length != cleaned.length) {
      LogHelper.debug('[HTML清理] 移除了 ${cleaned.length - scriptRemoved.length} 字符的script标签');
      cleaned = scriptRemoved;
    }

    // 移除 style 标签
    final styleRemoved = cleaned.replaceAll(RegExp(r'<style[^>]*>.*?</style>', dotAll: true, caseSensitive: false), '');
    if (styleRemoved.length != cleaned.length) {
      LogHelper.debug('[HTML清理] 移除了 ${cleaned.length - styleRemoved.length} 字符的style标签');
      cleaned = styleRemoved;
    }

    // 将 <br> 转换为换行
    final brConverted = cleaned.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
    if (brConverted != cleaned) {
      LogHelper.debug('[HTML清理] 转换了 <br> 标签为换行');
      cleaned = brConverted;
    }

    // 移除其他 HTML 标签
    final tagRemoved = cleaned.replaceAll(RegExp(r'<[^>]+>'), '');
    if (tagRemoved.length != cleaned.length) {
      LogHelper.debug('[HTML清理] 移除了 ${cleaned.length - tagRemoved.length} 字符的其他HTML标签');
      cleaned = tagRemoved;
    }

    // 解码 HTML 实体
    cleaned = cleaned
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");

    // 清理多余空行
    final result = cleaned.replaceAll(RegExp(r'\n\s*\n'), '\n\n').trim();
    LogHelper.debug('[HTML清理] 降级正则清理完成，最终长度: ${result.length}');
    return result;
  }

  /// 获取漫画章节图片列表
  /// 用于漫画书源 (bookSourceType == 2)
  static Future<List<String>> getChapterImages({
    required BookSource source,
    required Book book,
    required BookChapter chapter,
    CacheDao? cacheDao,
    bool forceRefresh = false,
  }) async {
    LogHelper.info('获取漫画章节图片: chapter=${chapter.title}, url=${chapter.url}');

    // 如果已有缓存的图片 URL，直接返回
    if (chapter.imageUrls.isNotEmpty && !forceRefresh) {
      LogHelper.info('[漫画] 使用已缓存的图片 URL: ${chapter.imageUrls.length} 张');
      return chapter.imageUrls;
    }

    final contentRule = source.contentRule;
    if (contentRule == null) {
      LogHelper.warning('书源未配置 ContentRule: ${source.bookSourceUrl}');
      return [];
    }

    // 解析章节 URL 中的 webView 参数
    final parsedChapterUrl = _parseChapterUrl(chapter.url);
    final useWebView = parsedChapterUrl['webView'] as bool;
    final cleanChapterUrl = parsedChapterUrl['url'] as String;

    try {
      String? response;

      if (useWebView) {
        LogHelper.info('[漫画][WebView] 使用 WebView 加载: $cleanChapterUrl');
        response = await WebViewLoader.load(cleanChapterUrl);
      } else {
        response = await _fetchUrl(
          url: cleanChapterUrl,
          header: source.header,
        );
      }

      if (response == null) {
        LogHelper.warning('漫画页面响应为空: $cleanChapterUrl');
        return [];
      }

      // 使用内容规则提取内容（保留 HTML）
      final rule = AnalyzeRule(baseUrl: cleanChapterUrl);
      rule.setContent(response);

      // 注入 book/chapter 对象供 JS 规则使用
      rule.setBook(_bookToJsMap(book));
      rule.setChapter(_chapterToJsMap(chapter));

      final contentRuleStr = contentRule.content;
      String htmlContent;
      if (contentRuleStr != null && contentRuleStr.isNotEmpty) {
        htmlContent = rule.getString(contentRuleStr);
      } else {
        htmlContent = response;
      }

      // 提取图片 URL
      final imageUrls = ImageUrlExtractor.extractFromHtml(
        htmlContent,
        cleanChapterUrl,
      );

      LogHelper.info('[漫画] 提取到 ${imageUrls.length} 张图片');
      return imageUrls;
    } catch (e, stackTrace) {
      LogHelper.error('获取漫画图片失败', error: e, stackTrace: stackTrace);
      return [];
    }
  }

  /// 检查书源是否为漫画类型
  static bool isMangaSource(BookSource source) {
    return source.bookSourceType == 2;
  }

  /// 检查书籍是否为漫画类型
  static bool isMangaBook(Book book) {
    return book.type == 64; // BookType.image = 64
  }
}
