import 'package:crypto/crypto.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'dart:io';
import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../utils/url_utils.dart';
import '../data/entities/book_source.dart';
import '../data/entities/rule/content_rule.dart';
import '../data/dao/cache_dao.dart';
import '../analyzer/analyze_rule.dart';
import '../analyzer/js_runtime.dart' show SourceJsLibraryException;
import '../analyzer/source_js_library.dart';
import '../utils/logger.dart';
import '../utils/image_url_extractor.dart';
import '../utils/source_header_resolver.dart';
import '../utils/source_login_check_evaluator.dart';
import '../utils/source_request_headers.dart';
import '../utils/source_type_utils.dart';
import '../utils/source_variable_utils.dart';
import '../utils/source_image_decode.dart';
import '../utils/text_sanitizer.dart';
import '../loader/web_view_loader.dart';
import 'analyze_url.dart';
import 'web_view_fallback_request.dart';

typedef ContentWebViewLoader =
    Future<String?> Function(
      String url, {
      String? webJs,
      Map<String, String>? headers,
      String? proxy,
    });

class _ParsedContent {
  final String text;
  final List<JsStartBrowserRequest> startBrowserRequests;
  final Map<String, String> sourceVariables;

  const _ParsedContent({
    required this.text,
    required this.startBrowserRequests,
    this.sourceVariables = const {},
  });
}

class _NextContentUrls {
  final List<String> urls;
  final Map<String, String> sourceVariables;

  const _NextContentUrls({
    this.urls = const [],
    this.sourceVariables = const {},
  });
}

class PayActionResult {
  final String value;
  final bool isUrl;
  final bool isTruthy;

  const PayActionResult({
    required this.value,
    required this.isUrl,
    required this.isTruthy,
  });

  bool get handled => value.isNotEmpty || isTruthy;
}

class BookContentService {
  /// 正在进行中的请求（防止同一章节并发重复请求）
  static final Expando<Map<String, Future<String?>>> _inflightRequests =
      Expando();

  @visibleForTesting
  static ContentWebViewLoader? webViewLoaderOverride;

  @visibleForTesting
  static String applyReplaceRegexForTest(
    String content,
    String? replaceRegex, {
    String baseUrl = 'https://example.com/',
  }) {
    return _applyReplaceRegex(content, replaceRegex, baseUrl);
  }

  @visibleForTesting
  static List<String> nextContentUrlsForTest({
    required String content,
    required ContentRule contentRule,
    required String baseUrl,
    String? nextChapterUrl,
  }) {
    return _getNextContentUrls(
      content: content,
      contentRule: contentRule,
      baseUrl: baseUrl,
      nextChapterUrl: nextChapterUrl,
    ).urls;
  }

  @visibleForTesting
  static List<String> sourceRegexMatchesForTest({
    required String content,
    required String? sourceRegex,
    required String baseUrl,
  }) {
    return _extractSourceRegexMatches(
      content: content,
      sourceRegex: sourceRegex,
      baseUrl: baseUrl,
    );
  }

  @visibleForTesting
  static String contentTitleForTest({
    required String content,
    required ContentRule contentRule,
    required String baseUrl,
  }) {
    return _parseContentTitle(
      content: content,
      contentRule: contentRule,
      baseUrl: baseUrl,
    );
  }

  @visibleForTesting
  static String parseContentForTest({
    required String content,
    required ContentRule contentRule,
    required String baseUrl,
  }) {
    return _parseContent(
      content: content,
      contentRule: contentRule,
      baseUrl: baseUrl,
    );
  }

  @visibleForTesting
  static Map<String, String> parseContentSourceVariablesForTest({
    required String content,
    required ContentRule contentRule,
    required String baseUrl,
    required BookSource source,
  }) {
    return _parseContentResult(
      content: content,
      contentRule: contentRule,
      baseUrl: baseUrl,
      sourceMap: _sourceToJsMap(source),
    ).sourceVariables;
  }

  /// 生成正文缓存 key
  @visibleForTesting
  static Future<PayActionResult> evaluatePayActionForTest({
    required BookSource source,
    required Book book,
    required BookChapter chapter,
  }) {
    return evaluatePayAction(source: source, book: book, chapter: chapter);
  }

  static Future<PayActionResult> evaluatePayAction({
    required BookSource source,
    required Book book,
    required BookChapter chapter,
  }) async {
    final action = source.contentRule?.payAction?.trim() ?? '';
    if (action.isEmpty) {
      return const PayActionResult(value: '', isUrl: false, isTruthy: false);
    }

    try {
      if (!SourceJsLibrary.isActiveFor(source.bookSourceUrl, source.jsLib)) {
        return await SourceJsLibrary.run(
          sourceKey: source.bookSourceUrl,
          jsLib: source.jsLib,
          action: () =>
              evaluatePayAction(source: source, book: book, chapter: chapter),
        );
      }
      final rule = AnalyzeRule(baseUrl: chapter.url)
        ..setContent('')
        ..setBook(_bookToJsMap(book))
        ..setChapter(_chapterToJsMap(chapter))
        ..setSource(_sourceToJsMap(source));
      final templated = action.contains('{{')
          ? _renderPayActionTemplate(action, rule)
          : action;
      var result = '';

      if (_looksLikeNavigableUrl(templated)) {
        result = _getAbsoluteUrl(templated, chapter.url);
      } else {
        result = rule.evalJS(templated).trim();
        if (result.isEmpty && templated != action) {
          result = templated.trim();
        }
      }

      final isUrl = _looksLikeAbsoluteUrl(result);
      return PayActionResult(
        value: result,
        isUrl: isUrl,
        isTruthy: !isUrl && _isTruthyPayActionResult(result),
      );
    } catch (e, stackTrace) {
      Logger.error(
        'ContentRule.payAction execution failed',
        tag: 'Parser',
        error: e,
        stackTrace: stackTrace,
      );
      return const PayActionResult(value: '', isUrl: false, isTruthy: false);
    }
  }

  @visibleForTesting
  static Uint8List? decodeImageBytesForTest({
    required BookSource source,
    required Book book,
    required String imageUrl,
    required Uint8List bytes,
  }) {
    return decodeImageBytes(
      source: source,
      book: book,
      imageUrl: imageUrl,
      bytes: bytes,
    );
  }

  static Uint8List? decodeImageBytes({
    required BookSource? source,
    required Book book,
    required String imageUrl,
    required Uint8List bytes,
  }) {
    final imageDecode = source?.contentRule?.imageDecode?.trim() ?? '';
    if (source == null || imageDecode.isEmpty || bytes.isEmpty) return bytes;

    return SourceImageDecode.decodeBytes(
      script: imageDecode,
      imageUrl: imageUrl,
      bytes: bytes,
      book: _bookToJsMap(book),
      source: _sourceToJsMap(source),
      logLabel: 'ContentRule.imageDecode',
    );
  }

  static Uint8List? decodeCoverBytes({
    required BookSource? source,
    required Book book,
    required String imageUrl,
    required Uint8List bytes,
  }) {
    final coverDecodeJs = source?.coverDecodeJs?.trim() ?? '';
    if (source == null || coverDecodeJs.isEmpty || bytes.isEmpty) return bytes;
    return SourceImageDecode.decodeBytes(
      script: coverDecodeJs,
      imageUrl: imageUrl,
      bytes: bytes,
      book: _bookToJsMap(book),
      source: _sourceToJsMap(source),
      logLabel: 'BookSource.coverDecodeJs',
    );
  }

  static String contentCacheKey(String bookUrl, String chapterUrl) {
    final hash = md5
        .convert(utf8.encode('$bookUrl|$chapterUrl'))
        .toString()
        .substring(0, 12);
    return 'content_$hash';
  }

  /// 生成原始 HTML 缓存 key（供"重新解析"使用）
  static String rawHtmlCacheKey(String bookUrl, String chapterUrl) {
    final hash = md5
        .convert(utf8.encode('$bookUrl|$chapterUrl'))
        .toString()
        .substring(0, 12);
    return 'rawhtml_$hash';
  }

  static String imageCacheKey(String bookUrl, String chapterUrl) {
    final hash = md5
        .convert(utf8.encode('$bookUrl|$chapterUrl'))
        .toString()
        .substring(0, 12);
    return 'image_$hash';
  }

