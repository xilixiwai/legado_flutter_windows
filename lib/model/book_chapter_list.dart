import 'dart:collection';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../utils/url_utils.dart';
import '../data/entities/book_source.dart';
import '../data/entities/rule/toc_rule.dart';
import '../data/dao/cache_dao.dart';
import '../data/dao/book_dao.dart';
import '../analyzer/analyze_rule.dart';
import '../analyzer/js_object_parser.dart';
import '../analyzer/js_runtime.dart' show SourceJsLibraryException;
import '../analyzer/source_js_library.dart';
import '../utils/logger.dart';
import '../utils/source_header_resolver.dart';
import '../utils/source_login_check_evaluator.dart';
import '../utils/source_request_headers.dart';
import '../utils/source_variable_utils.dart';
import '../utils/text_sanitizer.dart';
import '../loader/web_view_loader.dart';
import 'analyze_url.dart';
import 'web_view_fallback_request.dart';

class BookChapterListService {
  static const int _maxPages = 50;

  /// 每个数据库独立的 LRU（各最多 20 本书），不延长数据库实例的生命周期。
  static final _memoryCaches = Expando<LinkedHashMap<String, _MemoryCache>>();
  static const int _maxMemoryCacheSize = 20;

  static LinkedHashMap<String, _MemoryCache>? _cacheFor(CacheDao? cacheDao) {
    // 无 DAO 的独立网络调用没有可确认的数据库归属，不共享静态缓存。
    if (cacheDao == null) return null;
    return _memoryCaches[cacheDao.attachedDatabase] ??= LinkedHashMap();
  }

  /// 生成目录缓存 key
  static String _cacheKey(String bookUrl) {
    final hash = md5.convert(utf8.encode(bookUrl)).toString().substring(0, 12);
    return 'toc_$hash';
  }

  /// 目录持久化缓存键，供 URL 迁移时保留已有目录使用。
  static String tocCacheKey(String bookUrl) => _cacheKey(bookUrl);

  /// Decode a whole stored TOC. A damaged entry must not turn a partial list
  /// into a seemingly reliable chapter total during compatibility backfill.
  static List<BookChapter> cachedChapterListFromJson(
    String value, {
    required String bookUrl,
  }) {
    try {
      final decoded = json.decode(value);
      if (decoded is! List || decoded.isEmpty) return const [];
      final chapters = <BookChapter>[];
      final indices = <int>{};
      for (final item in decoded) {
        if (item is! Map) return const [];
        final chapter = BookChapter.fromJson(Map<String, dynamic>.from(item));
        if (item['index'] is! int ||
            chapter.index < 0 ||
            !indices.add(chapter.index) ||
            (!chapter.isVolume &&
                (chapter.url.isEmpty || chapter.url.contains('/null')))) {
          return const [];
        }
        chapters.add(chapter.copyWith(bookUrl: bookUrl));
      }
      return chapters;
    } catch (_) {
      return const [];
    }
  }

  /// Publish a denominator only from a whole reliable cached directory. The
  /// readable list may be a tolerated partial list from an older dirty cache.
  static Future<void> syncChapterTotal(
    Book book,
    List<BookChapter> chapters,
    CacheDao? cacheDao,
  ) async {
    if (cacheDao == null) return;
    try {
      final persisted = await cacheDao.getCacheByKey(_cacheKey(book.bookUrl));
      if (persisted != null &&
          persisted.deadline > 0 &&
          persisted.deadline < DateTime.now().millisecondsSinceEpoch) {
        return;
      }
      final reliable = cachedChapterListFromJson(
        persisted != null
            ? persisted.value ?? ''
            : json.encode(chapters.map((chapter) => chapter.toJson()).toList()),
        bookUrl: book.bookUrl,
      );
      final total = reliable.where((chapter) => !chapter.isVolume).length;
      if (total <= 0) return;
      await BookDao(
        cacheDao.attachedDatabase,
      ).updateTotalChapterNum(book.bookUrl, total);
    } catch (error) {
      // Reading remains available when only the metadata write fails.
      LogHelper.warning('[目录] 同步有效总章数失败', error: error);
    }
  }

  /// 清除指定书籍的缓存
  static void clearCache(String bookUrl, {required CacheDao? cacheDao}) {
    final key = _cacheKey(bookUrl);
    _cacheFor(cacheDao)?.remove(key);
    LogHelper.debug('[目录] 清除内存缓存: $bookUrl');
  }

  /// 获取内存缓存中的章节列表（不触发网络请求）
  /// 返回 null 表示缓存未命中
  static List<BookChapter>? getCachedChapters(
    String bookUrl, {
    required CacheDao? cacheDao,
  }) {
    final memoryCache = _cacheFor(cacheDao);
    final key = _cacheKey(bookUrl);
    final memCache = memoryCache?[key];
    if (memCache != null) {
      // 移到末尾，维护 LRU 顺序
      memoryCache!.remove(key);
      memoryCache[key] = memCache;
      return memCache.chapters;
    }
    return null;
  }

