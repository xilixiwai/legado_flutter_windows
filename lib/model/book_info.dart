import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../data/entities/book.dart';
import '../data/entities/book_source.dart';
import '../data/entities/search_book.dart';
import '../data/entities/rule/book_info_rule.dart';
import '../utils/url_utils.dart';
import '../analyzer/analyze_rule.dart';
import '../analyzer/js_object_parser.dart';
import '../analyzer/source_js_library.dart';
import '../utils/logger.dart';
import '../utils/source_header_resolver.dart';
import '../utils/source_login_check_evaluator.dart';
import '../utils/source_request_headers.dart';
import '../utils/source_type_utils.dart';
import 'analyze_url.dart';
import 'source_rate_limiter.dart';

class _BookInfoParseResult {
  final Book book;
  final Map<String, String> sourceVariables;

  const _BookInfoParseResult({
    required this.book,
    this.sourceVariables = const {},
  });
}

class BookInfoService {
  static Future<Book?> getBookInfo({
    required BookSource source,
    required String bookUrl,
    SearchBook? seedBook,
    bool canReName = true,
    Future<void> Function(Map<String, String> variables)?
    onSourceVariablesStored,
  }) async {
    LogHelper.bookInfoStart(bookUrl, source.bookSourceName);

    // 调试：检查 bookUrl 协议
    LogHelper.debug('[BookInfo] 原始 bookUrl: $bookUrl');
    if (bookUrl.startsWith('qb://') || bookUrl.startsWith('qqbrowser://')) {
      LogHelper.warning('[BookInfo] 检测到非HTTP协议: $bookUrl');
      LogHelper.warning('[BookInfo] 书源: ${source.bookSourceName}');
      LogHelper.warning('[BookInfo] 书源URL: ${source.bookSourceUrl}');
    }

    try {
      // 检查 URL 是否是 HTTP/HTTPS 协议
      if (!bookUrl.startsWith('http://') && !bookUrl.startsWith('https://')) {
        LogHelper.error('[BookInfo] 不支持的URL协议: $bookUrl');
        LogHelper.error('[BookInfo] 需要书源规则将 qb:// 转换为 HTTP URL');
        return null;
      }

      if (!SourceJsLibrary.isActiveFor(source.bookSourceUrl, source.jsLib)) {
        return await SourceJsLibrary.run(
          sourceKey: source.bookSourceUrl,
          jsLib: source.jsLib,
          action: () => getBookInfo(
            source: source,
            bookUrl: bookUrl,
            seedBook: seedBook,
            canReName: canReName,
            onSourceVariablesStored: onSourceVariablesStored,
          ),
        );
      }

      final fetched = await _fetchUrl(
        url: bookUrl,
        header: source.header,
        charset: source.charset,
        enabledCookieJar: source.enabledCookieJar == true,
        sourceKey: source.bookSourceUrl,
        sourceInfo: _sourceToJsMap(source),
        concurrentRate: source.concurrentRate,
        bookInfo: seedBook == null ? null : _searchBookToJsMap(seedBook),
      );
      final response = fetched.body;

      if (response == null) {
        LogHelper.bookInfoFetchFailed(bookUrl, 'Response is null');
        return null;
      }
      if (SourceLoginCheckEvaluator.isLoginRequiredHttpResponse(
        source: source,
        url: fetched.redirectUrl,
        body: response,
      )) {
        LogHelper.bookInfoFetchFailed(bookUrl, 'loginCheckJs returned false');
        return null;
      }

      LogHelper.bookInfoFetchSuccess(response.length);
      LogHelper.debug(
        '页面内容前500字符: ${response.substring(0, response.length > 500 ? 500 : response.length)}',
      );

      final bookInfoRule = source.bookInfoRule;
      if (bookInfoRule == null) {
        LogHelper.warning('书源未配置 bookInfoRule: ${source.bookSourceUrl}');
        return null;
      }

      LogHelper.bookInfoParseStart(source.bookSourceName);
      LogHelper.debug(
        'BookInfoRule: name=${bookInfoRule.name}, author=${bookInfoRule.author}, coverUrl=${bookInfoRule.coverUrl}',
      );

      final parsed = _parseBookInfo(
        content: response,
        source: source,
        bookUrl: bookUrl,
        pageUrl: fetched.url,
        redirectUrl: fetched.redirectUrl,
        bookInfoRule: bookInfoRule,
        seedBook: seedBook,
        canReName: canReName,
      );
      if (parsed == null) return null;
      await onSourceVariablesStored?.call(parsed.sourceVariables);
      return parsed.book;
    } catch (e, stackTrace) {
      LogHelper.bookInfoFetchFailed(bookUrl, e);
      LogHelper.error('获取书籍详情异常', error: e, stackTrace: stackTrace);
      return null;
    }
  }