  /// 删除指定章节的持久化正文缓存
  static Future<void> deleteContentCache({
    required String bookUrl,
    required String chapterUrl,
    required CacheDao cacheDao,
  }) async {
    final key = contentCacheKey(bookUrl, chapterUrl);
    await cacheDao.deleteCache(key);
    Logger.module('cache', '已删除持久化缓存: $key', tag: 'Cache');
  }

  /// 获取缓存的原始 HTML（供重新解析使用）
  static Future<String?> getCachedRawHtml({
    required String bookUrl,
    required String chapterUrl,
    required CacheDao cacheDao,
  }) async {
    final key = rawHtmlCacheKey(bookUrl, chapterUrl);
    return cacheDao.getCacheValue(key);
  }

  /// 对缓存的原始 HTML 重新应用内容规则
  static Future<String?> reparseFromRawHtml({
    required BookSource source,
    required Book book,
    required BookChapter chapter,
    required CacheDao cacheDao,
    Future<void> Function(Map<String, String> variables)?
    onSourceVariablesStored,
  }) async {
    final rawHtml = await getCachedRawHtml(
      bookUrl: book.bookUrl,
      chapterUrl: chapter.url,
      cacheDao: cacheDao,
    );
    if (rawHtml == null || rawHtml.isEmpty) return null;

    final contentRule = source.contentRule;
    if (contentRule == null) return null;

    if (!SourceJsLibrary.isActiveFor(source.bookSourceUrl, source.jsLib)) {
      return SourceJsLibrary.run(
        sourceKey: source.bookSourceUrl,
        jsLib: source.jsLib,
        action: () => reparseFromRawHtml(
          source: source,
          book: book,
          chapter: chapter,
          cacheDao: cacheDao,
          onSourceVariablesStored: onSourceVariablesStored,
        ),
      );
    }

    final bookMap = _bookToJsMap(book);
    final chapterMap = _chapterToJsMap(chapter);
    var effectiveSource = source;
    var sourceMap = _sourceToJsMap(effectiveSource);

    Future<void> applySourceVariables(Map<String, String> variables) async {
      if (variables.isEmpty) return;
      final merged = SourceVariableUtils.merge(
        effectiveSource.variable,
        variables,
      );
      effectiveSource = effectiveSource.copyWith(variable: merged);
      sourceMap = _sourceToJsMap(effectiveSource);
      await onSourceVariablesStored?.call(variables);
    }

    // 按分页符拆分，逐页重新解析
    final pages = rawHtml.split('\n<!--PAGE_BREAK-->\n');
    final contentParts = <String>[];
    for (final pageHtml in pages) {
      final parsed = _parseContentResult(
        content: pageHtml,
        contentRule: contentRule,
        baseUrl: chapter.url,
        bookMap: bookMap,
        chapterMap: chapterMap,
        sourceMap: sourceMap,
      );
      await applySourceVariables(parsed.sourceVariables);
      if (parsed.text.isNotEmpty) contentParts.add(parsed.text);
    }

    if (contentParts.isEmpty) return null;
    return contentParts.join('\n\n');
  }

  /// 获取章节内容（支持持久化缓存）
  /// [cacheDao] 传入时启用缓存；[forceRefresh] 为 true 时跳过缓存
  static Future<String?> getContent({
    required BookSource source,
    required Book book,
    required BookChapter chapter,
    CacheDao? cacheDao,
    bool forceRefresh = false,
    String? nextChapterUrl,
    ValueChanged<BookChapter>? onChapterUpdated,
    Future<void> Function(Map<String, String> variables)?
    onSourceVariablesStored,
  }) async {
    Logger.module('cache', '获取章节内容: ${chapter.title}', tag: 'Cache');

    // 检查缓存
    if (cacheDao != null && !forceRefresh) {
      final key = contentCacheKey(book.bookUrl, chapter.url);
      final cached = await cacheDao.getCacheValue(key);
      if (cached != null) {
        Logger.module(
          'cache',
          '命中持久化缓存: ${chapter.title} (${cached.length} 字符)',
          tag: 'Cache',
        );
        return cached;
      }
    }

    // DAO instances for one database share requests; separate libraries never do.
    // Without a DAO, only callers holding the same source instance share work.
    final owner = cacheDao?.attachedDatabase ?? source;
    final pending = _inflightRequests[owner] ??= {};
    final inflightKey = jsonEncode([
      book.bookUrl,
      chapter.url,
      source.toJson(),
      book.name,
      book.author,
      book.variable,
      chapter.title,
      chapter.variable,
      nextChapterUrl,
    ]);
    if (pending.containsKey(inflightKey)) {
      Logger.module('cache', '等待已有请求完成: ${chapter.title}', tag: 'Cache');
      return pending[inflightKey];
    }

    final future = _fetchContent(
      source: source,
      book: book,
      chapter: chapter,
      cacheDao: cacheDao,
      nextChapterUrl: nextChapterUrl,
      onChapterUpdated: onChapterUpdated,
      onSourceVariablesStored: onSourceVariablesStored,
    );

    pending[inflightKey] = future;
    try {
      return await future;
    } finally {
      if (identical(pending[inflightKey], future)) pending.remove(inflightKey);
    }
  }