  /// 读取已保存的目录，不依赖书源或网络。
  ///
  /// 在线正文缓存以章节 URL 为键。书源被删除、禁用或暂时不可用时，必须先
  /// 恢复这份目录，才能继续读取已经下载到本机的正文。
  static Future<List<BookChapter>> getStoredChapterList({
    required Book book,
    CacheDao? cacheDao,
  }) async {
    final memoryCache = _cacheFor(cacheDao);
    final cacheKey = _cacheKey(book.bookUrl);
    final memCache = memoryCache?[cacheKey];
    if (memCache != null) {
      memoryCache!.remove(cacheKey);
      memoryCache[cacheKey] = memCache;
      LogHelper.info(
        '[目录缓存] 离线命中内存缓存: ${book.name} (${memCache.chapters.length} 章)',
      );
      await syncChapterTotal(book, memCache.chapters, cacheDao);
      return memCache.chapters;
    }

    if (cacheDao == null) return const [];
    final cached = await cacheDao.getCacheValue(cacheKey);
    if (cached == null || cached.isEmpty) return const [];

    try {
      final values = json.decode(cached);
      if (values is! List) return const [];
      // Preserve existing offline read tolerance. Reliability is checked
      // separately before synchronizing the chapter total.
      final chapters = values
          .whereType<Map>()
          .map(
            (value) => BookChapter.fromJson(
              Map<String, dynamic>.from(value),
            ).copyWith(bookUrl: book.bookUrl),
          )
          .toList();
      if (chapters.isEmpty) return const [];

      _evictIfNeeded(memoryCache!);
      memoryCache[cacheKey] = _MemoryCache(chapters, DateTime.now());
      LogHelper.info('[目录缓存] 离线命中持久化缓存: ${book.name} (${chapters.length} 章)');
      await syncChapterTotal(book, chapters, cacheDao);
      return chapters;
    } catch (e) {
      LogHelper.warning('[目录缓存] 离线缓存解析失败', error: e);
      return const [];
    }
  }

  /// 缓存淘汰：超过上限时移除最久未访问的条目（LRU）
  static void _evictIfNeeded(LinkedHashMap<String, _MemoryCache> memoryCache) {
    while (memoryCache.length >= _maxMemoryCacheSize) {
      memoryCache.remove(memoryCache.keys.first);
    }
  }

  /// 获取章节目录（支持内存缓存和持久化缓存）
  static Future<List<BookChapter>> getChapterList({
    required BookSource source,
    required Book book,
    CacheDao? cacheDao,
    bool forceRefresh = false,
    Future<void> Function(Map<String, String> variables)?
    onSourceVariablesStored,
  }) async {
    if (!forceRefresh) {
      final storedChapters = await getStoredChapterList(
        book: book,
        cacheDao: cacheDao,
      );
      if (storedChapters.isNotEmpty) return storedChapters;
      if (cacheDao != null) {
        LogHelper.debug('[目录缓存] 持久化缓存未命中，需要网络请求');
      }
    }

    // 缓存均未命中，开始网络请求
    LogHelper.info('开始获取章节目录(缓存未命中): book=${book.name}, url=${book.tocUrl}');

    final tocRule = source.tocRule;
    LogHelper.debug('[目录] source.ruleToc 原始值: "${source.ruleToc}"');
    LogHelper.debug('[目录] tocRule 解析结果: $tocRule');

    if (tocRule == null) {
      LogHelper.warning('书源未配置 TocRule，尝试使用默认规则: ${source.bookSourceUrl}');
      // 回退：使用默认规则从 bookUrl 解析目录
      final defaultTocRule = TocRule(
        chapterList: 'dd a',
        chapterName: '@text',
        chapterUrl: '@href',
      );
      return await _fetchAndParseChapters(
        source: source,
        book: book,
        tocRule: defaultTocRule,
        cacheDao: cacheDao,
        onSourceVariablesStored: onSourceVariablesStored,
      );
    }

    LogHelper.debug(
      '[目录] TocRule 详细: chapterList="${tocRule.chapterList}", chapterName="${tocRule.chapterName}", chapterUrl="${tocRule.chapterUrl}"',
    );

    return await _fetchAndParseChapters(
      source: source,
      book: book,
      tocRule: tocRule,
      cacheDao: cacheDao,
      onSourceVariablesStored: onSourceVariablesStored,
    );
  }