  static Future<Book?> getBookInfoFromSearchBook({
    BookSource? source,
    required SearchBook searchBook,
    bool canReName = true,
    Future<void> Function(Map<String, String> variables)?
    onSourceVariablesStored,
  }) async {
    LogHelper.info(
      '从搜索结果获取书籍详情: name=${searchBook.name}, url=${searchBook.bookUrl}',
    );

    // 如果没有提供 source，直接使用搜索结果构造 Book
    if (source == null) {
      LogHelper.info('未提供书源，使用搜索结果构造 Book');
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

    final book = await getBookInfo(
      source: source,
      bookUrl: searchBook.bookUrl,
      seedBook: searchBook,
      canReName: canReName,
      onSourceVariablesStored: onSourceVariablesStored,
    );

    if (book != null) {
      // 智能合并：详情页数据优先，但如果字段无效则使用搜索结果数据
      final mergedBook = _mergeBookData(
        book,
        searchBook,
        canRenameIdentity:
            canReName &&
            (source.bookInfoRule?.canReName?.trim().isNotEmpty ?? false),
      );
      LogHelper.bookInfoParseSuccess(mergedBook.name);
      return mergedBook;
    }

    // A file source without a download link is unusable; don't expose it as a
    // normal empty-catalog book after detail parsing fails.
    if (source.bookSourceType == SourceTypeUtils.bookSourceTypeFile) {
      return null;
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

  /// 智能合并详情页和搜索结果的数据
  /// 详情页数据优先，但如果字段无效则使用搜索结果数据
  static Book _mergeBookData(
    Book detailBook,
    SearchBook searchBook, {
    required bool canRenameIdentity,
  }) {
    // 验证并合并各个字段
    final name = canRenameIdentity
        ? detailBook.name
        : (searchBook.name.isNotEmpty ? searchBook.name : detailBook.name);
    final author = canRenameIdentity
        ? detailBook.author
        : (searchBook.author.isNotEmpty
              ? searchBook.author
              : detailBook.author);
    final kind = _getValidValue(detailBook.kind, searchBook.kind, _isValidKind);
    final intro = _getValidValue(
      detailBook.intro,
      searchBook.intro,
      _isValidIntro,
    );
    final coverUrl = _getValidValue(
      detailBook.coverUrl,
      searchBook.coverUrl,
      _isValidUrl,
    );
    final latestChapterTitle = _getValidValue(
      detailBook.latestChapterTitle,
      searchBook.latestChapterTitle,
      _isValidChapterTitle,
    );

    // 记录合并情况
    if (detailBook.author != author && author.isNotEmpty) {
      LogHelper.info(
        '[BookInfo] author 字段修正: "${detailBook.author}" -> "$author"',
      );
    }
    if (detailBook.name != name && name.isNotEmpty) {
      LogHelper.info('[BookInfo] name 字段修正: "${detailBook.name}" -> "$name"');
    }

    return Book(
      bookUrl: detailBook.bookUrl,
      tocUrl: detailBook.tocUrl,
      origin: detailBook.origin,
      originName: detailBook.originName,
      name: name,
      author: author,
      kind: kind,
      coverUrl: coverUrl,
      intro: intro,
      wordCount: detailBook.wordCount,
      latestChapterTitle: latestChapterTitle,
      latestChapterTime: detailBook.latestChapterTime,
      lastCheckTime: detailBook.lastCheckTime,
      lastCheckCount: detailBook.lastCheckCount,
      totalChapterNum: detailBook.totalChapterNum,
      durChapterTitle: detailBook.durChapterTitle,
      durChapterIndex: detailBook.durChapterIndex,
      durChapterPos: detailBook.durChapterPos,
      durChapterTime: detailBook.durChapterTime,
      canUpdate: detailBook.canUpdate,
      order: detailBook.order,
      originOrder: detailBook.originOrder,
      variable: detailBook.variable,
      readConfig: detailBook.readConfig,
      syncTime: detailBook.syncTime,
      type: detailBook.type,
      downloadUrls: detailBook.downloadUrls,
    );
  }

  /// 获取有效的值：如果主值有效则使用主值，否则使用备用值
  static String? _getValidValue(
    String? primary,
    String? fallback,
    bool Function(String?) validator,
  ) {
    if (validator(primary)) return primary;
    if (validator(fallback)) return fallback;
    return primary ?? fallback; // 都无效时返回主值（可能是 null）
  }

  /// 验证作者名是否有效
  static bool _isValidAuthor(String? author) {
    if (author == null || author.isEmpty) return false;
    final normalized = author.trim().toLowerCase();
    if (normalized == '未知作者' || normalized == 'unknown author') {
      return false;
    }
    if (author.length < 2 || author.length > 20) return false;

    // 排除常见的错误匹配
    final invalidPatterns = [
      '首页',
      '返回',
      '上一页',
      '下一页',
      '网站首页',
      '小说网',
      'wap.',
      '.com',
      '.cn',
      '.org',
      'www.',
      '首页',
      '目录',
      '书架',
      '搜索',
      '登录',
      '注册',
    ];
    for (final pattern in invalidPatterns) {
      if (author.contains(pattern)) return false;
    }

    return true;
  }

  /// 验证书名是否有效
  static bool _isValidBookName(String? name) {
    if (name == null || name.isEmpty) return false;
    if (name == '未知书名' || name.toLowerCase() == 'unknown book') {
      return false;
    }
    if (name.length < 2 || name.length > 50) return false;

    // 排除常见的错误匹配
    final invalidPatterns = [
      '首页',
      '网站首页',
      '小说网',
      '最新章节',
      'wap.',
      '.com',
      '.cn',
      '.org',
      'www.',
    ];
    for (final pattern in invalidPatterns) {
      if (name.contains(pattern)) return false;
    }

    return true;
  }

  /// 验证分类是否有效
  static bool _isValidKind(String? kind) {
    if (kind == null || kind.isEmpty) return false;
    if (kind.length > 20) return false;

    // 排除包含网址的
    if (kind.contains('http') || kind.contains('www.')) return false;

    return true;
  }

  /// 验证简介是否有效
  static bool _isValidIntro(String? intro) {
    if (intro == null || intro.isEmpty) return false;
    if (intro.length < 10) return false; // 简介太短可能是错误匹配

    // 排除包含网址的
    if (intro.contains('http') && intro.length < 50) return false;

    return true;
  }

  /// 验证 URL 是否有效
  static bool _isValidUrl(String? url) {
    if (url == null || url.isEmpty) return false;
    if (!url.startsWith('http')) return false;

    // 排除明显的错误 URL
    if (url.length < 10) return false;

    return true;
  }

  /// 验证章节标题是否有效
  static bool _isValidChapterTitle(String? title) {
    if (title == null || title.isEmpty) return false;
    if (title.length < 2 || title.length > 100) return false;

    // 排除网站名称等错误匹配
    if (title.contains('小说网') || title.contains('wap.')) return false;

    return true;
  }

  static Future<({String? body, String url, String redirectUrl})> _fetchUrl({
    required String url,
    String? header,
    String? charset,
    bool enabledCookieJar = false,
    String? sourceKey,
    Map<String, String>? sourceInfo,
    String? concurrentRate,
    Map<String, String>? bookInfo,
  }) {
    // 书源声明的限流对详情页同样生效，与上游一致（上游所有请求都过 AnalyzeUrl）。
    return SourceRateLimiter(
      sourceKey: sourceKey,
      concurrentRate: concurrentRate,
    ).withLimit(
      () => _fetchUrlInner(
        url: url,
        header: header,
        charset: charset,
        enabledCookieJar: enabledCookieJar,
        sourceKey: sourceKey,
        sourceInfo: sourceInfo,
        bookInfo: bookInfo,
      ),
    );
  }

  static Future<({String? body, String url, String redirectUrl})>
  _fetchUrlInner({
    required String url,
    String? header,
    String? charset,
    bool enabledCookieJar = false,
    String? sourceKey,
    Map<String, String>? sourceInfo,
    Map<String, String>? bookInfo,
  }) async {
    try {
      final headers = SourceRequestHeaders.defaultHtml();
      // 合并书源自定义 headers
      final customHeaders = SourceHeaderResolver.parse(
        header,
        baseUrl: url,
        variables: {'source': ?sourceInfo, 'book': ?bookInfo},
      );
      headers.addAll(customHeaders);
      final requestHeaders = SourceRequestHeaders.withCookie(
        headers: headers,
        url: url,
        enabledCookieJar: enabledCookieJar,
      );
      LogHelper.debug('请求头: $requestHeaders');

      final request = AnalyzeUrl(
        rawUrl: url,
        baseUrl: sourceKey ?? url,
        headerMap: requestHeaders.map(
          (key, value) => MapEntry(key, value.toString()),
        ),
        bookInfo: bookInfo,
        sourceInfo: sourceInfo,
        // The outer fetch owns the source's rate-limit slot. This key is
        // retained for bodyJs context without reacquiring that slot.
        sourceKey: sourceKey,
      );
      request.charset ??= _sourceResponseCharset(charset);
      final body = await request.request();
      return (body: body, url: request.url, redirectUrl: request.responseUrl);
    } catch (e, stackTrace) {
      LogHelper.networkError(url, e);
      LogHelper.error('HTTP请求失败', error: e, stackTrace: stackTrace);
      return (body: null, url: url, redirectUrl: url);
    }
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
      LogHelper.debug('请求头为空');
      return {};
    }

    try {
      // 尝试 JSON 解析（支持 JS 对象字面量）
      if (header.trimLeft().startsWith('{')) {
        final parsed = JsObjectParser.parse(header);
        if (parsed is Map) {
          final headers = Map<String, dynamic>.from(parsed);
          LogHelper.debug('解析请求头成功(JSON): $headers');
          return headers;
        }
      }

      // 回退到正则解析（纯文本格式）
      final headers = Map<String, dynamic>.fromEntries(
        RegExp(r'(\w[\w-]*):\s*(.+?)(?=\s*\w[\w-]*:|$)')
            .allMatches(header)
            .map((m) => MapEntry(m.group(1)!, m.group(2)!.trim())),
      );
      LogHelper.debug('解析请求头成功(正则): $headers');
      return headers;
    } catch (e) {
      LogHelper.warning('解析请求头失败: $header', error: e);
      return {};
    }
  }

  static Map<String, String> _searchBookToJsMap(SearchBook book) {
    return {
      'bookUrl': book.bookUrl,
      'origin': book.origin,
      'originName': book.originName,
      'name': book.name,
      'author': book.author,
      'kind': book.kind ?? '',
      'coverUrl': book.coverUrl ?? '',
      'intro': book.intro ?? '',
      'type': '${book.type}',
      'latestChapterTitle': book.latestChapterTitle ?? '',
      'tocUrl': '${book.tocUrl}',
      'time': '${book.time}',
      'wordCount': book.wordCount ?? '',
      'originOrder': '${book.originOrder}',
      'variable': book.variable ?? '',
    };
  }

  static Map<String, String> _sourceToJsMap(BookSource source) {
    return {
      'bookSourceUrl': source.bookSourceUrl,
      'bookSourceName': source.bookSourceName,
      'bookSourceGroup': source.bookSourceGroup ?? '',
      'bookSourceType': '${source.bookSourceType}',
      'loginUrl': source.loginUrl ?? '',
      'header': source.header ?? '',
      'jsLib': source.jsLib ?? '',
      'variable': source.variable ?? '',
    };
  }

  static Map<String, String> _decodeVariableMap(String? raw) {
    if (raw == null || raw.trim().isEmpty) return {};
    try {
      final decoded = json.decode(raw);
      if (decoded is Map) {
        return decoded.map(
          (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
        );
      }
    } catch (_) {}
    return {};
  }

  /// Parses an already fetched detail page into a search result.
  ///
  /// Search endpoints in some Legado sources directly return a detail page;
  /// Android treats that response as one search item instead of discarding it.
  static SearchBook? parseSearchBookFromResponse({
    required String content,
    required BookSource source,
    required String bookUrl,
  }) {
    final rule = source.bookInfoRule;
    if (rule == null) return null;
    final parsed = _parseBookInfo(
      content: content,
      source: source,
      bookUrl: bookUrl,
      bookInfoRule: rule,
    );
    final book = parsed?.book;
    if (book == null || book.name.trim().isEmpty) return null;
    return SearchBook(
      bookUrl: book.bookUrl,
      origin: book.origin,
      originName: book.originName,
      name: book.name,
      author: book.author,
      kind: book.kind,
      coverUrl: book.coverUrl,
      intro: book.intro,
      type: book.type,
      latestChapterTitle: book.latestChapterTitle,
      wordCount: book.wordCount,
      originOrder: book.originOrder,
      variable: book.variable,
    );
  }

  @visibleForTesting
  static Map<String, String> parseBookInfoSourceVariablesForTest({
    required String content,
    required BookSource source,
    required String bookUrl,
    required BookInfoRule bookInfoRule,
    SearchBook? seedBook,
    bool canReName = true,
  }) {
    return _parseBookInfo(
          content: content,
          source: source,
          bookUrl: bookUrl,
          bookInfoRule: bookInfoRule,
          seedBook: seedBook,
          canReName: canReName,
        )?.sourceVariables ??
        const {};
  }

  static _BookInfoParseResult? _parseBookInfo({
    required String content,
    required BookSource source,
    required String bookUrl,
    required BookInfoRule bookInfoRule,
    String? pageUrl,
    String? redirectUrl,
    SearchBook? seedBook,
    bool canReName = true,
  }) {
    try {
      LogHelper.debug('开始解析书籍信息，内容长度: ${content.length}');

      final effectivePageUrl = pageUrl ?? bookUrl;
      final linkBaseUrl = redirectUrl ?? effectivePageUrl;
      final rule = AnalyzeRule(
        baseUrl: effectivePageUrl,
        redirectUrl: redirectUrl,
      );
      rule.setContent(content);
      if (seedBook != null) {
        rule.setBook(_searchBookToJsMap(seedBook));
      }
      rule.setSource(_sourceToJsMap(source));

      // The fixed Android BookInfo consumer replaces its current content with
      // the elements selected by init before extracting any detail fields.
      // Keep the same request URL/redirect context; only the parser input changes.
      final initRule = bookInfoRule.init?.trim();
      if (initRule != null && initRule.isNotEmpty) {
        rule.setContent(rule.getElementHtmlList(initRule).join('\n'));
      }

      LogHelper.debug('设置解析内容完成，开始提取字段');

      // 解析各个字段
      final name = _extractField(rule, bookInfoRule.name, 'name');
      final author = _extractField(rule, bookInfoRule.author, 'author');
      final coverUrl = _extractField(rule, bookInfoRule.coverUrl, 'coverUrl');
      final intro = _extractField(rule, bookInfoRule.intro, 'intro');
      final kind = _extractField(rule, bookInfoRule.kind, 'kind');
      final wordCount = _extractField(
        rule,
        bookInfoRule.wordCount,
        'wordCount',
      );
      final lastChapter = _extractField(
        rule,
        bookInfoRule.lastChapter,
        'lastChapter',
      );
      final isWebFile =
          source.bookSourceType == SourceTypeUtils.bookSourceTypeFile;
      final tocUrl = isWebFile
          ? ''
          : _extractField(rule, bookInfoRule.tocUrl, 'tocUrl');
      final downloadUrls = isWebFile
          ? rule
                .getStringList(bookInfoRule.downloadUrls)
                .map((value) => UrlUtils.absolute(value, linkBaseUrl).trim())
                .where((value) => value.isNotEmpty)
                .toSet()
                .toList()
          : const <String>[];
      if (isWebFile && downloadUrls.isEmpty) {
        throw StateError('文件型书源未解析到任何下载链接');
      }
      final canRenameExistingIdentity =
          canReName && (bookInfoRule.canReName?.trim().isNotEmpty ?? false);
      final resolvedName = _resolveDetailIdentity(
        extracted: name,
        existing: seedBook?.name,
        canRename: canRenameExistingIdentity,
        isValid: _isValidBookName,
      );
      final resolvedAuthor = _resolveDetailIdentity(
        extracted: author,
        existing: seedBook?.author,
        canRename: canRenameExistingIdentity,
        isValid: _isValidAuthor,
      );

      // 提取额外字段（如 resourceID），存入 variable 供 JS 规则使用
      final extraVariables = _decodeVariableMap(seedBook?.variable);
      extraVariables.addAll(
        _extractExtraFields(rule, source, effectivePageUrl),
      );
      extraVariables.addAll(rule.storedVariables);

      // 汇总日志
      LogHelper.info(
        '[BookInfo] 解析完成: name=$name, author=$author, lastChapter=$lastChapter',
      );
      if (LogConfig.isDebugMode) {
        LogHelper.debug(
          '  coverUrl=$coverUrl, kind=$kind, wordCount=$wordCount, tocUrl=$tocUrl',
        );
        LogHelper.debug(
          '  intro=${intro.length > 100 ? '${intro.substring(0, 100)}...' : intro}',
        );
        if (extraVariables.isNotEmpty) {
          LogHelper.debug('  extraVariables=$extraVariables');
        }
      }

      // 补全相对 URL。部分阅读源用 "0" 表示目录仍在详情页自身，不能拼成 /0。
      final normalizedTocUrl = tocUrl.trim() == '0' ? '' : tocUrl;
      final absoluteTocUrl = UrlUtils.absolute(normalizedTocUrl, linkBaseUrl);
      final absoluteCoverUrl = UrlUtils.absolute(coverUrl, linkBaseUrl);

      // 将额外变量序列化为 JSON 存入 variable 字段
      final variableStr = extraVariables.isNotEmpty
          ? json.encode(extraVariables)
          : null;

      final book = Book(
        bookUrl: bookUrl,
        tocUrl: isWebFile
            ? ''
            : absoluteTocUrl.isNotEmpty
            ? absoluteTocUrl
            : bookUrl,
        origin: source.bookSourceUrl,
        originName: source.bookSourceName,
        name: resolvedName.isNotEmpty ? resolvedName : '未知书名',
        author: resolvedAuthor.isNotEmpty ? resolvedAuthor : '未知作者',
        coverUrl: absoluteCoverUrl.isNotEmpty ? absoluteCoverUrl : null,
        intro: intro.isNotEmpty ? intro : null,
        kind: kind.isNotEmpty ? kind : null,
        wordCount: wordCount.isNotEmpty ? wordCount : null,
        latestChapterTitle: lastChapter.isNotEmpty ? lastChapter : null,
        variable: variableStr,
        type: isWebFile
            ? SourceTypeUtils.bookTypeText | SourceTypeUtils.bookTypeWebFile
            : 0,
        downloadUrls: isWebFile ? downloadUrls : null,
      );

      LogHelper.bookInfoParseSuccess(book.name);
      return _BookInfoParseResult(
        book: book,
        sourceVariables: rule.storedSourceVariables,
      );
    } catch (e, stackTrace) {
      LogHelper.bookInfoParseFailed(e, stackTrace);
      return null;
    }
  }

  static String _resolveDetailIdentity({
    required String extracted,
    required String? existing,
    required bool canRename,
    required bool Function(String?) isValid,
  }) {
    if (extracted.isNotEmpty &&
        (existing == null ||
            existing.trim().isEmpty ||
            (canRename && isValid(extracted)))) {
      return extracted;
    }
    if (existing != null && existing.trim().isNotEmpty) return existing;
    return extracted;
  }

  /// 提取 ruleBookInfo 中的额外字段（非标准字段）
  /// 标准字段：name, author, coverUrl, intro, kind, wordCount, lastChapter, tocUrl, tag, canUpdate
  /// 其他字段（如 resourceID）会被提取并存入 variable
  static Map<String, String> _extractExtraFields(
    AnalyzeRule rule,
    BookSource source,
    String bookUrl,
  ) {
    final extraVars = <String, String>{};

    try {
      // 解析 ruleBookInfo JSON 获取所有规则字段
      if (source.ruleBookInfo == null || source.ruleBookInfo!.isEmpty) {
        return extraVars;
      }

      final ruleJson =
          json.decode(source.ruleBookInfo!) as Map<String, dynamic>;

      // 标准字段列表（不需要重复提取）
      const standardFields = {
        'name',
        'author',
        'init',
        'coverUrl',
        'intro',
        'kind',
        'wordCount',
        'lastChapter',
        'tocUrl',
        'canReName',
        'downloadUrls',
        'tag',
        'canUpdate',
      };

      // 提取非标准字段
      for (final entry in ruleJson.entries) {
        final fieldName = entry.key;
        final ruleStr = entry.value?.toString();

        if (standardFields.contains(fieldName)) continue;
        if (ruleStr == null || ruleStr.isEmpty) continue;

        try {
          final value = _extractField(rule, ruleStr, fieldName);
          if (value.isNotEmpty) {
            extraVars[fieldName] = value;
            LogHelper.debug('[BookInfo] 提取额外字段: $fieldName=$value');
          }
        } catch (e) {
          LogHelper.debug('[BookInfo] 提取额外字段失败: $fieldName, error=$e');
        }
      }
    } catch (e) {
      LogHelper.debug('[BookInfo] 解析 ruleBookInfo 失败: $e');
    }

    return extraVars;
  }

  static String _extractField(
    AnalyzeRule rule,
    String? ruleStr,
    String fieldName,
  ) {
    if (ruleStr == null || ruleStr.isEmpty) {
      return '';
    }

    try {
      // 处理包含内嵌 {{...}} 模板的规则（如 URL 中嵌入 JSONPath）
      // 例：https://example.com/api?bookId={{$.resourceID}}
      if (ruleStr.contains('{{')) {
        final result = _resolveTemplate(rule, ruleStr);
        if (result.isEmpty) {
          if (!_isOptionalMetadataField(fieldName)) {
            LogHelper.debugOnce('字段 $fieldName 模板解析结果为空, 规则: $ruleStr');
          }
        } else {
          LogHelper.bookInfoFieldParsed(
            fieldName,
            result.length > 100 ? '${result.substring(0, 100)}...' : result,
          );
        }
        return result;
      }

      // 处理 Legado 模板语法 {{@@selector@attr##regex##replacement}}
      String cleanRule = ruleStr;
      if (ruleStr.startsWith('{{') && ruleStr.endsWith('}}')) {
        cleanRule = ruleStr.substring(2, ruleStr.length - 2);
        // 去掉开头的 @@
        if (cleanRule.startsWith('@@')) {
          cleanRule = cleanRule.substring(2);
        }
      }

      final result = rule.getString(cleanRule);

      if (result.isEmpty) {
        if (!_isOptionalMetadataField(fieldName)) {
          LogHelper.debugOnce('字段 $fieldName 解析结果为空, 规则: $cleanRule');
        }
      } else {
        LogHelper.bookInfoFieldParsed(
          fieldName,
          result.length > 100 ? '${result.substring(0, 100)}...' : result,
        );
      }

      return result;
    } catch (e, stackTrace) {
      LogHelper.error('字段 $fieldName 解析失败', error: e, stackTrace: stackTrace);
      return '';
    }
  }

  static bool _isOptionalMetadataField(String fieldName) {
    return fieldName == 'wordCount' ||
        fieldName == 'kind' ||
        fieldName == 'tag' ||
        fieldName == 'lastChapter';
  }

  /// 解析包含内嵌 {{...}} 模板的规则字符串
  /// 将每个 {{...}} 替换为实际提取的值
  static String _resolveTemplate(AnalyzeRule rule, String template) {
    final buffer = StringBuffer();
    int lastEnd = 0;

    // 匹配所有 {{...}} 模板
    final pattern = RegExp(r'\{\{(.*?)\}\}');
    for (final match in pattern.allMatches(template)) {
      // 添加模板前的文本
      buffer.write(template.substring(lastEnd, match.start));

      // 提取并解析模板内容
      var templateContent = match.group(1) ?? '';
      // 去掉开头的 @@
      if (templateContent.startsWith('@@')) {
        templateContent = templateContent.substring(2);
      }

      // 使用 rule.getString 解析模板
      final extracted = rule.getString(templateContent);
      buffer.write(extracted);

      lastEnd = match.end;
    }

    // 添加最后一个模板后的文本
    if (lastEnd < template.length) {
      buffer.write(template.substring(lastEnd));
    }

    return buffer.toString();
  }

  static Future<List<BookSource>> findAlternativeSources({
    required String bookName,
    required String author,
    required List<BookSource> allSources,
  }) async {
    LogHelper.info(
      '查找替代书源: book=$bookName, author=$author, sources=${allSources.length}',
    );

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