  static Future<String?> _fetchContent({
    required BookSource source,
    required Book book,
    required BookChapter chapter,
    CacheDao? cacheDao,
    String? nextChapterUrl,
    ValueChanged<BookChapter>? onChapterUpdated,
    Future<void> Function(Map<String, String> variables)?
    onSourceVariablesStored,
  }) async {
    // URL 有效性验证
    if (chapter.url.isEmpty || chapter.url.contains('/null')) {
      Logger.error(
        '章节 URL 无效: url=${chapter.url}, title=${chapter.title}',
        tag: 'Parser',
      );
      return null;
    }

    final contentRule = source.contentRule ?? const ContentRule();
    if (contentRule.content == null || contentRule.content!.trim().isEmpty) {
      Logger.module('parser', '正文规则为空，使用章节链接: ${chapter.url}', tag: 'Parser');
      return chapter.url;
    }

    if (chapter.isVolume && chapter.url.startsWith(chapter.title)) {
      Logger.module('parser', '一级目录正文不解析规则: ${chapter.title}', tag: 'Parser');
      return chapter.tag ?? '';
    }

    if (!SourceJsLibrary.isActiveFor(source.bookSourceUrl, source.jsLib)) {
      try {
        return await SourceJsLibrary.run(
          sourceKey: source.bookSourceUrl,
          jsLib: source.jsLib,
          action: () => _fetchContent(
            source: source,
            book: book,
            chapter: chapter,
            cacheDao: cacheDao,
            nextChapterUrl: nextChapterUrl,
            onChapterUpdated: onChapterUpdated,
            onSourceVariablesStored: onSourceVariablesStored,
          ),
        );
      } catch (e, stackTrace) {
        Logger.error(
          '正文 JS 库准备失败',
          tag: 'Parser',
          error: e,
          stackTrace: stackTrace,
        );
        return null;
      }
    }

    Logger.module(
      'parser',
      'chapter: url=${chapter.url}, title=${chapter.title}, index=${chapter.index}',
      tag: 'Parser',
    );
    // 规则对同一书源的每一章都是同一份，打全文只是重复：一条 <js> 正文规则
    // 动辄几 KB，而预加载会让每次进书打上四五遍，把真正的解析过程冲掉。
    // 解析失败时下面 contentParts.isEmpty 那支仍会打出规则用于诊断。
    final ruleContent = contentRule.content!;
    Logger.module(
      'parser',
      'ruleContent: ${_shortLog(ruleContent, maxLength: 200)}'
          '${ruleContent.length > 200 ? '（共 ${ruleContent.length} 字符）' : ''}',
      tag: 'Parser',
    );

    // 构建 book/chapter Map 供 JS 规则使用
    final bookMap = _bookToJsMap(book);
    final chapterMap = _chapterToJsMap(chapter);
    var effectiveSource = source;
    var sourceMap = _sourceToJsMap(effectiveSource);

    Future<void> applySourceVariables(Map<String, String> variables) async {
      if (variables.isEmpty) return;
      final merged = SourceVariableUtils.merge(
        effectiveSource.variable,
        variables,
      );
      effectiveSource = effectiveSource.copyWith(variable: merged);
      sourceMap = _sourceToJsMap(effectiveSource);
      await onSourceVariablesStored?.call(variables);
      Logger.module(
        'parser',
        'ContentRule stored source variables: ${variables.keys.toList()}',
        tag: 'Parser',
      );
    }

    // 使用 AnalyzeUrl 解析章节 URL 配置
    final contentParts = <String>[];
    final rawParts = <String>[]; // 收集原始 HTML，供"重新解析"使用
    final debugHtmlFiles = <String>[];
    var currentUrl = chapter.url;
    var pageCount = 0;
    const maxPages = 10;
    // 记录访问过的全部正文页地址，对应上游 BookContent 的 nextUrlList。
    // 只比对上一个地址挡不住 A→B→A 这类环。
    final visitedUrls = <String>{currentUrl};

    while (currentUrl.isNotEmpty && pageCount < maxPages) {
      pageCount++;
      Logger.module(
        'network',
        '获取内容第 $pageCount 页: $currentUrl',
        tag: 'Network',
      );

      try {
        // 使用 AnalyzeUrl 解析和执行请求
        final currentAnalyzeUrl = AnalyzeUrl(
          rawUrl: currentUrl,
          baseUrl: book.bookUrl,
          headerMap: _headersForRequest(
            effectiveSource,
            currentUrl,
            bookMap: bookMap,
            chapterMap: chapterMap,
          ),
          bookInfo: bookMap,
          chapterInfo: chapterMap,
          sourceInfo: sourceMap,
          sourceKey: effectiveSource.bookSourceUrl,
          concurrentRate: effectiveSource.concurrentRate,
        );

        if (currentAnalyzeUrl.useWebView) {
          // 使用 WebView 加载（JS 动态渲染的页面）
          Logger.module(
            'network',
            'WebView 加载: ${currentAnalyzeUrl.url}',
            tag: 'Network',
          );
        }
        final response = await WebViewFallbackRequest.fetch(
          useWebView: currentAnalyzeUrl.useWebView,
          url: currentAnalyzeUrl.url,
          webViewAttempt: () => _loadWithWebView(
            currentAnalyzeUrl.url,
            webJs: currentAnalyzeUrl.webJs,
            headers: currentAnalyzeUrl.headers,
            proxy: currentAnalyzeUrl.proxy,
            waitForJs: _webViewWaitForJs(currentAnalyzeUrl),
          ),
          plainAttempt: currentAnalyzeUrl.request,
        );

        if (response == null) {
          Logger.warning('内容页面响应为空: $currentUrl', tag: 'Network');
          break;
        }
        final responseUrl = currentAnalyzeUrl.responseUrl;
        if (responseUrl != currentAnalyzeUrl.url &&
            visitedUrls.contains(responseUrl)) {
          break;
        }
        visitedUrls.add(responseUrl);

        final debugHtmlFile = await _saveDebugHtml(
          sourceName: effectiveSource.bookSourceName,
          bookName: book.name,
          chapterTitle: chapter.title,
          requestUrl: currentUrl,
          resolvedUrl: responseUrl,
          pageIndex: pageCount,
          hasCookie: _hasCookieHeader(currentAnalyzeUrl.headers),
          usedWebView: currentAnalyzeUrl.useWebView,
          html: response,
        );
        if (debugHtmlFile != null) {
          debugHtmlFiles.add(debugHtmlFile);
        }
        if (_isLoginRequiredResponse(
          source: effectiveSource,
          url: responseUrl,
          body: response,
          headers: currentAnalyzeUrl.headers,
        )) {
          break;
        }

        Logger.module(
          'network',
          '响应: ${response.length} 字符, url=$currentUrl',
          tag: 'Network',
        );
        rawParts.add(response); // 保存原始 HTML

        if (pageCount == 1) {
          final parsedTitle = _parseContentTitle(
            content: response,
            contentRule: contentRule,
            baseUrl: currentAnalyzeUrl.url,
            redirectUrl: responseUrl,
            bookMap: bookMap,
            chapterMap: chapterMap,
            sourceMap: sourceMap,
          );
          if (parsedTitle.isNotEmpty && parsedTitle != chapter.title) {
            final updatedChapter = chapter.copyWith(title: parsedTitle);
            chapterMap['title'] = parsedTitle;
            onChapterUpdated?.call(updatedChapter);
            Logger.module(
              'parser',
              'ContentRule.title updated chapter title: $parsedTitle',
              tag: 'Parser',
            );
          }
        }

        final sourceRegexMatches = _extractSourceRegexMatches(
          content: response,
          sourceRegex: contentRule.sourceRegex,
          baseUrl: responseUrl,
        );
        if (sourceRegexMatches.isNotEmpty) {
          final sourceContent = _formatSourceRegexContent(sourceRegexMatches);
          contentParts.add(sourceContent);
          Logger.module(
            'parser',
            'sourceRegex matched ${sourceRegexMatches.length} resource(s)',
            tag: 'Parser',
          );
          break;
        }

        final parsedContent = _parseContentResult(
          content: response,
          contentRule: contentRule,
          baseUrl: currentAnalyzeUrl.url,
          redirectUrl: responseUrl,
          bookMap: bookMap,
          chapterMap: chapterMap,
          sourceMap: sourceMap,
        );
        await applySourceVariables(parsedContent.sourceVariables);
        final pageContent = parsedContent.text;

        if (pageContent.isNotEmpty) {
          contentParts.add(pageContent);
          Logger.module(
            'parser',
            '解析到内容: ${pageContent.length} 字符',
            tag: 'Parser',
          );
        }

        // 检查是否有下一页内容
        final nextUrlsResult = _getNextContentUrls(
          content: response,
          contentRule: contentRule,
          baseUrl: currentAnalyzeUrl.url,
          redirectUrl: responseUrl,
          nextChapterUrl: nextChapterUrl,
          bookMap: bookMap,
          chapterMap: chapterMap,
          sourceMap: sourceMap,
        );
        await applySourceVariables(nextUrlsResult.sourceVariables);
        final nextUrls = nextUrlsResult.urls;

        if (nextUrls.isEmpty) {
          break;
        }

        if (nextUrls.length == 1) {
          // 单个URL，继续循环
          final nextUrl = nextUrls.first;
          if (!visitedUrls.add(nextUrl)) break;
          Logger.module(
            'parser',
            '下一页: ${_shortLog(nextUrl, maxLength: 200)}',
            tag: 'Parser',
          );
          currentUrl = nextUrl;
        } else {
          // URL数组，依次请求并拼接内容
          Logger.module(
            'parser',
            '多个内容URL: ${nextUrls.length} 个',
            tag: 'Parser',
          );
          for (final url in nextUrls) {
            if (url == currentUrl) continue;
            try {
              // 使用 AnalyzeUrl 处理下一页
              final nextAnalyzeUrl = AnalyzeUrl(
                rawUrl: url,
                baseUrl: book.bookUrl,
                headerMap: _headersForRequest(
                  effectiveSource,
                  url,
                  bookMap: bookMap,
                  chapterMap: chapterMap,
                ),
                bookInfo: bookMap,
                chapterInfo: chapterMap,
                sourceInfo: sourceMap,
                sourceKey: effectiveSource.bookSourceUrl,
                concurrentRate: effectiveSource.concurrentRate,
              );

              final extraResponse = await WebViewFallbackRequest.fetch(
                useWebView: nextAnalyzeUrl.useWebView,
                url: nextAnalyzeUrl.url,
                webViewAttempt: () => _loadWithWebView(
                  nextAnalyzeUrl.url,
                  webJs: nextAnalyzeUrl.webJs,
                  headers: nextAnalyzeUrl.headers,
                  proxy: nextAnalyzeUrl.proxy,
                  waitForJs: _webViewWaitForJs(nextAnalyzeUrl),
                ),
                plainAttempt: nextAnalyzeUrl.request,
              );
              if (extraResponse != null) {
                final extraResponseUrl = nextAnalyzeUrl.responseUrl;
                if (!visitedUrls.add(extraResponseUrl)) continue;
                final debugHtmlFile = await _saveDebugHtml(
                  sourceName: effectiveSource.bookSourceName,
                  bookName: book.name,
                  chapterTitle: chapter.title,
                  requestUrl: url,
                  resolvedUrl: extraResponseUrl,
                  pageIndex: pageCount,
                  hasCookie: _hasCookieHeader(nextAnalyzeUrl.headers),
                  usedWebView: nextAnalyzeUrl.useWebView,
                  html: extraResponse,
                );
                if (debugHtmlFile != null) {
                  debugHtmlFiles.add(debugHtmlFile);
                }
                if (_isLoginRequiredResponse(
                  source: effectiveSource,
                  url: extraResponseUrl,
                  body: extraResponse,
                  headers: nextAnalyzeUrl.headers,
                )) {
                  continue;
                }

                final parsedExtraContent = _parseContentResult(
                  content: extraResponse,
                  contentRule: contentRule,
                  baseUrl: nextAnalyzeUrl.url,
                  redirectUrl: extraResponseUrl,
                  bookMap: bookMap,
                  chapterMap: chapterMap,
                  sourceMap: sourceMap,
                );
                await applySourceVariables(parsedExtraContent.sourceVariables);
                final extraContent = parsedExtraContent.text;
                if (extraContent.isNotEmpty) {
                  contentParts.add(extraContent);
                  Logger.module(
                    'parser',
                    '数组URL内容: ${extraContent.length} 字符',
                    tag: 'Parser',
                  );
                }
              }
            } on SourceJsLibraryException {
              rethrow;
            } catch (e) {
              Logger.warning('数组URL请求失败: $url', tag: 'Network', error: e);
            }
          }
          break; // URL数组处理完毕后不再继续翻页
        }
      } on SourceJsLibraryException {
        rethrow;
      } catch (e, stackTrace) {
        Logger.error(
          '获取内容页失败: $currentUrl',
          tag: 'Network',
          error: e,
          stackTrace: stackTrace,
        );
        break;
      }
    }

    if (contentParts.isEmpty) {
      if (debugHtmlFiles.isNotEmpty) {
        Logger.warning(
          '[ContentDebug] content parse empty, html files: ${debugHtmlFiles.join(', ')}',
          tag: 'Parser',
        );
        Logger.warning(
          '[ContentDebug] ruleContent: ${_shortLog(contentRule.content ?? '')}',
          tag: 'Parser',
        );
      }
      Logger.warning('未获取到内容', tag: 'Parser');
      return null;
    }

    final joinedContent = contentParts.join('\n\n');
    final fullContent = _applyReplaceRegex(
      joinedContent,
      contentRule.replaceRegex,
      book.bookUrl,
      bookMap: bookMap,
      chapterMap: chapterMap,
      sourceMap: sourceMap,
    );
    Logger.module(
      'parser',
      '内容获取完成: ${fullContent.length} 字符, $pageCount 页',
      tag: 'Parser',
    );

    // 写入持久化缓存（永不过期；bookUrl/kind 供缓存生命周期管理识别）
    if (cacheDao != null && fullContent.isNotEmpty) {
      final key = contentCacheKey(book.bookUrl, chapter.url);
      await cacheDao.saveCache(
        key,
        fullContent,
        0, // deadline=0 永不过期
        bookUrl: book.bookUrl,
        kind: 'content',
      );
      Logger.module(
        'cache',
        '已写入: ${chapter.title} (${fullContent.length} 字符)',
        tag: 'Cache',
      );

      // 同时缓存原始 HTML（供"重新解析正文"使用）
      if (rawParts.isNotEmpty) {
        final rawKey = rawHtmlCacheKey(book.bookUrl, chapter.url);
        await cacheDao.saveCache(
          rawKey,
          rawParts.join('\n<!--PAGE_BREAK-->\n'),
          0,
          bookUrl: book.bookUrl,
          kind: 'rawHtml',
        );
        Logger.module(
          'rawHtml',
          '原始HTML已写入: ${chapter.title} (${rawParts.length} 页)',
          tag: 'Cache',
        );
      }
    }

    return fullContent;
  }