  static Future<List<BookChapter>> _fetchAndParseChapters({
    required BookSource source,
    required Book book,
    required TocRule tocRule,
    CacheDao? cacheDao,
    Future<void> Function(Map<String, String> variables)?
    onSourceVariablesStored,
  }) async {
    // 首次 await 前固定目标缓存；切库期间完成的请求只能回填原数据库。
    final memoryCache = _cacheFor(cacheDao);
    if (!SourceJsLibrary.isActiveFor(source.bookSourceUrl, source.jsLib)) {
      try {
        return await SourceJsLibrary.run(
          sourceKey: source.bookSourceUrl,
          jsLib: source.jsLib,
          action: () => _fetchAndParseChapters(
            source: source,
            book: book,
            tocRule: tocRule,
            cacheDao: cacheDao,
            onSourceVariablesStored: onSourceVariablesStored,
          ),
        );
      } catch (e, stackTrace) {
        LogHelper.error('目录 JS 库准备失败', error: e, stackTrace: stackTrace);
        return [];
      }
    }
    var chapters = <BookChapter>[];
    var currentUrl = book.tocUrl;
    if (currentUrl.isEmpty) currentUrl = book.bookUrl;
    final preUpdateResult = _runPreUpdateJsResult(
      source: source,
      book: book,
      tocRule: tocRule,
    );
    final preUpdateVariables = preUpdateResult.allVariables;
    if (preUpdateResult.sourceVariables.isNotEmpty) {
      await onSourceVariablesStored?.call(preUpdateResult.sourceVariables);
    }
    final effectiveSource = preUpdateResult.sourceVariables.isEmpty
        ? source
        : source.copyWith(
            variable: SourceVariableUtils.merge(
              source.variable,
              preUpdateResult.sourceVariables,
            ),
          );
    var pageCount = 0;
    var directoryComplete = false;
    // 记录访问过的全部目录页地址，对应上游的 nextUrlList。只比对上一个地址
    // 挡不住 A→B→A 这类环。
    final visitedUrls = <String>{currentUrl};
    // Only successfully parsed pages can prove a duplicate continuation is a
    // normal end. A requested URL alone must not make a failed page reliable.
    final parsedPageUrls = <String>{};

    while (currentUrl.isNotEmpty && pageCount < _maxPages) {
      pageCount++;
      LogHelper.debug('获取目录第 $pageCount 页: $currentUrl');

      try {
        final analyzeUrl = _buildTocAnalyzeUrl(
          source: effectiveSource,
          book: book,
          url: currentUrl,
          bookVariables: preUpdateVariables,
        );
        final requestUrl = analyzeUrl.url;

        final response = await WebViewFallbackRequest.fetch(
          useWebView: analyzeUrl.useWebView,
          url: requestUrl,
          webViewAttempt: () => WebViewLoader.load(
            requestUrl,
            webJs: analyzeUrl.webJs,
            headers: analyzeUrl.headers,
            proxy: analyzeUrl.proxy,
            waitForJs: _webViewWaitForJs(analyzeUrl),
          ),
          plainAttempt: analyzeUrl.request,
        );

        if (response == null) {
          LogHelper.warning('目录页面响应为空: $currentUrl');
          break;
        }
        final responseUrl = analyzeUrl.responseUrl;
        visitedUrls.add(responseUrl);

        if (SourceLoginCheckEvaluator.isLoginRequiredHttpResponse(
          source: effectiveSource,
          url: responseUrl,
          body: response,
          cookie: _cookieFromHeaders(analyzeUrl.headers),
        )) {
          break;
        }
        if (parsedPageUrls.contains(responseUrl)) {
          directoryComplete = true;
          break;
        }

        LogHelper.networkResponse(currentUrl, 200, response.length);

        final pageChapters = _parseChapterList(
          content: response,
          source: effectiveSource,
          book: book,
          tocRule: tocRule,
          pageUrl: requestUrl,
          redirectUrl: responseUrl,
          bookVariables: preUpdateVariables,
        );

        LogHelper.debug('解析到 ${pageChapters.length} 个章节');

        if (pageChapters.isEmpty) {
          LogHelper.warning('未解析到章节，停止获取');
          break;
        }

        chapters.addAll(pageChapters);
        parsedPageUrls.addAll([currentUrl, requestUrl, responseUrl]);

        // 检查是否有下一页
        final nextUrl = _getNextTocUrl(
          content: response,
          tocRule: tocRule,
          baseUrl: requestUrl,
          redirectUrl: responseUrl,
          source: effectiveSource,
          book: book,
          bookVariables: preUpdateVariables,
        );

        if (nextUrl.isNotEmpty && visitedUrls.add(nextUrl)) {
          LogHelper.debug('存在下一页目录: $nextUrl');
          currentUrl = nextUrl;
        } else {
          directoryComplete =
              nextUrl.isEmpty || parsedPageUrls.contains(nextUrl);
          LogHelper.debug(nextUrl.isEmpty ? '没有更多目录页' : '目录分页形成循环');
          break;
        }
      } on SourceJsLibraryException {
        rethrow;
      } catch (e, stackTrace) {
        LogHelper.error(
          '获取目录页失败: $currentUrl',
          error: e,
          stackTrace: stackTrace,
        );
        break;
      }
    }

    if (!directoryComplete) {
      // A failed continuation is not a new reliable denominator. Keep the
      // previous complete snapshot instead of publishing/caching half a TOC.
      LogHelper.warning('[目录] 分页未完整结束，保留原缓存目录与总章数');
      return getStoredChapterList(book: book, cacheDao: cacheDao);
    }

    // 去重后再编号，与上游 BookChapterList 的顺序一致。
    // 有的站点「下一页目录」指向同一页的别名地址（如 /58/58260/ 与
    // /58/58260_1/），字符串不同但内容相同，只比对上一个地址挡不住，
    // 整份目录会被追加两遍。
    chapters = _dedupeChapters(chapters);

    // chapterList 规则以 - 开头表示倒序目录，对拼接后的完整列表反序。
    // 对应上游 BookChapterList 的 chapterList.reverse()：必须整体反序，
    // 逐页反序会把「最新章节在第一页」的倒序站点拼成错误顺序。
    if (shouldReverseToc(tocRule)) {
      chapters = chapters.reversed.toList();
      LogHelper.debug('[目录] 已整体反序: ${chapters.length} 章');
    }

    // 设置章节索引
    for (var i = 0; i < chapters.length; i++) {
      chapters[i] = chapters[i].copyWith(index: i);
    }
    chapters = _applyFormatJs(
      chapters: chapters,
      tocRule: tocRule,
      book: book,
      source: effectiveSource,
      bookVariables: preUpdateVariables,
    );

    LogHelper.info('章节目录获取完成: 共 $pageCount 页, ${chapters.length} 章');

    // ===== 诊断日志 1/3: TOC 解析完成后 =====
    if (chapters.isNotEmpty) {
      LogHelper.info(
        '[TOC] firstChapter: url=${chapters.first.url}, title=${chapters.first.title}',
      );
    }

    // 写入内存缓存
    if (chapters.isNotEmpty && memoryCache != null) {
      final cacheKey = _cacheKey(book.bookUrl);
      _evictIfNeeded(memoryCache);
      memoryCache[cacheKey] = _MemoryCache(chapters, DateTime.now());
      LogHelper.debug('[目录] 已写入内存缓存: ${book.name} (${chapters.length} 章)');
    }

    // 写入持久化缓存（永不过期，仅用户手动刷新时更新）
    if (cacheDao != null && chapters.isNotEmpty) {
      // ===== 诊断日志 2/3: 写入缓存前 =====
      LogHelper.info(
        '[CACHE_SAVE] firstChapter: url=${chapters.first.url}, title=${chapters.first.title}',
      );
      final key = _cacheKey(book.bookUrl);
      final jsonStr = json.encode(chapters.map((c) => c.toJson()).toList());
      await cacheDao.saveCache(
        key,
        jsonStr,
        0, // deadline=0 表示永不过期
        bookUrl: book.bookUrl,
        kind: 'toc',
      );
      LogHelper.debug(
        '[目录缓存] 已写入持久化缓存: ${book.name} (${chapters.length} 章, 永不过期)',
      );
      await syncChapterTotal(book, chapters, cacheDao);
    }

    return chapters;
  }

