import 'package:dio/dio.dart';
import '../data/entities/book.dart';
import '../data/entities/book_source.dart';
import '../data/entities/search_book.dart';
import '../data/entities/rule/book_info_rule.dart';
import '../utils/url_utils.dart';
import '../analyzer/analyze_rule.dart';
import '../utils/logger.dart';

class BookInfoService {
  static final Dio _dio = Dio();

  static Future<Book?> getBookInfo({
    required BookSource source,
    required String bookUrl,
  }) async {
    LogHelper.bookInfoStart(bookUrl, source.bookSourceName);

    try {
      LogHelper.networkRequest('GET', bookUrl);
      final response = await _fetchUrl(
        url: bookUrl,
        header: source.header,
      );

      if (response == null) {
        LogHelper.bookInfoFetchFailed(bookUrl, 'Response is null');
        return null;
      }

      LogHelper.bookInfoFetchSuccess(response.length);
      LogHelper.debug('页面内容前500字符: ${response.substring(0, response.length > 500 ? 500 : response.length)}');

      final bookInfoRule = source.bookInfoRule;
      if (bookInfoRule == null) {
        LogHelper.warning('书源未配置 bookInfoRule: ${source.bookSourceUrl}');
        return null;
      }

      LogHelper.bookInfoParseStart(source.bookSourceName);
      LogHelper.debug('BookInfoRule: name=${bookInfoRule.name}, author=${bookInfoRule.author}, coverUrl=${bookInfoRule.coverUrl}');

      return _parseBookInfo(
        content: response,
        source: source,
        bookUrl: bookUrl,
        bookInfoRule: bookInfoRule,
      );
    } catch (e, stackTrace) {
      LogHelper.bookInfoFetchFailed(bookUrl, e);
      LogHelper.error('获取书籍详情异常', error: e, stackTrace: stackTrace);
      return null;
    }
  }