  static Future<String?> _saveDebugHtml({
    required String sourceName,
    required String bookName,
    required String chapterTitle,
    required String requestUrl,
    required String resolvedUrl,
    required int pageIndex,
    required bool hasCookie,
    required bool usedWebView,
    required String html,
  }) async {
    if (!LogConfig.isDebugEnabled(DebugFlags.contentHtmlKey)) return null;

    try {
      final dir = Directory('debug_content_html');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      final stamp = DateTime.now().toIso8601String().replaceAll(
        RegExp(r'[:.]'),
        '-',
      );
      final fileName = [
        stamp,
        _safeFileName(sourceName),
        _safeFileName(bookName),
        _safeFileName(chapterTitle),
        'p$pageIndex',
      ].join('_');
      final file = File('${dir.path}${Platform.pathSeparator}$fileName.html');
      final metadata =
          '<!--\n'
          'source: $sourceName\n'
          'book: $bookName\n'
          'chapter: $chapterTitle\n'
          'requestUrl: $requestUrl\n'
          'resolvedUrl: $resolvedUrl\n'
          'pageIndex: $pageIndex\n'
          'hasCookie: $hasCookie\n'
          'usedWebView: $usedWebView\n'
          'length: ${html.length}\n'
          '-->\n';
      await file.writeAsString(metadata + html, encoding: utf8);
      Logger.module(
        DebugFlags.contentHtmlKey,
        '[ContentDebug] html saved: ${file.path} length=${html.length} '
        'hasCookie=$hasCookie webView=$usedWebView url=$resolvedUrl',
        tag: 'Parser',
      );
      Logger.module(
        DebugFlags.contentHtmlKey,
        '[ContentDebug] html preview: ${_shortLog(html, maxLength: 800)}',
        tag: 'Parser',
      );
      return file.path;
    } catch (e) {
      Logger.warning(
        '[ContentDebug] save html failed',
        tag: 'Parser',
        error: e,
      );
      return null;
    }
  }

  static bool _hasCookieHeader(Map<String, String> headers) {
    return headers.keys.any((key) => key.toLowerCase() == 'cookie');
  }

  static Future<String?> _loadWithWebView(
    String url, {
    String? webJs,
    Map<String, String>? headers,
    String? proxy,
    Duration timeout = const Duration(seconds: 30),
    Duration waitForJs = const Duration(seconds: 2),
  }) {
    final loader = webViewLoaderOverride;
    if (loader != null) {
      return loader(url, webJs: webJs, headers: headers, proxy: proxy);
    }
    return WebViewLoader.load(
      url,
      webJs: webJs,
      headers: headers,
      proxy: proxy,
      timeout: timeout,
      waitForJs: waitForJs,
    );
  }

  static Duration _webViewWaitForJs(AnalyzeUrl analyzeUrl) {
    final delay = analyzeUrl.webViewDelayTime;
    if (delay <= 0) return const Duration(seconds: 2);
    return Duration(milliseconds: 1000 + delay);
  }