  static AnalyzeUrl buildTocAnalyzeUrlForTest({
    required BookSource source,
    required Book book,
    required String url,
  }) {
    return _buildTocAnalyzeUrl(source: source, book: book, url: url);
  }

  @visibleForTesting
  static List<BookChapter> dedupeChaptersForTest(List<BookChapter> chapters) =>
      _dedupeChapters(chapters);

  /// chapterList 规则以 `-` 开头表示目录需要倒序。
  @visibleForTesting
  static bool shouldReverseToc(TocRule tocRule) {
    final rule = tocRule.chapterList;
    return rule != null && rule.startsWith('-');
  }

  /// 按章节地址去重，保留首次出现的顺序。
  ///
  /// 对应上游 `BookChapterList` 里那次 `LinkedHashSet` 去重。卷标题没有地址，
  /// 按「标题 + 是否卷名」区分，避免把同名卷标题误删。
  static List<BookChapter> _dedupeChapters(List<BookChapter> chapters) {
    final seen = <String>{};
    final result = <BookChapter>[];
    for (final chapter in chapters) {
      final key = chapter.url.isNotEmpty
          ? 'u:${chapter.url}'
          : 't:${chapter.isVolume}:${chapter.title}';
      if (seen.add(key)) result.add(chapter);
    }
    if (result.length != chapters.length) {
      LogHelper.info(
        '目录去重: ${chapters.length} -> ${result.length} 章（站点分页返回了重复内容）',
      );
    }
    return result;
  }

  static List<BookChapter> parseChapterListForTest({
    required String content,
    required BookSource source,
    required Book book,
    required TocRule tocRule,
    required String pageUrl,
  }) {
    return _parseChapterList(
      content: content,
      source: source,
      book: book,
      tocRule: tocRule,
      pageUrl: pageUrl,
    );
  }

  static List<BookChapter> applyFormatJsForTest({
    required List<BookChapter> chapters,
    required TocRule tocRule,
    required BookSource source,
    required Book book,
  }) {
    return _applyFormatJs(
      chapters: chapters,
      tocRule: tocRule,
      source: source,
      book: book,
    );
  }

  static Map<String, String> runPreUpdateJsForTest({
    required BookSource source,
    required Book book,
    required TocRule tocRule,
  }) {
    return _runPreUpdateJsResult(
      source: source,
      book: book,
      tocRule: tocRule,
    ).allVariables;
  }