  static Future<Book?> getBookInfoFromSearchBook({
    required BookSource source,
    required SearchBook searchBook,
  }) async {
    LogHelper.info('从搜索结果获取书籍详情: name=${searchBook.name}, url=${searchBook.bookUrl}');

    final book = await getBookInfo(
      source: source,
      bookUrl: searchBook.bookUrl,
    );

    if (book != null) {
      LogHelper.bookInfoParseSuccess(book.name);
      return book;
    }

    // 如果获取详情失败，使用搜索结果构造 Book
    LogHelper.bookInfoFallbackToSearchBook(searchBook.name);
    return Book(
      bookUrl: searchBook.bookUrl,
      tocUrl: searchBook.bookUrl,
      origin: searchBook.origin,
      originName: searchBook.originName,
      name: searchBook.name,
      author: searchBook.author,
      kind: searchBook.kind,
      coverUrl: searchBook.coverUrl,
      intro: searchBook.intro,
      type: searchBook.type,
      latestChapterTitle: searchBook.latestChapterTitle,
    );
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

      final response = await _dio.get(url, options: options);

      LogHelper.networkResponse(url, response.statusCode ?? 0, response.data?.toString().length ?? 0);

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
      final headers = Map<String, dynamic>.fromEntries(
        RegExp(r'(\w+):\s*(.+)')
            .allMatches(header)
            .map((m) => MapEntry(m.group(1)!, m.group(2)!)),
      );
      LogHelper.debug('解析请求头成功: $headers');
      return headers;
    } catch (e) {
      LogHelper.warning('解析请求头失败: $header', error: e);
      return {};
    }
  }

  static Book? _parseBookInfo({
    required String content,
    required BookSource source,
    required String bookUrl,
    required BookInfoRule bookInfoRule,
  }) {
    try {
      LogHelper.debug('开始解析书籍信息，内容长度: ${content.length}');

      final rule = AnalyzeRule(baseUrl: bookUrl);
      rule.setContent(content);

      LogHelper.debug('设置解析内容完成，开始提取字段');

      // 解析各个字段
      final name = _extractField(rule, bookInfoRule.name, 'name');
      final author = _extractField(rule, bookInfoRule.author, 'author');
      final coverUrl = _extractField(rule, bookInfoRule.coverUrl, 'coverUrl');
      final intro = _extractField(rule, bookInfoRule.intro, 'intro');
      final kind = _extractField(rule, bookInfoRule.kind, 'kind');
      final wordCount = _extractField(rule, bookInfoRule.wordCount, 'wordCount');
      final lastChapter = _extractField(rule, bookInfoRule.lastChapter, 'lastChapter');
      final tocUrl = _extractField(rule, bookInfoRule.tocUrl, 'tocUrl');

      LogHelper.debug('字段提取完成:');
      LogHelper.debug('  name=$name');
      LogHelper.debug('  author=$author');
      LogHelper.debug('  coverUrl=$coverUrl');
      LogHelper.debug('  intro=${intro.length > 100 ? intro.substring(0, 100) + '...' : intro}');
      LogHelper.debug('  kind=$kind');
      LogHelper.debug('  wordCount=$wordCount');
      LogHelper.debug('  lastChapter=$lastChapter');
      LogHelper.debug('  tocUrl=$tocUrl');

      // 补全相对 URL
      final absoluteTocUrl = UrlUtils.absolute(tocUrl, bookUrl);
      final absoluteCoverUrl = UrlUtils.absolute(coverUrl, bookUrl);

      final book = Book(
        bookUrl: bookUrl,
        tocUrl: absoluteTocUrl.isNotEmpty ? absoluteTocUrl : bookUrl,
        origin: source.bookSourceUrl,
        originName: source.bookSourceName,
        name: name.isNotEmpty ? name : '未知书名',
        author: author.isNotEmpty ? author : '未知作者',
        coverUrl: absoluteCoverUrl.isNotEmpty ? absoluteCoverUrl : null,
        intro: intro.isNotEmpty ? intro : null,
        kind: kind.isNotEmpty ? kind : null,
        wordCount: wordCount.isNotEmpty ? wordCount : null,
        latestChapterTitle: lastChapter.isNotEmpty ? lastChapter : null,
      );

      LogHelper.bookInfoParseSuccess(book.name);
      return book;
    } catch (e, stackTrace) {
      LogHelper.bookInfoParseFailed(e, stackTrace);
      return null;
    }
  }

  static String _extractField(AnalyzeRule rule, String? ruleStr, String fieldName) {
    if (ruleStr == null || ruleStr.isEmpty) {
      LogHelper.bookInfoFieldEmpty(fieldName);
      return '';
    }

    LogHelper.debug('提取字段 $fieldName, 原始规则: $ruleStr');

    // 处理 Legado 模板语法 {{@@selector@attr##regex##replacement}}
    String cleanRule = ruleStr;
    if (ruleStr.startsWith('{{') && ruleStr.endsWith('}}')) {
      cleanRule = ruleStr.substring(2, ruleStr.length - 2);
      // 去掉开头的 @@
      if (cleanRule.startsWith('@@')) {
        cleanRule = cleanRule.substring(2);
      }
      LogHelper.debug('模板语法解析后: $cleanRule');
    }

    try {
      final result = rule.getString(cleanRule);

      if (result.isEmpty) {
        LogHelper.warning('字段 $fieldName 解析结果为空, 规则: $cleanRule');
      } else {
        LogHelper.bookInfoFieldParsed(fieldName, result.length > 100 ? result.substring(0, 100) + '...' : result);
      }

      return result;
    } catch (e, stackTrace) {
      LogHelper.error('字段 $fieldName 解析失败', error: e, stackTrace: stackTrace);
      return '';
    }
  }

  static Future<List<BookSource>> findAlternativeSources({
    required String bookName,
    required String author,
    required List<BookSource> allSources,
  }) async {
    LogHelper.info('查找替代书源: book=$bookName, author=$author, sources=${allSources.length}');

    final alternatives = <BookSource>[];

    for (final source in allSources) {
      if (!source.enabled) {
        LogHelper.debug('跳过禁用的书源: ${source.bookSourceName}');
        continue;
      }
      if (source.searchUrl == null || source.searchUrl!.isEmpty) {
        LogHelper.debug('跳过无搜索URL的书源: ${source.bookSourceName}');
        continue;
      }

      try {
        LogHelper.debug('搜索书源: ${source.bookSourceName}');
        final searchResults = await _searchInSource(
          source: source,
          keyword: bookName,
        );

        for (final result in searchResults) {
          if (result.name == bookName &&
              (result.author.isEmpty || result.author == author)) {
            LogHelper.info('找到替代书源: ${source.bookSourceName}');
            alternatives.add(source);
            break;
          }
        }
      } catch (e) {
        LogHelper.warning('搜索书源失败: ${source.bookSourceName}', error: e);
      }
    }

    LogHelper.info('找到 ${alternatives.length} 个替代书源');
    return alternatives;
  }

  static Future<List<SearchBook>> _searchInSource({
    required BookSource source,
    required String keyword,
  }) async {
    // 简化实现，返回空列表
    LogHelper.debug('_searchInSource: 简化实现，返回空列表');
    return [];
  }
}