  static String _safeFileName(String value, {int maxLength = 40}) {
    var result = value
        .trim()
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]+'), '_')
        .replaceAll(RegExp(r'\s+'), '_');
    if (result.isEmpty) result = 'unknown';
    if (result.length > maxLength) {
      result = result.substring(0, maxLength);
    }
    return result;
  }

  static String _shortLog(String value, {int maxLength = 300}) {
    final normalized = value.replaceAll('\r', '\\r').replaceAll('\n', '\\n');
    if (normalized.length <= maxLength) return normalized;
    return '${normalized.substring(0, maxLength)}...';
  }

  // ignore: unused_element
  static Map<String, String> _parseHeaders(String? header) {
    if (header == null || header.isEmpty) {
      return {};
    }

    try {
      // 尝试解析 JSON 格式
      if (header.trimLeft().startsWith('{')) {
        final map = <String, String>{};
        final decoded = json.decode(header) as Map<String, dynamic>;
        decoded.forEach((key, value) {
          map[key] = value.toString();
        });
        return map;
      }

      // 解析 key:value\nkey2:value2 格式
      final headers = <String, String>{};
      for (final line in header.split('\n')) {
        final parts = line.split(':');
        if (parts.length >= 2) {
          headers[parts[0].trim()] = parts.sublist(1).join(':').trim();
        }
      }
      return headers;
    } catch (e) {
      Logger.warning('解析请求头失败', tag: 'Network', error: e);
      return {};
    }
  }

  static String _parseContent({
    required String content,
    required ContentRule contentRule,
    required String baseUrl,
    Map<String, String>? bookMap,
    Map<String, String>? chapterMap,
    Map<String, String>? sourceMap,
  }) {
    return _parseContentResult(
      content: content,
      contentRule: contentRule,
      baseUrl: baseUrl,
      bookMap: bookMap,
      chapterMap: chapterMap,
      sourceMap: sourceMap,
    ).text;
  }

  static Map<String, String> _headersForRequest(
    BookSource source,
    String url, {
    Map<String, String>? bookMap,
    Map<String, String>? chapterMap,
  }) {
    return SourceRequestHeaders.withCookie(
      headers: SourceHeaderResolver.parse(
        source.header,
        baseUrl: url,
        variables: {
          'source': _sourceToJsMap(source),
          'book': ?bookMap,
          'chapter': ?chapterMap,
        },
      ),
      url: url,
      enabledCookieJar: source.enabledCookieJar == true,
    ).map((key, value) => MapEntry(key, value.toString()));
  }

  static String _renderPayActionTemplate(String template, AnalyzeRule rule) {
    return template.replaceAllMapped(RegExp(r'\{\{([\s\S]*?)\}\}'), (match) {
      var inner = match.group(1)?.trim() ?? '';
      if (inner.isEmpty) return '';
      if (inner.startsWith('@@')) {
        inner = inner.substring(2);
        return rule.getString(inner);
      }
      final jsResult = rule.evalJS(inner).trim();
      if (jsResult.isNotEmpty) return jsResult;
      return rule.getString(inner);
    });
  }

  static bool _looksLikeNavigableUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed.contains('\n')) return false;
    return _looksLikeAbsoluteUrl(trimmed) ||
        trimmed.startsWith('/') ||
        trimmed.startsWith('./') ||
        trimmed.startsWith('../');
  }

  static bool _looksLikeAbsoluteUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null && uri.hasScheme && uri.host.isNotEmpty;
  }

  static bool _isTruthyPayActionResult(String value) {
    final normalized = value.trim().toLowerCase();
    return normalized == 'true' || normalized == '1' || normalized == 'success';
  }

  static bool _isLoginRequiredResponse({
    required BookSource source,
    required String url,
    required String body,
    required Map<String, String> headers,
  }) {
    return SourceLoginCheckEvaluator.isLoginRequiredHttpResponse(
      source: source,
      url: url,
      body: body,
      cookie: _cookieFromHeaders(headers),
    );
  }

  static String _cookieFromHeaders(Map<String, String> headers) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == 'cookie') return entry.value;
    }
    return '';
  }

  static List<String> _extractSourceRegexMatches({
    required String content,
    required String? sourceRegex,
    required String baseUrl,
  }) {
    if (content.isEmpty || sourceRegex == null || sourceRegex.trim().isEmpty) {
      return const [];
    }

    final result = <String>[];
    final seen = <String>{};
    for (final rawPattern in sourceRegex.split('\n')) {
      final pattern = rawPattern.trim();
      if (pattern.isEmpty) continue;
      try {
        final regex = RegExp(pattern, dotAll: true, multiLine: true);
        for (final match in regex.allMatches(content)) {
          for (final candidate in _sourceRegexCandidates(match)) {
            for (final normalized in _normalizeSourceRegexValues(
              candidate,
              baseUrl,
            )) {
              if (normalized.isEmpty || !seen.add(normalized)) continue;
              result.add(normalized);
              if (result.length >= 50) return result;
            }
          }
        }
      } catch (e) {
        Logger.warning(
          'sourceRegex rule invalid: $pattern',
          tag: 'Parser',
          error: e,
        );
      }
    }
    return result;
  }

  static List<String> _sourceRegexCandidates(RegExpMatch match) {
    final groups = <String>[];
    for (var i = 1; i <= match.groupCount; i++) {
      final group = match.group(i)?.trim();
      if (group != null && group.isNotEmpty) groups.add(group);
    }
    if (groups.isNotEmpty) return groups;
    final fullMatch = match.group(0)?.trim();
    return fullMatch == null || fullMatch.isEmpty ? const [] : [fullMatch];
  }

  static List<String> _normalizeSourceRegexValues(
    String value,
    String baseUrl,
  ) {
    var result = value
        .trim()
        .replaceAll(r'\/', '/')
        .replaceAll(r'\u002F', '/')
        .replaceAll(r'\u002f', '/')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
    result = result.replaceAll(RegExp(r'''^[\s"'`]+|[\s"'`,;)]+$'''), '');
    try {
      if (result.contains('%2F') ||
          result.contains('%2f') ||
          result.contains('%3A') ||
          result.contains('%3a')) {
        result = Uri.decodeFull(result);
      }
    } catch (_) {
      // Keep the matched value if percent decoding is malformed.
    }
    final direct = _normalizeDirectSourceRegexValue(result, baseUrl);
    if (direct.isNotEmpty) return [direct];

    final nested = <String>[];
    final seen = <String>{};
    for (final url in SourceTypeUtils.extractVideoUrls(result)) {
      if (seen.add(url)) nested.add(url);
    }
    for (final url in ImageUrlExtractor.extractFromHtml(result, baseUrl)) {
      if (seen.add(url)) nested.add(url);
    }
    for (final url in _extractInlineResourceUrls(result, baseUrl)) {
      if (seen.add(url)) nested.add(url);
    }
    return nested;
  }

  static String _normalizeDirectSourceRegexValue(
    String result,
    String baseUrl,
  ) {
    if (result.isEmpty) return '';
    if (result.startsWith('data:image/')) return result;
    final isBareValue = !RegExp(r'''[\s"'`<>]''').hasMatch(result);
    if (!isBareValue) return '';
    if (result.startsWith('//') ||
        result.startsWith('/') ||
        result.startsWith('./') ||
        result.startsWith('../')) {
      return _getAbsoluteUrl(result, baseUrl);
    }
    if (SourceTypeUtils.looksLikeVideoUrl(result) ||
        _looksLikeImageUrl(result)) {
      return result;
    }
    final uri = Uri.tryParse(result);
    if (uri != null && uri.hasScheme && uri.host.isNotEmpty) {
      return result;
    }
    return '';
  }

  static List<String> _extractInlineResourceUrls(String value, String baseUrl) {
    final urls = <String>[];
    final seen = <String>{};
    final pattern = RegExp(
      r'''(?:(?:https?:)?//|/|\./|\.\./)[^\s"'`<>]+?\.(?:m3u8|mp4|flv|webm|mkv|avi|jpg|jpeg|png|gif|webp|bmp|avif)(?:\?[^\s"'`<>]*)?''',
      caseSensitive: false,
    );
    for (final match in pattern.allMatches(value)) {
      final raw = match.group(0);
      if (raw == null || raw.isEmpty) continue;
      final normalized = _normalizeDirectSourceRegexValue(raw, baseUrl);
      if (normalized.isNotEmpty && seen.add(normalized)) {
        urls.add(normalized);
      }
    }
    return urls;
  }

  static String _formatSourceRegexContent(List<String> matches) {
    return matches
        .map(
          (url) => SourceTypeUtils.looksLikeVideoUrl(url) ? '视频地址：$url' : url,
        )
        .join('\n');
  }

  static String _parseContentTitle({
    required String content,
    required ContentRule contentRule,
    required String baseUrl,
    String? redirectUrl,
    Map<String, String>? bookMap,
    Map<String, String>? chapterMap,
    Map<String, String>? sourceMap,
  }) {
    final titleRule = contentRule.title;
    if (content.isEmpty || titleRule == null || titleRule.trim().isEmpty) {
      return '';
    }
    try {
      final rule = AnalyzeRule(baseUrl: baseUrl, redirectUrl: redirectUrl);
      rule.setContent(content);
      if (bookMap != null) rule.setBook(bookMap);
      if (chapterMap != null) rule.setChapter(chapterMap);
      if (sourceMap != null) rule.setSource(sourceMap);
      return TextSanitizer.sourceDisplayText(rule.getString(titleRule)).trim();
    } on SourceJsLibraryException {
      rethrow;
    } catch (e, stackTrace) {
      Logger.warning(
        'ContentRule.title parse failed',
        tag: 'Parser',
        error: e,
        stackTrace: stackTrace,
      );
      return '';
    }
  }

  static List<String> _sourceRegexImageUrls(
    List<String> matches,
    String baseUrl,
  ) {
    final urls = <String>[];
    final seen = <String>{};
    for (final match in matches) {
      final normalized = ImageUrlExtractor.normalizeUrl(match, baseUrl);
      if (!_looksLikeImageUrl(normalized) || !seen.add(normalized)) continue;
      urls.add(normalized);
    }
    return urls;
  }

  static bool _looksLikeImageUrl(String url) {
    if (url.isEmpty) return false;
    final lower = url.toLowerCase();
    if (lower.startsWith('data:image/')) return true;
    return lower.contains('.jpg') ||
        lower.contains('.jpeg') ||
        lower.contains('.png') ||
        lower.contains('.gif') ||
        lower.contains('.webp') ||
        lower.contains('.bmp') ||
        lower.contains('.avif');
  }

  static String _applyReplaceRegex(
    String content,
    String? replaceRegex,
    String baseUrl, {
    Map<String, String>? bookMap,
    Map<String, String>? chapterMap,
    Map<String, String>? sourceMap,
  }) {
    if (replaceRegex == null ||
        replaceRegex.trim().isEmpty ||
        content.isEmpty) {
      return content;
    }

    final rule = AnalyzeRule(baseUrl: baseUrl)..setContent(content);
    if (bookMap != null) rule.setBook(bookMap);
    if (chapterMap != null) rule.setChapter(chapterMap);
    if (sourceMap != null) rule.setSource(sourceMap);
    final ruleResult = rule.getString(replaceRegex);
    if (ruleResult.isNotEmpty) {
      return ruleResult;
    }

    var result = content;
    for (final line in replaceRegex.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || !trimmed.contains('##')) continue;
      final parts = trimmed.split('##');
      if (parts.length < 3) continue;
      final pattern = parts[0].isEmpty ? parts[1] : parts[1];
      final replacement = parts.length >= 3 ? parts[2] : '';
      if (pattern.isEmpty) continue;
      try {
        result = result.replaceAll(
          RegExp(pattern, dotAll: true, multiLine: true),
          replacement,
        );
      } catch (e) {
        Logger.warning('replaceRegex 规则无效: $pattern', tag: 'Parser', error: e);
      }
    }
    return result;
  }

  static _ParsedContent _parseContentResult({
    required String content,
    required ContentRule contentRule,
    required String baseUrl,
    String? redirectUrl,
    Map<String, String>? bookMap,
    Map<String, String>? chapterMap,
    Map<String, String>? sourceMap,
  }) {
    try {
      final rule = AnalyzeRule(baseUrl: baseUrl, redirectUrl: redirectUrl);
      rule.setContent(content);

      // 注入 book/chapter 对象供 JS 规则使用
      if (bookMap != null) rule.setBook(bookMap);
      if (chapterMap != null) rule.setChapter(chapterMap);
      if (sourceMap != null) rule.setSource(sourceMap);

      final contentRuleStr = contentRule.content;
      if (contentRuleStr == null || contentRuleStr.isEmpty) {
        Logger.warning('内容规则为空', tag: 'Parser');
        return const _ParsedContent(text: '', startBrowserRequests: []);
      }

      final result = rule.getString(contentRuleStr);

      // 清理 HTML 标签，保留纯文本
      var cleaned = result;
      if (cleaned.trim().isEmpty) {
        cleaned = _fallbackContentContainerHtml(content);
        if (cleaned.isNotEmpty) {
          Logger.module('parser', '正文规则未命中，使用常见正文容器兜底', tag: 'Parser');
        }
      }
      if (cleaned.contains('<') && cleaned.contains('>')) {
        cleaned = _stripHtmlTags(cleaned);
      }

      final startBrowserRequests = rule.startBrowserRequests;
      cleaned = _cleanParsedContentText(
        TextSanitizer.sourceDisplayText(cleaned),
      );
      if (cleaned.isEmpty && startBrowserRequests.isNotEmpty) {
        cleaned = _formatStartBrowserRequests(startBrowserRequests);
      }
      _logStartBrowserRequests(startBrowserRequests);

      return _ParsedContent(
        text: cleaned,
        startBrowserRequests: startBrowserRequests,
        sourceVariables: rule.storedSourceVariables,
      );
    } on SourceJsLibraryException {
      rethrow;
    } catch (e, stackTrace) {
      Logger.error('解析内容失败', tag: 'Parser', error: e, stackTrace: stackTrace);
      return const _ParsedContent(text: '', startBrowserRequests: []);
    }
  }

  /// 将 JS startBrowser 捕获到的地址转成可显示文本，不主动打开外部浏览器。
  static String _formatStartBrowserRequests(
    List<JsStartBrowserRequest> requests,
  ) {
    final urls = requests
        .map((request) => request.url.trim())
        .where((url) => url.isNotEmpty)
        .toSet()
        .toList();
    if (urls.isEmpty) return '';
    return urls.map((url) => '视频地址：$url').join('\n');
  }

  static List<String> extractVideoUrls(String? content) {
    return SourceTypeUtils.extractVideoUrls(content);
  }

  static bool isVideoBook({
    required Book book,
    BookSource? source,
    BookChapter? chapter,
  }) {
    return SourceTypeUtils.isVideoBook(
      book: book,
      source: source,
      chapter: chapter,
    );
  }

  static void _logStartBrowserRequests(List<JsStartBrowserRequest> requests) {
    final opened = <String>{};
    for (final request in requests) {
      if (request.url.isEmpty || !opened.add(request.url)) continue;
      final uri = Uri.tryParse(request.url);
      if (uri == null || !uri.hasScheme) {
        Logger.warning('[JS] startBrowser URL 无效: ${request.url}', tag: 'Js');
        continue;
      }
      Logger.info('[JS] 捕获 startBrowser: ${request.url}', tag: 'Js');
    }
  }

  static _NextContentUrls _getNextContentUrls({
    required String content,
    required ContentRule contentRule,
    required String baseUrl,
    String? redirectUrl,
    String? nextChapterUrl,
    Map<String, String>? bookMap,
    Map<String, String>? chapterMap,
    Map<String, String>? sourceMap,
  }) {
    if (contentRule.nextContentUrl == null ||
        contentRule.nextContentUrl!.isEmpty) {
      return const _NextContentUrls();
    }

    final ruleStr = contentRule.nextContentUrl!;
    final linkBaseUrl = redirectUrl ?? baseUrl;

    try {
      final rule = AnalyzeRule(baseUrl: baseUrl, redirectUrl: redirectUrl);
      rule.setContent(content);

      // 检查是否为 JSON 数组格式
      if (ruleStr.startsWith('[') && ruleStr.endsWith(']')) {
        try {
          final urls = _filterNextChapterLikeUrls(
            (json.decode(ruleStr) as List<dynamic>)
                .map((e) => e.toString())
                .where((u) => u.isNotEmpty)
                .map((u) => _getAbsoluteUrl(u, linkBaseUrl))
                .where(
                  (u) => !_isSameContentUrl(u, nextChapterUrl, linkBaseUrl),
                )
                .toList(),
            content,
            linkBaseUrl,
          );
          return _NextContentUrls(urls: urls);
        } catch (e) {
          Logger.warning('解析URL数组失败: $ruleStr', tag: 'Parser', error: e);
        }
      }

      // 单个URL
      if (bookMap != null) rule.setBook(bookMap);
      if (chapterMap != null) rule.setChapter(chapterMap);
      if (sourceMap != null) rule.setSource(sourceMap);
      var listUrls = _normalizeNextContentUrls(
        rule.getStringList(ruleStr),
        linkBaseUrl,
        content: content,
        nextChapterUrl: nextChapterUrl,
      );
      final inlineJsIndex = ruleStr.indexOf('@js:');
      if (inlineJsIndex > 0) {
        final selectorUrls = _normalizeNextContentUrls(
          rule.getStringList(ruleStr.substring(0, inlineJsIndex)),
          linkBaseUrl,
          content: content,
          nextChapterUrl: nextChapterUrl,
        );
        if (selectorUrls.length > listUrls.length) {
          listUrls = selectorUrls;
        }
      }
      if (listUrls.isNotEmpty) {
        return _NextContentUrls(
          urls: listUrls,
          sourceVariables: rule.storedSourceVariables,
        );
      }

      // getStringList 取不到（或被过滤成空）时再走一次单值路径：
      // 两者的过滤规则不同，getStringList 空不代表这里也空。
      final nextUrl = rule.getString(ruleStr, isUrl: true);

      // 单值路径也要过形态校验。多值路径在 _normalizeNextContentUrls 里已经过了，
      // 这里漏掉过一次：规则失配时曾把整页 HTML 当地址，拼出畸形 URL 后站点回
      // 400/414，又拿错误页继续拼，一章滚出十几次无效请求。
      if (nextUrl.isNotEmpty && !_looksLikeUrl(nextUrl)) {
        Logger.warning(
          '下一页规则取到的值不像地址，已忽略: 长度=${nextUrl.length}',
          tag: 'Parser',
        );
        return _NextContentUrls(sourceVariables: rule.storedSourceVariables);
      }

      if (nextUrl.isEmpty) {
        // 正文分页的正常终点。此前只有 Rule 模块那条「所有规则均未匹配」，
        // 看着像解析出错，实际是本章最后一页。
        Logger.module('parser', '无下一页，本章分页抓取结束', tag: 'Parser');
        return _NextContentUrls(sourceVariables: rule.storedSourceVariables);
      }

      final absoluteUrl = _getAbsoluteUrl(nextUrl, linkBaseUrl);
      if (absoluteUrl == linkBaseUrl ||
          _isSameContentUrl(absoluteUrl, nextChapterUrl, linkBaseUrl) ||
          _isLikelyNextChapterLink(content, absoluteUrl, linkBaseUrl)) {
        return _NextContentUrls(sourceVariables: rule.storedSourceVariables);
      }
      return _NextContentUrls(
        urls: [absoluteUrl],
        sourceVariables: rule.storedSourceVariables,
      );
    } on SourceJsLibraryException {
      rethrow;
    } catch (e, stackTrace) {
      Logger.error(
        '解析下一页内容URL失败',
        tag: 'Parser',
        error: e,
        stackTrace: stackTrace,
      );
      return const _NextContentUrls();
    }
  }

  static String _getAbsoluteUrl(String url, String baseUrl) {
    return UrlUtils.absolute(url, baseUrl);
  }

  static List<String> _normalizeNextContentUrls(
    Iterable<String> urls,
    String baseUrl, {
    required String content,
    String? nextChapterUrl,
  }) {
    final normalized = urls
        .where((url) => url.trim().isNotEmpty)
        .where(_looksLikeUrl)
        .map((url) => _getAbsoluteUrl(url, baseUrl))
        .where((url) => url != baseUrl)
        .where((url) => !_isSameContentUrl(url, nextChapterUrl, baseUrl))
        .toSet();
    return _filterNextChapterLikeUrls(normalized, content, baseUrl);
  }

  /// 分页规则取到的候选值是否像个 URL。
  ///
  /// 规则没命中时，链式取值有可能把整页 HTML 当作结果交回来。此前会拿它去拼
  /// 绝对地址、发请求、再对错误响应继续拼下一页，一章能套出十几次无效请求。
  static bool _looksLikeUrl(String value) {
    final trimmed = value.trim();
    // 2048 是各浏览器普遍的 URL 长度上限，正常分页地址远小于此。
    if (trimmed.length > 2048) return false;
    if (trimmed.contains('\n') || trimmed.contains('\r')) return false;
    final lower = trimmed.toLowerCase();
    if (lower.contains('<!doctype') ||
        lower.contains('<html') ||
        lower.contains('<script') ||
        lower.contains('</')) {
      return false;
    }
    return true;
  }

  @visibleForTesting
  static bool looksLikeUrlForTest(String value) => _looksLikeUrl(value);

  static List<String> _filterNextChapterLikeUrls(
    Iterable<String> urls,
    String content,
    String baseUrl,
  ) {
    final nextChapterUrls = _nextChapterLikeUrls(content, baseUrl);
    return urls
        .where((url) => !nextChapterUrls.contains(_normalizeComparableUrl(url)))
        .toList();
  }

  static bool _isLikelyNextChapterLink(
    String content,
    String url,
    String baseUrl,
  ) {
    return _nextChapterLikeUrls(
      content,
      baseUrl,
    ).contains(_normalizeComparableUrl(url));
  }

  static Set<String> _nextChapterLikeUrls(String content, String baseUrl) {
    final urls = <String>{};
    try {
      final document = html_parser.parse(content);
      for (final anchor in document.querySelectorAll('a[href]')) {
        final href = anchor.attributes['href']?.trim();
        if (href == null || href.isEmpty) continue;

        final text = anchor.text.replaceAll(RegExp(r'\s+'), '');
        if (text.isEmpty || text.contains('页')) continue;
        if (RegExp(r'^(?:下一|下)(?:章|节|回|话|集|卷)$').hasMatch(text)) {
          urls.add(_normalizeComparableUrl(_getAbsoluteUrl(href, baseUrl)));
        }
      }
    } catch (_) {
      return urls;
    }
    return urls;
  }

  static bool _isSameContentUrl(String url, String? otherUrl, String baseUrl) {
    final other = otherUrl?.trim();
    if (other == null || other.isEmpty) return false;
    return _normalizeComparableUrl(url) ==
        _normalizeComparableUrl(_getAbsoluteUrl(other, baseUrl));
  }

  static String _normalizeComparableUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return url.trim();
    return uri.removeFragment().toString();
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
      'isVolume': '${chapter.isVolume}',
      'isVip': '${chapter.isVip}',
      'isPay': '${chapter.isPay}',
      'resourceUrl': chapter.resourceUrl ?? '',
      'tag': chapter.tag ?? '',
      'start': chapter.start != null ? '${chapter.start}' : '',
      'end': chapter.end != null ? '${chapter.end}' : '',
      'variable': chapter.variable ?? '',
    };
  }

  /// 清理 HTML 标签，保留纯文本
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

  static String _stripHtmlTags(String html) {
    try {
      final normalizedHtml = _normalizeHtmlLineBreaks(html);
      final document = html_parser.parse(normalizedHtml);
      document
          .querySelectorAll('script, style, noscript')
          .forEach((e) => e.remove());
      final text = document.body?.text ?? '';
      if (text.isNotEmpty) {
        return text.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
      }
      Logger.module('parser', 'HTML清理: html包解析返回空文本，使用降级正则', tag: 'Parser');
    } catch (e) {
      Logger.module('parser', 'HTML清理: html包解析异常，使用降级正则', tag: 'Parser');
    }

    // 降级正则清理
    var cleaned = html;

    // 移除 script 标签
    final scriptRemoved = cleaned.replaceAll(
      RegExp(r'<script[^>]*>.*?</script>', dotAll: true, caseSensitive: false),
      '',
    );
    if (scriptRemoved.length != cleaned.length) {
      cleaned = scriptRemoved;
    }

    // 移除 style 标签
    final styleRemoved = cleaned.replaceAll(
      RegExp(r'<style[^>]*>.*?</style>', dotAll: true, caseSensitive: false),
      '',
    );
    if (styleRemoved.length != cleaned.length) {
      cleaned = styleRemoved;
    }

    // 将 <br> 转换为换行
    final brConverted = cleaned.replaceAll(
      RegExp(r'<br\s*/?>', caseSensitive: false),
      '\n',
    );
    if (brConverted != cleaned) {
      cleaned = brConverted;
    }

    // 移除其他 HTML 标签
    final tagRemoved = cleaned.replaceAll(RegExp(r'<[^>]+>'), '');
    if (tagRemoved.length != cleaned.length) {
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
    return result;
  }

  static String _normalizeHtmlLineBreaks(String html) {
    return html
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(
          RegExp(
            r'</(?:p|div|section|article|li|h[1-6]|tr|blockquote)>',
            caseSensitive: false,
          ),
          '\n',
        )
        .replaceAll(
          RegExp(
            r'<(?:p|div|section|article|li|h[1-6]|tr|blockquote)(?:\s[^>]*)?>',
            caseSensitive: false,
          ),
          '\n',
        );
  }

  static String _fallbackContentContainerHtml(String html) {
    if (html.trim().isEmpty) return '';
    try {
      final document = html_parser.parse(html);
      const selectors = [
        '#nr1',
        '#nr',
        '.nr_nr',
        '#content',
        '#chaptercontent',
        '#chapter_content',
        '.chapter-content',
        '.chapterContent',
        '.page-content',
        '.read-content',
        '.content',
        'article',
      ];
      for (final selector in selectors) {
        final element = document.querySelector(selector);
        if (element == null) continue;
        element.querySelectorAll('script, style, noscript').forEach((e) {
          e.remove();
        });
        final text = element.text.replaceAll(RegExp(r'\s+'), '');
        if (text.length >= 20) return element.innerHtml;
      }
    } catch (e) {
      Logger.module('parser', '正文容器兜底解析失败: $e', tag: 'Parser');
    }
    return '';
  }

  static String _cleanParsedContentText(String text) {
    final lines = text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n');
    final cleaned = <String>[];
    var previousBlank = false;

    for (final rawLine in lines) {
      var line = rawLine
          .replaceAll('\u00a0', ' ')
          .replaceAll(RegExp(r'[ \t　]+'), ' ')
          .trim();
      line = line.replaceAll(
        RegExp(r'\s*[\(（]第\s*\d+\s*/\s*\d+\s*页[\)）]\s*'),
        '',
      );
      if (_isBoilerplateContentLine(line)) continue;

      if (line.isEmpty) {
        if (!previousBlank && cleaned.isNotEmpty) {
          cleaned.add('');
          previousBlank = true;
        }
        continue;
      }

      cleaned.add(line);
      previousBlank = false;
    }

    while (cleaned.isNotEmpty && cleaned.last.isEmpty) {
      cleaned.removeLast();
    }
    return cleaned.join('\n').trim();
  }

  static bool _isBoilerplateContentLine(String line) {
    if (line.isEmpty) return false;
    final compact = line.replaceAll(RegExp(r'\s+'), '');
    if (compact.isEmpty) return false;
    final boilerplatePatterns = [
      RegExp(r'^最新网址[:：]', caseSensitive: false),
      RegExp(r'加入书架.*看书不迷路'),
      RegExp(r'标记书签.*方便阅读'),
      RegExp(r'本章未完.*下一页继续阅读'),
      RegExp(r'百度搜索.*全集.*下载'),
      RegExp(r'佰度搜索.*全集.*下载'),
    ];
    return boilerplatePatterns.any((pattern) => pattern.hasMatch(compact));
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
    Logger.module('parser', '获取漫画章节图片: ${chapter.title}', tag: 'Parser');

    // 如果已有缓存的图片 URL，直接返回
    if (chapter.imageUrls.isNotEmpty && !forceRefresh) {
      return chapter.imageUrls;
    }

    if (cacheDao != null) {
      final key = imageCacheKey(book.bookUrl, chapter.url);
      if (forceRefresh) {
        await cacheDao.deleteCache(key);
      } else {
        final cached = await cacheDao.getCacheValue(key);
        if (cached != null && cached.isNotEmpty) {
          try {
            final decoded = json.decode(cached);
            if (decoded is List) {
              final imageUrls = decoded
                  .whereType<String>()
                  .where((url) => url.trim().isNotEmpty)
                  .toList();
              if (imageUrls.isNotEmpty) {
                Logger.module(
                  'cache',
                  '命中漫画图片缓存: ${chapter.title} (${imageUrls.length} 张)',
                  tag: 'Cache',
                );
                return imageUrls;
              }
            }
          } catch (e) {
            Logger.warning('漫画图片缓存解析失败，重新请求: $key', tag: 'Cache', error: e);
            await cacheDao.deleteCache(key);
          }
        }
      }
    }

    final contentRule = source.contentRule;
    if (contentRule == null) {
      Logger.warning(
        '书源未配置 ContentRule: ${source.bookSourceUrl}',
        tag: 'Parser',
      );
      return [];
    }

    if (!SourceJsLibrary.isActiveFor(source.bookSourceUrl, source.jsLib)) {
      try {
        return await SourceJsLibrary.run(
          sourceKey: source.bookSourceUrl,
          jsLib: source.jsLib,
          action: () => getChapterImages(
            source: source,
            book: book,
            chapter: chapter,
            cacheDao: cacheDao,
            forceRefresh: forceRefresh,
          ),
        );
      } catch (e, stackTrace) {
        Logger.error(
          '漫画 JS 库准备失败',
          tag: 'Parser',
          error: e,
          stackTrace: stackTrace,
        );
        return [];
      }
    }

    // 使用 AnalyzeUrl 解析章节 URL 配置
    final analyzeUrl = AnalyzeUrl(
      rawUrl: chapter.url,
      baseUrl: book.bookUrl,
      headerMap: _headersForRequest(
        source,
        chapter.url,
        bookMap: _bookToJsMap(book),
        chapterMap: _chapterToJsMap(chapter),
      ),
      bookInfo: _bookToJsMap(book),
      chapterInfo: _chapterToJsMap(chapter),
      sourceInfo: _sourceToJsMap(source),
      sourceKey: source.bookSourceUrl,
      concurrentRate: source.concurrentRate,
    );

    try {
      String? response;

      if (analyzeUrl.useWebView) {
        Logger.module(
          'network',
          '漫画 WebView 加载: ${analyzeUrl.url}',
          tag: 'Network',
        );
        response = await _loadWithWebView(
          analyzeUrl.url,
          webJs: analyzeUrl.webJs,
          headers: analyzeUrl.headers,
          proxy: analyzeUrl.proxy,
        );
      } else {
        response = await analyzeUrl.request();
      }

      if (response == null) {
        Logger.warning('漫画页面响应为空: ${analyzeUrl.url}', tag: 'Network');
        return [];
      }
      final responseUrl = analyzeUrl.responseUrl;

      // 使用内容规则提取内容（保留 HTML）
      if (_isLoginRequiredResponse(
        source: source,
        url: responseUrl,
        body: response,
        headers: analyzeUrl.headers,
      )) {
        return [];
      }

      final sourceRegexImageUrls = _sourceRegexImageUrls(
        _extractSourceRegexMatches(
          content: response,
          sourceRegex: contentRule.sourceRegex,
          baseUrl: responseUrl,
        ),
        responseUrl,
      );
      if (sourceRegexImageUrls.isNotEmpty) {
        if (cacheDao != null) {
          final key = imageCacheKey(book.bookUrl, chapter.url);
          await cacheDao.saveCache(
            key,
            json.encode(sourceRegexImageUrls),
            0,
            bookUrl: book.bookUrl,
            kind: 'image',
          );
        }
        Logger.module(
          'parser',
          'sourceRegex matched ${sourceRegexImageUrls.length} manga image(s)',
          tag: 'Parser',
        );
        return sourceRegexImageUrls;
      }

      final rule = AnalyzeRule(
        baseUrl: analyzeUrl.url,
        redirectUrl: responseUrl,
      );
      rule.setContent(response);

      // 注入 book/chapter 对象供 JS 规则使用
      rule.setBook(_bookToJsMap(book));
      rule.setChapter(_chapterToJsMap(chapter));
      rule.setSource(_sourceToJsMap(source));

      final contentRuleStr = contentRule.content;
      String htmlContent;
      if (contentRuleStr != null && contentRuleStr.isNotEmpty) {
        htmlContent = rule.getString(contentRuleStr);
      } else {
        htmlContent = response;
      }

      final htmlSourceRegexImageUrls = _sourceRegexImageUrls(
        _extractSourceRegexMatches(
          content: htmlContent,
          sourceRegex: contentRule.sourceRegex,
          baseUrl: responseUrl,
        ),
        responseUrl,
      );
      if (htmlSourceRegexImageUrls.isNotEmpty) {
        if (cacheDao != null) {
          final key = imageCacheKey(book.bookUrl, chapter.url);
          await cacheDao.saveCache(
            key,
            json.encode(htmlSourceRegexImageUrls),
            0,
            bookUrl: book.bookUrl,
            kind: 'image',
          );
        }
        Logger.module(
          'parser',
          'sourceRegex matched ${htmlSourceRegexImageUrls.length} parsed manga image(s)',
          tag: 'Parser',
        );
        return htmlSourceRegexImageUrls;
      }

      // 提取图片 URL
      final imageUrls = ImageUrlExtractor.extractFromHtml(
        htmlContent,
        responseUrl,
      );

      if (cacheDao != null && imageUrls.isNotEmpty) {
        final key = imageCacheKey(book.bookUrl, chapter.url);
        await cacheDao.saveCache(
          key,
          json.encode(imageUrls),
          0,
          bookUrl: book.bookUrl,
          kind: 'image',
        );
        Logger.module(
          'cache',
          '保存漫画图片缓存: ${chapter.title} (${imageUrls.length} 张)',
          tag: 'Cache',
        );
      }

      return imageUrls;
    } catch (e, stackTrace) {
      Logger.error('获取漫画图片失败', tag: 'Parser', error: e, stackTrace: stackTrace);
      return [];
    }
  }

  /// 检查书源是否为漫画类型
  static bool isMangaSource(BookSource source) {
    return source.bookSourceType == SourceTypeUtils.bookSourceTypeImage;
  }

  /// 检查书籍是否为漫画类型
  static bool isMangaBook(Book book) {
    return SourceTypeUtils.hasBookType(book, SourceTypeUtils.bookTypeImage);
  }
}