  static Map<String, String> runPreUpdateSourceVariablesForTest({
    required BookSource source,
    required Book book,
    required TocRule tocRule,
  }) {
    return _runPreUpdateJsResult(
      source: source,
      book: book,
      tocRule: tocRule,
    ).sourceVariables;
  }

  static AnalyzeUrl _buildTocAnalyzeUrl({
    required BookSource source,
    required Book book,
    required String url,
    Map<String, String> bookVariables = const {},
  }) {
    return AnalyzeUrl(
      rawUrl: url,
      baseUrl: book.bookUrl,
      headerMap: _headersForRequest(
        source,
        url,
        referer: book.bookUrl,
        variables: _bookToJsMap(book, extraVariables: bookVariables),
      ),
      bookInfo: _bookToJsMap(book, extraVariables: bookVariables),
      sourceInfo: _sourceToJsMap(source),
      sourceKey: source.bookSourceUrl,
      concurrentRate: source.concurrentRate,
    );
  }

  static Map<String, String> _headersForRequest(
    BookSource source,
    String url, {
    String? referer,
    Map<String, dynamic> variables = const {},
  }) {
    final headers = SourceRequestHeaders.defaultHtml();
    headers.addAll(
      SourceHeaderResolver.parse(
        source.header,
        baseUrl: url,
        variables: {
          ...variables,
          'book': variables,
          'source': _sourceToJsMap(source),
        },
      ),
    );
    if (referer != null && referer.isNotEmpty) {
      headers['Referer'] = referer;
    }
    return SourceRequestHeaders.withCookie(
      headers: headers,
      url: url,
      enabledCookieJar: source.enabledCookieJar == true,
    ).map((key, value) => MapEntry(key, value.toString()));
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
      final headers = <String, dynamic>{};
      for (final line in header.split('\n')) {
        final parts = line.split(':');
        if (parts.length >= 2) {
          headers[parts[0].trim()] = parts.sublist(1).join(':').trim();
        }
      }
      LogHelper.debug('解析请求头成功(文本): $headers');
      return headers;
    } catch (e) {
      LogHelper.warning('解析请求头失败: $header', error: e);
      return {};
    }
  }

  static List<BookChapter> _parseChapterList({
    required String content,
    required BookSource source,
    required Book book,
    required TocRule tocRule,
    required String pageUrl,
    String? redirectUrl,
    Map<String, String> bookVariables = const {},
  }) {
    var chapters = <BookChapter>[];
    bool shouldReverse = false;
    var skipCount = 0;
    var errorCount = 0;
    var totalElements = 0;

    try {
      LogHelper.info(
        '[目录] 开始解析: 内容长度=${content.length}, tocUrl=${book.tocUrl}',
      );

      final rule = AnalyzeRule(
        baseUrl: pageUrl.isNotEmpty ? pageUrl : book.bookUrl,
        redirectUrl: redirectUrl,
      );
      final originalBaseUrl = pageUrl.isNotEmpty ? pageUrl : book.bookUrl;
      final listBaseUrl = redirectUrl ?? originalBaseUrl;
      rule.setContent(content);
      rule.setBook(_bookToJsMap(book, extraVariables: bookVariables));
      rule.setSource(_sourceToJsMap(source));

      var chapterListRule = tocRule.chapterList;
      if (chapterListRule == null || chapterListRule.isEmpty) {
        LogHelper.warning('[目录] 章节列表规则为空，无法解析');
        return [];
      }

      // 首字符为 - 时，解析完成后反序章节列表
      if (chapterListRule.startsWith('-')) {
        shouldReverse = true;
        chapterListRule = chapterListRule.substring(1);
      }

      final chapterResults = rule.getElementResults(chapterListRule);
      totalElements = chapterResults.length;
      LogHelper.info('[目录] 规则匹配: $totalElements 个元素');

      if (chapterResults.isEmpty) {
        LogHelper.warning('[目录] 规则未匹配: $chapterListRule');
      }

      for (var i = 0; i < chapterResults.length; i++) {
        final chapterResult = chapterResults[i];
        final isFirst = i == 0;

        try {
          final chapterRule = AnalyzeRule(
            baseUrl: originalBaseUrl,
            redirectUrl: redirectUrl,
          );
          chapterRule.setContent(chapterResult.value);
          chapterRule.setRegexGroups(chapterResult.captureGroups);
          chapterRule.setBook(
            _bookToJsMap(book, extraVariables: bookVariables),
          );
          chapterRule.setSource(_sourceToJsMap(source));
          chapterRule.setChapter({
            'title': '',
            'url': '',
            'baseUrl': listBaseUrl,
            'bookUrl': book.bookUrl,
            'index': '$i',
          });

          var chapterName = _extractField(
            chapterRule,
            tocRule.chapterName,
            'chapterName',
            verbose: isFirst,
          );
          final chapterUrl = _extractField(
            chapterRule,
            tocRule.chapterUrl,
            'chapterUrl',
            verbose: isFirst,
          );
          final isVip = _extractField(chapterRule, tocRule.isVip, 'isVip');
          final isPay = _extractField(chapterRule, tocRule.isPay, 'isPay');
          final isVolume = _extractField(
            chapterRule,
            tocRule.isVolume,
            'isVolume',
          );
          final tag = _extractField(chapterRule, tocRule.tag, 'tag');
          final wordCount = _extractField(
            chapterRule,
            tocRule.wordCount,
            'wordCount',
          );

          chapterName = TextSanitizer.displayText(chapterName).trim();
          final volume = _isTruthy(isVolume);

          final effectiveChapterUrl = chapterUrl.isNotEmpty
              ? chapterUrl
              : volume
              ? '$chapterName$i'
              : listBaseUrl;

          if (effectiveChapterUrl.isNotEmpty && chapterName.isNotEmpty) {
            final absoluteUrl = volume && chapterUrl.isEmpty
                ? effectiveChapterUrl
                : _getAbsoluteUrl(effectiveChapterUrl, listBaseUrl);
            if (absoluteUrl.isEmpty) {
              skipCount++;
              continue;
            }

            chapters.add(
              BookChapter(
                url: absoluteUrl,
                title: chapterName.isNotEmpty ? chapterName : '第${i + 1}章',
                baseUrl: listBaseUrl,
                bookUrl: book.bookUrl,
                index: chapters.length,
                isVolume: volume,
                isVip: isVip == 'true' || isVip == '1',
                isPay: isPay == 'true' || isPay == '1',
                tag: tag.isNotEmpty ? tag : null,
                wordCount: wordCount.isNotEmpty ? wordCount : null,
                level: volume ? 0 : 1,
              ),
            );
          } else {
            skipCount++;
          }
        } on SourceJsLibraryException {
          rethrow;
        } catch (e) {
          errorCount++;
          // 仅前 3 条异常打印详情，其余聚合
          if (errorCount <= 3) {
            LogHelper.error('[目录] 解析第 $i 个章节失败', error: e);
          }
        }
      }
    } on SourceJsLibraryException {
      rethrow;
    } catch (e, stackTrace) {
      LogHelper.error('[目录] 解析章节目录失败', error: e, stackTrace: stackTrace);
    }

    // 反序不在这里做。多页目录必须对拼接后的完整列表反序，逐页反序会把
    // 「最新章节在第一页」的倒序站点拼错。见 _fetchAndParseChapters 里
    // 去重之后那一步，对应上游 BookChapterList 的 chapterList.reverse()。
    if (shouldReverse) {
      LogHelper.debug('[目录] chapterList 规则带 - 前缀，待全部页抓完后整体反序');
    }

    // 汇总日志（唯一输出）
    LogHelper.info(
      '[目录] 解析完成: total=$totalElements, success=${chapters.length}, skip=$skipCount, error=$errorCount',
    );

    return chapters;
  }

  static _PreUpdateJsResult _runPreUpdateJsResult({
    required BookSource source,
    required Book book,
    required TocRule tocRule,
  }) {
    final preUpdateJs = tocRule.preUpdateJs?.trim();
    if (preUpdateJs == null || preUpdateJs.isEmpty) {
      return const _PreUpdateJsResult();
    }
    try {
      final rule = AnalyzeRule(baseUrl: book.bookUrl)
        ..setContent('')
        ..setBook(_bookToJsMap(book))
        ..setSource(_sourceToJsMap(source));
      rule.getString(_asJsRule(preUpdateJs));
      LogHelper.debug('[目录] preUpdateJs 执行完成');
      return _PreUpdateJsResult(
        allVariables: rule.storedVariables,
        sourceVariables: rule.storedSourceVariables,
      );
    } on SourceJsLibraryException {
      rethrow;
    } catch (e, stackTrace) {
      LogHelper.warning(
        '[目录] preUpdateJs 执行失败',
        error: e,
        stackTrace: stackTrace,
      );
      return const _PreUpdateJsResult();
    }
  }

  static List<BookChapter> _applyFormatJs({
    required List<BookChapter> chapters,
    required TocRule tocRule,
    required BookSource source,
    required Book book,
    Map<String, String> bookVariables = const {},
  }) {
    final formatJs = tocRule.formatJs?.trim();
    if (formatJs == null || formatJs.isEmpty || chapters.isEmpty) {
      return chapters;
    }

    final result = <BookChapter>[];
    for (var i = 0; i < chapters.length; i++) {
      final chapter = chapters[i];
      try {
        final rule = AnalyzeRule(baseUrl: chapter.baseUrl)
          ..setContent(chapter.title)
          ..setBook(_bookToJsMap(book, extraVariables: bookVariables))
          ..setSource(_sourceToJsMap(source))
          ..setChapter(_chapterToJsMap(chapter, index: i + 1));
        rule.put('title', chapter.title);
        rule.put('index', '${i + 1}');
        final formatted = TextSanitizer.displayText(
          rule.getString(_asJsRule(formatJs)),
        ).trim();
        result.add(
          formatted.isNotEmpty ? chapter.copyWith(title: formatted) : chapter,
        );
      } on SourceJsLibraryException {
        rethrow;
      } catch (e) {
        LogHelper.warning('[目录] formatJs 格式化标题失败: ${chapter.title}', error: e);
        result.add(chapter);
      }
    }
    return result;
  }

  static String _asJsRule(String js) {
    final trimmed = js.trim();
    if (trimmed.startsWith('@js:') ||
        trimmed.startsWith('js:') ||
        trimmed.contains('<js>')) {
      return trimmed;
    }
    return '<js>$trimmed</js>';
  }

  static bool _isTruthy(String value) {
    final normalized = value.trim().toLowerCase();
    return normalized == 'true' ||
        normalized == '1' ||
        normalized == 'yes' ||
        normalized == 'y';
  }

  static String _extractField(
    AnalyzeRule rule,
    String? ruleStr,
    String fieldName, {
    bool verbose = false,
  }) {
    if (ruleStr == null || ruleStr.isEmpty) {
      if (verbose) LogHelper.debug('字段 $fieldName 规则为空');
      return '';
    }

    if (verbose) LogHelper.debug('提取字段 $fieldName, 规则: $ruleStr');

    try {
      final result = rule.getString(ruleStr);

      if (result.isEmpty) {
        if (verbose) LogHelper.warning('字段 $fieldName 解析结果为空, 规则: $ruleStr');
      } else {
        if (verbose) {
          LogHelper.debug(
            '字段 $fieldName 解析成功: ${result.length > 100 ? '${result.substring(0, 100)}...' : result}',
          );
        }
      }

      return result;
    } on SourceJsLibraryException {
      rethrow;
    } catch (e, stackTrace) {
      LogHelper.error('字段 $fieldName 解析失败', error: e, stackTrace: stackTrace);
      return '';
    }
  }

  static String _getNextTocUrl({
    required String content,
    required TocRule tocRule,
    required String baseUrl,
    String? redirectUrl,
    required BookSource source,
    required Book book,
    Map<String, String> bookVariables = const {},
  }) {
    if (tocRule.nextTocUrl == null || tocRule.nextTocUrl!.isEmpty) {
      LogHelper.debug('未配置 nextTocUrl 规则');
      return '';
    }

    final nextTocUrlRule = tocRule.nextTocUrl!;

    try {
      LogHelper.debug('解析下一页目录URL，规则: $nextTocUrlRule');

      // 检查是否为 JS 表达式
      if (nextTocUrlRule.startsWith('@js:') ||
          nextTocUrlRule.startsWith('js:')) {
        return _getNextTocUrlByJs(
          content: content,
          jsRule: nextTocUrlRule,
          baseUrl: baseUrl,
          redirectUrl: redirectUrl,
          source: source,
          book: book,
          bookVariables: bookVariables,
        );
      }

      // 检查是否为 JSON 数组格式
      if (nextTocUrlRule.startsWith('[') && nextTocUrlRule.endsWith(']')) {
        return _getNextTocUrlFromArray(
          content: content,
          arrayRule: nextTocUrlRule,
          baseUrl: redirectUrl ?? baseUrl,
        );
      }

      // 单 URL 规则
      final rule = AnalyzeRule(baseUrl: baseUrl, redirectUrl: redirectUrl);
      rule.setContent(content);
      rule.setSource(_sourceToJsMap(source));
      rule.setBook(_bookToJsMap(book, extraVariables: bookVariables));

      final nextUrl = rule.getString(nextTocUrlRule, isUrl: true);

      if (nextUrl.isEmpty) {
        LogHelper.debug('下一页目录URL为空');
        return '';
      }

      final absoluteUrl = _getAbsoluteUrl(nextUrl, redirectUrl ?? baseUrl);
      LogHelper.debug('下一页目录URL: $absoluteUrl');

      return absoluteUrl;
    } on SourceJsLibraryException {
      rethrow;
    } catch (e, stackTrace) {
      LogHelper.error('解析下一页目录URL失败', error: e, stackTrace: stackTrace);
      return '';
    }
  }

  /// 通过 JS 获取下一页 URL
  static String _getNextTocUrlByJs({
    required String content,
    required String jsRule,
    required String baseUrl,
    String? redirectUrl,
    required BookSource source,
    required Book book,
    Map<String, String> bookVariables = const {},
  }) {
    try {
      final rule = AnalyzeRule(baseUrl: baseUrl, redirectUrl: redirectUrl);
      rule.setContent(content);
      rule.setSource(_sourceToJsMap(source));
      rule.setBook(_bookToJsMap(book, extraVariables: bookVariables));

      final result = rule.getString(jsRule);

      // JS 返回空或 null 时停止
      if (result.isEmpty || result == 'null' || result == '[]') {
        LogHelper.debug('JS 返回空或 null，停止获取下一页');
        return '';
      }

      LogHelper.debug('JS 返回下一页URL: $result');
      return _getAbsoluteUrl(result, redirectUrl ?? baseUrl);
    } on SourceJsLibraryException {
      rethrow;
    } catch (e) {
      LogHelper.error('JS 解析下一页URL失败', error: e);
      return '';
    }
  }

  /// 从 URL 数组获取下一页 URL
  static String _getNextTocUrlFromArray({
    required String content,
    required String arrayRule,
    required String baseUrl,
  }) {
    try {
      final urls = json.decode(arrayRule) as List<dynamic>;
      if (urls.isEmpty) {
        LogHelper.debug('URL 数组为空');
        return '';
      }

      // 返回第一个 URL（后续可以通过状态管理跟踪进度）
      final firstUrl = urls.first.toString();
      LogHelper.debug('从数组获取下一页URL: $firstUrl');
      return _getAbsoluteUrl(firstUrl, baseUrl);
    } catch (e) {
      LogHelper.error('解析 URL 数组失败', error: e);
      return '';
    }
  }

  static String _getAbsoluteUrl(String url, String baseUrl) {
    // 过滤无效 URL（防止 "null"/"undefined" 被当成合法路径）
    if (url.isEmpty || url == 'null' || url == 'undefined') {
      return '';
    }
    return UrlUtils.absolute(url, baseUrl);
  }

  static Future<List<BookChapter>> refreshChapterList({
    required BookSource source,
    required Book book,
    CacheDao? cacheDao,
  }) async {
    LogHelper.info('刷新章节目录: book=${book.name}');

    final chapters = await getChapterList(
      source: source,
      book: book,
      cacheDao: cacheDao,
      forceRefresh: true,
    );

    if (chapters.isNotEmpty) {
      LogHelper.info('刷新成功，获取到 ${chapters.length} 章');
    } else {
      LogHelper.warning('刷新失败，未获取到章节');
    }

    return chapters;
  }

  static int getNewChapterCount({
    required List<BookChapter> localChapters,
    required List<BookChapter> remoteChapters,
  }) {
    if (remoteChapters.isEmpty) return 0;
    if (localChapters.isEmpty) return remoteChapters.length;

    final localUrls = localChapters.map((c) => c.url).toSet();
    var newCount = 0;

    for (final chapter in remoteChapters) {
      if (!localUrls.contains(chapter.url)) {
        newCount++;
      }
    }

    LogHelper.debug('新章节数量: $newCount');
    return newCount;
  }

  /// 将 Book 对象转为 Map，供 JS 中 book.xxx 访问
  static Map<String, String> _bookToJsMap(
    Book book, {
    Map<String, String> extraVariables = const {},
  }) {
    final map = <String, String>{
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

    // 解析 variable 字段中的额外变量，直接注入到 map 中
    // 使得 JS 可以通过 book.resourceID 访问
    if (book.variable != null && book.variable!.isNotEmpty) {
      try {
        final extraVars = json.decode(book.variable!) as Map<String, dynamic>;
        for (final entry in extraVars.entries) {
          map[entry.key] = entry.value.toString();
        }
        LogHelper.debug('[目录] 已注入额外变量到 JS 上下文: ${extraVars.keys.toList()}');
      } catch (e) {
        LogHelper.debug('[目录] 解析 variable 失败: $e');
      }
    }

    if (extraVariables.isNotEmpty) {
      map.addAll(extraVariables);
    }

    return map;
  }

  static Map<String, String> _sourceToJsMap(BookSource source) {
    return {
      'bookSourceUrl': source.bookSourceUrl,
      'bookSourceName': source.bookSourceName,
      'bookSourceGroup': source.bookSourceGroup ?? '',
      'bookSourceComment': source.bookSourceComment ?? '',
      'header': source.header ?? '',
      'loginUrl': source.loginUrl ?? '',
      'loginUi': source.loginUi ?? '',
      'loginCheckJs': source.loginCheckJs ?? '',
      'jsLib': source.jsLib ?? '',
      'variable': source.variable ?? '',
    };
  }

  static String _cookieFromHeaders(Map<String, String> headers) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == 'cookie') return entry.value;
    }
    return '';
  }

  static Map<String, String> _chapterToJsMap(
    BookChapter chapter, {
    int? index,
  }) {
    return {
      'title': chapter.title,
      'url': chapter.url,
      'baseUrl': chapter.baseUrl,
      'bookUrl': chapter.bookUrl,
      'index': '${index ?? chapter.index}',
      'isVolume': '${chapter.isVolume}',
      'isVip': '${chapter.isVip}',
      'isPay': '${chapter.isPay}',
      'tag': chapter.tag ?? '',
      'wordCount': chapter.wordCount ?? '',
      'variable': chapter.variable ?? '',
    };
  }

  static Duration _webViewWaitForJs(AnalyzeUrl analyzeUrl) {
    final delay = analyzeUrl.webViewDelayTime;
    if (delay <= 0) return const Duration(seconds: 2);
    return Duration(milliseconds: 1000 + delay);
  }
}

/// 内存缓存类
class _MemoryCache {
  final List<BookChapter> chapters;
  final DateTime cachedTime;

  _MemoryCache(this.chapters, this.cachedTime);
}

class _PreUpdateJsResult {
  final Map<String, String> allVariables;
  final Map<String, String> sourceVariables;

  const _PreUpdateJsResult({
    this.allVariables = const {},
    this.sourceVariables = const {},
  });
}
