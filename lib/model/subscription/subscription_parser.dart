import 'dart:collection';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:html/parser.dart' as html_parser;
import '../../data/database/app_database.dart';
import '../../analyzer/analyze_rule.dart';
import '../../analyzer/js_http_response.dart';
import '../../analyzer/js_http_script.dart';
import '../../utils/legado_url_parser.dart';
import '../../analyzer/source_js_library.dart';
import '../../utils/logger.dart';
import '../../utils/source_header_resolver.dart';
import '../../utils/source_cookie_store.dart';
import '../../utils/source_login_header_store.dart';
import '../../utils/source_request_headers.dart';
import '../../utils/source_login_check_evaluator.dart';
import 'subscription_login_support.dart';
import '../../utils/url_utils.dart';
import '../dio_helper.dart';
import '../analyze_url.dart';
import '../rss_service.dart';

/// 订阅源解析服务
/// 支持从源仓库网站抓取并解析书源列表
class SubscriptionRequestConfig {
  final Map<String, dynamic> headers;
  // Source/URL headers without the automatic login/cookie snapshot. Recovery
  // requests must obtain those dynamic values from the store at send time.
  final Map<String, String> scriptHeaders;
  final String? proxy;

  const SubscriptionRequestConfig({
    required this.headers,
    this.scriptHeaders = const {},
    this.proxy,
  });
}

/// The first top-level WebView navigation for a subscription category.
///
/// Cookie is installed through WebView2's cookie manager so browser-managed
/// redirects keep normal domain scoping. User-Agent is applied to the WebView
/// settings; the remaining headers are attached to just the initial request.
class SubscriptionWebViewRequest {
  final String url;
  final String method;
  final Map<String, String> headers;
  final String userAgent;
  final bool hasCustomUserAgent;
  final String? cookie;
  final Uint8List? body;
  final String? webJs;
  final int webViewDelayTime;

  bool get requiresCustomNavigation =>
      method != 'GET' || body != null || headers.isNotEmpty;

  const SubscriptionWebViewRequest({
    required this.url,
    required this.method,
    required this.headers,
    required this.userAgent,
    required this.hasCustomUserAgent,
    required this.cookie,
    required this.body,
    required this.webJs,
    required this.webViewDelayTime,
  });
}

class SubscriptionParser {
  // ========== 订阅源 JSON 导入 ==========

  /// 从 JSON 字符串解析订阅源配置（支持单个或数组）
  static List<SubscriptionSourceConfig> parseSourceJson(String jsonStr) {
    final configs = <SubscriptionSourceConfig>[];

    try {
      final dynamic data = json.decode(jsonStr);

      if (data is List) {
        // 数组格式：多个订阅源
        for (final item in data) {
          if (item is Map<String, dynamic>) {
            final config = _parseSourceConfig(item);
            if (config != null) configs.add(config);
          }
        }
      } else if (data is Map<String, dynamic>) {
        // 单个订阅源
        final config = _parseSourceConfig(data);
        if (config != null) configs.add(config);
      }
    } catch (e) {
      LogHelper.error('[订阅源] JSON 解析失败', error: e);
    }

    return configs;
  }

  /// 解析单个订阅源配置
  static SubscriptionSourceConfig? _parseSourceConfig(
    Map<String, dynamic> json,
  ) {
    final rawUrl = json['sourceUrl']?.toString();
    if (rawUrl == null || rawUrl.isEmpty) return null;

    // Keep the historical DB identity stable. When the source address is also
    // a request rule, preserve it in the existing default category slot.
    final sourceUrl = _cleanUrl(rawUrl);
    final sourceName = json['sourceName']?.toString() ?? '未命名';
    final sortUrl = json['sortUrl']?.toString();

    // 辅助：优先取 articleXxx，其次取 ruleXxx（兼容原项目两种命名）
    String? rule(String articleKey, String ruleKey) =>
        json[articleKey]?.toString() ?? json[ruleKey]?.toString();

    return SubscriptionSourceConfig(
      sourceUrl: sourceUrl,
      sourceName: sourceName,
      sourceIcon: json['sourceIcon']?.toString(),
      sourceGroup: json['sourceGroup']?.toString(),
      sourceComment: json['sourceComment']?.toString(),
      enabled: json['enabled'] as bool? ?? true,
      customOrder: json['customOrder'] as int? ?? 0,
      singleUrl: json['singleUrl'] as bool? ?? false,
      enableJs: json['enableJs'] as bool? ?? false,
      // Android RssSource defaults this field to true. Keep an explicit false
      // from imported JSON while matching that default for new imports.
      enabledCookieJar: json['enabledCookieJar'] as bool? ?? true,
      loadWithBaseUrl: json['loadWithBaseUrl'] as bool? ?? false,
      cacheFirst: json['cacheFirst'] as bool? ?? false,
      preload: json['preload'] as bool? ?? false,
      showWebLog: json['showWebLog'] as bool? ?? false,
      lastUpdateTime: json['lastUpdateTime'] as int? ?? 0,
      articleStyle: json['articleStyle'] as int? ?? 0,
      header: json['header']?.toString(),
      variable: json['variable']?.toString(),
      variableComment: json['variableComment']?.toString(),
      sortUrl:
          (sortUrl == null || sortUrl.trim().isEmpty) &&
              parseUrlWithConfig(rawUrl).config.isNotEmpty
          ? '$sourceName::$rawUrl'
          : sortUrl,
      jsLib: json['jsLib']?.toString(),
      concurrentRate: json['concurrentRate']?.toString(),
      loginUrl: json['loginUrl']?.toString(),
      loginUi: json['loginUi']?.toString(),
      loginCheckJs: json['loginCheckJs']?.toString(),
      injectJs: json['injectJs']?.toString(),
      jsUrlInterceptor:
          json['jsUrlInterceptor']?.toString() ??
          json['shouldOverrideUrlLoading']?.toString(),
      style: json['style']?.toString(),
      // 解析规则（兼容两种命名）
      articleListRule: rule('articleListRule', 'ruleArticles'),
      articleTitleRule: rule('articleTitleRule', 'ruleTitle'),
      articleDescriptionRule: rule('articleDescriptionRule', 'ruleDescription'),
      articleContentRule: rule('articleContentRule', 'ruleContent'),
      articleUrlRule: rule('articleUrlRule', 'ruleLink'),
      articleImageRule: rule('articleImageRule', 'ruleImage'),
      articleTimeRule: rule('articleTimeRule', 'rulePubDate'),
      // 保留桌面字段优先级；Android 正式字段优先于历史别名。
      articleNextPageRule:
          rule('articleNextPageRule', 'ruleNextPage') ??
          json['ruleNextArticles']?.toString(),
      // 内容处理
      coverDecodeJs: json['coverDecodeJs']?.toString(),
      contentWhitelist: json['contentWhitelist']?.toString(),
      contentBlacklist: json['contentBlacklist']?.toString(),
    );
  }

  /// 将订阅源配置转换为数据库 Companion
  static SubscriptionSourcesCompanion configToCompanion(
    SubscriptionSourceConfig config,
  ) {
    return SubscriptionSourcesCompanion.insert(
      sourceUrl: config.sourceUrl,
      sourceName: Value(config.sourceName),
      sourceIcon: Value(config.sourceIcon),
      sourceGroup: Value(config.sourceGroup),
      sourceComment: Value(config.sourceComment),
      enabled: Value(config.enabled),
      customOrder: Value(config.customOrder),
      singleUrl: Value(config.singleUrl),
      enableJs: Value(config.enableJs),
      enabledCookieJar: Value(config.enabledCookieJar),
      loadWithBaseUrl: Value(config.loadWithBaseUrl),
      cacheFirst: Value(config.cacheFirst),
      preload: Value(config.preload),
      showWebLog: Value(config.showWebLog),
      lastUpdateTime: Value(config.lastUpdateTime),
      articleStyle: Value(config.articleStyle),
      header: Value(config.header),
      variable: Value(config.variable),
      variableComment: Value(config.variableComment),
      sortUrl: Value(config.sortUrl),
      jsLib: Value(config.jsLib),
      concurrentRate: Value(config.concurrentRate),
      loginUrl: Value(config.loginUrl),
      loginUi: Value(config.loginUi),
      loginCheckJs: Value(config.loginCheckJs),
      injectJs: Value(config.injectJs),
      jsUrlInterceptor: Value(config.jsUrlInterceptor),
      style: Value(config.style),
      articleListRule: Value(config.articleListRule),
      articleTitleRule: Value(config.articleTitleRule),
      articleDescriptionRule: Value(config.articleDescriptionRule),
      articleContentRule: Value(config.articleContentRule),
      articleUrlRule: Value(config.articleUrlRule),
      articleImageRule: Value(config.articleImageRule),
      articleTimeRule: Value(config.articleTimeRule),
      articleNextPageRule: Value(config.articleNextPageRule),
      coverDecodeJs: Value(config.coverDecodeJs),
      contentWhitelist: Value(config.contentWhitelist),
      contentBlacklist: Value(config.contentBlacklist),
    );
  }

  // ========== 文章抓取与解析 ==========

  /// 抓取订阅源内容，返回解析出的文章列表
  static Future<List<SubscriptionArticleData>> fetchArticles({
    required String sourceUrl,
    String? header,
    SubscriptionSource? sourceRule,
  }) async {
    return (await fetchArticlesPage(
      sourceUrl: sourceUrl,
      header: header,
      sourceRule: sourceRule,
    )).articles;
  }

  /// 抓取订阅源的一页文章，并解析下一页地址。
  static Future<SubscriptionArticlePageResult> fetchArticlesPage({
    required String sourceUrl,
    String? header,
    SubscriptionSource? sourceRule,
    int page = 1,
    String? articleSourceUrl,
    String? pageTemplateUrl,
    Set<String> loadedRequestKeys = const {},
  }) async {
    final sourceKey = _sourceKey(sourceUrl, sourceRule);
    if (!SourceJsLibrary.isActiveFor(sourceKey, sourceRule?.jsLib)) {
      return SourceJsLibrary.run(
        sourceKey: sourceKey,
        jsLib: sourceRule?.jsLib,
        action: () => fetchArticlesPage(
          sourceUrl: sourceUrl,
          header: header,
          sourceRule: sourceRule,
          page: page,
          articleSourceUrl: articleSourceUrl,
          pageTemplateUrl: pageTemplateUrl,
          loadedRequestKeys: loadedRequestKeys,
        ),
      );
    }
    final requestUrl = resolveRequestUrl(sourceUrl, page: page);
    LogHelper.info('[订阅源] 抓取内容: ${parseUrlWithConfig(requestUrl).url}');

    try {
      final requestKeys = <String>{};
      final response = await _fetchResponse(
        requestUrl,
        sourceKey: sourceKey,
        source: sourceRule,
        header: header ?? sourceRule?.header,
        page: page,
        loadedRequestKeys: loadedRequestKeys,
        requestKeys: requestKeys,
      );
      final responseUrl = DioHelper.responseUri(response).toString();

      var content = response.data?.toString();
      if (content == null || content.isEmpty) {
        LogHelper.warning('[订阅源] 内容为空: ${parseUrlWithConfig(requestUrl).url}');
        return SubscriptionArticlePageResult.empty(requestUrl: requestUrl);
      }

      // 检测并处理加密内容
      if (_isEncryptedPage(content)) {
        LogHelper.info('[订阅源] 检测到加密页面，尝试解密...');
        final decrypted = await _decryptPage(content, responseUrl);
        if (decrypted != null && decrypted.isNotEmpty) {
          content = decrypted;
          LogHelper.info('[订阅源] 解密成功');
        } else {
          LogHelper.warning('[订阅源] 解密失败，尝试直接解析');
        }
      } else if (_isJsRedirectPage(content)) {
        // JS 重定向页面需要 WebView 执行
        LogHelper.warning('[订阅源] 检测到 JS 重定向页面，需要使用 WebView 模式');
        LogHelper.info('[订阅源] 建议：在订阅源配置中启用 WebView 模式（添加 {"webView": true}）');
        return SubscriptionArticlePageResult.empty(requestUrl: requestUrl);
      }

      final parsed = await SourceJsLibrary.run(
        sourceKey: sourceKey,
        jsLib: sourceRule?.jsLib,
        action: () {
          final articles =
              sourceRule != null &&
                  sourceRule.articleListRule != null &&
                  sourceRule.articleListRule!.trim().isNotEmpty
              ? _parseWithRules(content!, responseUrl, sourceRule)
              : _parseContent(
                  content!,
                  responseUrl,
                  hasContentRule:
                      sourceRule?.articleContentRule?.trim().isNotEmpty == true,
                );
          final storedArticles = articles
              .map(
                (article) =>
                    article.withSourceUrl(articleSourceUrl ?? requestUrl),
              )
              .toList();
          final nextPageUrl = sourceRule == null
              ? null
              : _parseNextPageUrl(
                  content,
                  responseUrl,
                  sourceRule,
                  pageTemplateUrl: pageTemplateUrl ?? sourceUrl,
                );
          return (storedArticles, nextPageUrl);
        },
      );
      var nextPageUrl = parsed.$2;
      // A literal GET link with no source headers has a known identity without
      // evaluating scripts. Response-only options do not change that identity.
      if ((header ?? sourceRule?.header ?? '').trim().isEmpty &&
          nextPageUrl != null) {
        final next = LegadoUrlParser.splitOptions(nextPageUrl);
        if (UrlUtils.isHttpUrl(next.url) &&
            !RegExp(r'[{}<>]|@js:|,').hasMatch(next.url) &&
            !RegExp(
              r'\{\{|%7b|<|@js:',
              caseSensitive: false,
            ).hasMatch(nextPageUrl) &&
            next.options.keys.every(
              (key) => const {'bodyJs', 'type', 'retry'}.contains(key),
            )) {
          final nextKey = _pageRequestKey(method: 'GET', url: next.url);
          if (requestKeys.contains(nextKey) ||
              loadedRequestKeys.contains(nextKey)) {
            nextPageUrl = null;
          }
        }
      }
      return SubscriptionArticlePageResult(
        articles: parsed.$1,
        nextPageUrl: nextPageUrl,
        requestUrl: responseUrl,
        requestKeys: requestKeys,
      );
    } on _RepeatedSubscriptionPage {
      return SubscriptionArticlePageResult.empty(requestUrl: requestUrl);
    } catch (e, stackTrace) {
      LogHelper.error(
        '[订阅源] 抓取失败: ${parseUrlWithConfig(requestUrl).url}',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  static Future<String> fetchArticleContent({
    required String articleUrl,
    required SubscriptionSource source,
  }) async {
    final sourceKey = _sourceKey(source.sourceUrl, source);
    if (!SourceJsLibrary.isActiveFor(sourceKey, source.jsLib)) {
      return SourceJsLibrary.run(
        sourceKey: sourceKey,
        jsLib: source.jsLib,
        action: () =>
            fetchArticleContent(articleUrl: articleUrl, source: source),
      );
    }
    LogHelper.info('[订阅源] 抓取文章正文: ${parseUrlWithConfig(articleUrl).url}');
    final response = await _fetchResponse(
      articleUrl,
      sourceKey: sourceKey,
      source: source,
      header: source.header,
    );
    var content = response.data?.toString() ?? '';
    if (content.trim().isEmpty) return '';

    if (_isEncryptedPage(content)) {
      content = await _decryptPage(content, articleUrl) ?? content;
    }
    final rule = source.articleContentRule?.trim() ?? '';
    if (rule.isEmpty) return content;

    return SourceJsLibrary.run(
      sourceKey: sourceKey,
      jsLib: source.jsLib,
      action: () {
        final analyzer =
            AnalyzeRule(baseUrl: DioHelper.responseUri(response).toString())
              ..setContent(content)
              ..setSource(_sourceRuleContext(source));
        return analyzer.getString(rule).trim();
      },
    );
  }

  // Called inside the source library binding, before field parsing. A fresh
  // client owns each request and is closed even for an HTTP error.
  static Future<Response<String>> _fetchResponse(
    String url, {
    required String sourceKey,
    required SubscriptionSource? source,
    required String? header,
    int page = 1,
    Set<String> loadedRequestKeys = const {},
    Set<String>? requestKeys,
  }) async {
    final request = LegadoUrlParser.parse(
      url,
      baseUrl: sourceKey,
      variables: {
        'page': page,
        'source': source?.toJson() ?? {'sourceUrl': sourceKey},
      },
    );
    if (!UrlUtils.isHttpUrl(request.url)) {
      throw StateError('订阅请求地址必须为 HTTP 或 HTTPS');
    }
    final enabledCookieJar = source?.enabledCookieJar == true;
    final config = requestConfigFor(
      sourceUrl: request.url,
      header: header,
      urlHeaders: request.headers ?? const {},
      enabledCookieJar: enabledCookieJar,
      sourceInfo: source?.toJson() ?? {'sourceUrl': sourceKey},
    );
    final analyzer = AnalyzeUrl.fromParsed(
      request,
      requestHeaders: config.headers.map(
        (key, value) => MapEntry(key, '$value'),
      ),
      baseUrl: sourceKey,
      sourceKey: sourceKey,
      sourceInfo:
          source?.toJson().map(
            (key, value) => MapEntry(key, value?.toString() ?? ''),
          ) ??
          {'sourceUrl': sourceKey},
      concurrentRate: source?.concurrentRate,
      enabledCookieJar: enabledCookieJar,
      proxy: config.proxy,
    );
    final requestKey = _pageRequestKey(
      method: analyzer.method.name,
      url: analyzer.url,
      body: analyzer.body,
      explicitHeaders: config.scriptHeaders,
    );
    if (loadedRequestKeys.contains(requestKey)) {
      throw const _RepeatedSubscriptionPage();
    }
    final loginSource = source?.toLoginBookSource();
    final hasCheck =
        loginSource != null && SourceLoginCheckEvaluator.hasCheck(loginSource);
    var response = await analyzer.requestTextResponse(
      allowHttpErrors: hasCheck,
    );
    if (hasCheck) {
      final responseUrl = DioHelper.responseUri(response).toString();
      final checked = await SourceLoginCheckEvaluator.evaluateResponse(
        source: loginSource,
        sourceInfo: source!.toJson(),
        response: JsHttpResponse(
          body: response.data ?? '',
          url: responseUrl,
          statusCode: response.statusCode ?? 0,
          statusMessage: response.statusMessage ?? '',
          headers: response.headers.map,
          callTime: response.extra['callTime'] as int? ?? 0,
        ),
        fetch: (http) {
          final auxiliary = AnalyzeUrl.fromJsRequest(
            http,
            baseUrl: responseUrl,
            headerMap: config.scriptHeaders,
            sourceInfo: analyzer.sourceInfo,
            sourceKey: sourceKey,
            concurrentRate: source.concurrentRate,
            enabledCookieJar: enabledCookieJar,
          );
          auxiliary.proxy ??= analyzer.proxy;
          // Main request released its slot before loginCheck. Each auxiliary
          // request acquires the same source limiter, including rate=1.
          return auxiliary.requestJsResponse(http);
        },
      );
      if (checked.allowed == false) {
        throw StateError('订阅源需要登录，请登录后重试');
      }
      final replacement = checked.replacement;
      if (replacement != null) {
        response = Response<String>(
          data: replacement.body,
          requestOptions: RequestOptions(path: replacement.url),
          statusCode: replacement.statusCode,
          statusMessage: replacement.statusMessage,
          headers: Headers.fromMap(replacement.headers),
          extra: {'callTime': replacement.callTime},
        );
      }
    }
    final status = response.statusCode ?? 0;
    if (status < 200 || status >= 300) {
      throw DioException.badResponse(
        statusCode: status,
        requestOptions: response.requestOptions,
        response: response,
      );
    }
    // GET redirects and recovered responses may return an already loaded page.
    // Keep POST identity tied to its body, even when it redirects to a shared URL.
    final responseKey = analyzer.method == RequestMethod.GET
        ? _pageRequestKey(
            method: analyzer.method.name,
            url: DioHelper.responseUri(response).toString(),
            explicitHeaders: config.scriptHeaders,
          )
        : requestKey;
    if (loadedRequestKeys.contains(responseKey)) {
      throw const _RepeatedSubscriptionPage();
    }
    requestKeys?.addAll({requestKey, responseKey});
    return response;
  }

  // Hash prepared request values, not source templates or automatic auth state.
  // Normalizing header names/order keeps equivalent explicit headers identical.
  static String _pageRequestKey({
    required String method,
    required String url,
    String? body,
    Map<String, String> explicitHeaders = const {},
  }) {
    // Fragments are local document anchors and never identify an HTTP page.
    final networkUrl = Uri.tryParse(url)?.removeFragment().toString() ?? url;
    final headers = SplayTreeMap<String, String>();
    for (final entry in explicitHeaders.entries) {
      headers[entry.key.toLowerCase()] = entry.value;
    }
    return sha256
        .convert(
          utf8.encode(
            jsonEncode([
              method,
              networkUrl,
              method == 'POST' ? body : null,
              headers,
            ]),
          ),
        )
        .toString();
  }

  static String _sourceKey(
    String requestSourceUrl,
    SubscriptionSource? source,
  ) => parseUrlWithConfig(source?.sourceUrl ?? requestSourceUrl).url;

  /// 使用规则解析文章列表
  static List<SubscriptionArticleData> _parseWithRules(
    String content,
    String sourceUrl,
    SubscriptionSource rule,
  ) {
    final articles = <SubscriptionArticleData>[];
    final analyzedArticles = _parseWithAnalyzeRule(content, sourceUrl, rule);
    if (analyzedArticles.isNotEmpty) {
      return analyzedArticles;
    }

    try {
      // 简单的规则解析实现
      // 这里可以根据需要扩展为完整的 XPath/CSS 解析
      final listRule = rule.articleListRule;
      if (listRule == null || listRule.isEmpty) return [];

      // 使用正则匹配文章列表
      final listRegex = RegExp(listRule, caseSensitive: false);
      final matches = listRegex.allMatches(content);

      for (final match in matches) {
        final title = _extractByRule(match, rule.articleTitleRule);
        final url = _extractByRule(match, rule.articleUrlRule);
        final time = _extractByRule(match, rule.articleTimeRule);

        if (title != null && url != null) {
          articles.add(
            SubscriptionArticleData(
              sourceUrl: sourceUrl,
              title: title,
              articleUrl: _resolveUrl(url, sourceUrl),
              publishTime: _parseTimestamp(time),
            ),
          );
        }
      }
    } catch (e) {
      LogHelper.error('[订阅源] 规则解析失败', error: e);
    }

    return articles;
  }

  /// 从匹配结果中提取内容
  static List<SubscriptionArticleData> parseWithRulesForTest(
    String content,
    String sourceUrl,
    SubscriptionSource rule,
  ) {
    return _parseWithRules(content, sourceUrl, rule);
  }

  static SubscriptionArticlePageResult parseArticlePageForTest({
    required String content,
    required String pageUrl,
    required SubscriptionSource source,
    String? pageTemplateUrl,
  }) {
    return SubscriptionArticlePageResult(
      articles: _parseWithRules(content, pageUrl, source),
      nextPageUrl: _parseNextPageUrl(
        content,
        pageUrl,
        source,
        pageTemplateUrl: pageTemplateUrl ?? pageUrl,
      ),
      requestUrl: pageUrl,
    );
  }

  static String? _parseNextPageUrl(
    String content,
    String pageUrl,
    SubscriptionSource source, {
    required String pageTemplateUrl,
  }) {
    final rule = source.articleNextPageRule?.trim() ?? '';
    if (rule.isEmpty) return null;
    if (rule.toUpperCase() == 'PAGE') return pageTemplateUrl;

    final analyzer = AnalyzeRule(baseUrl: pageUrl)
      ..setContent(content)
      ..setSource(_sourceRuleContext(source));
    final value = analyzer.getString(rule, isUrl: true).trim();
    return value.isEmpty ? null : _resolveUrl(value, pageUrl);
  }

  static List<SubscriptionArticleData> _parseWithAnalyzeRule(
    String content,
    String sourceUrl,
    SubscriptionSource rule,
  ) {
    final listRule = rule.articleListRule;
    if (listRule == null || listRule.isEmpty) return [];

    try {
      final analyzer = AnalyzeRule(baseUrl: sourceUrl)
        ..setContent(content)
        ..setSource(_sourceRuleContext(rule));
      final elements = analyzer.getElementHtmlList(listRule);
      if (elements.isEmpty) return [];

      final articles = <SubscriptionArticleData>[];
      for (final item in elements) {
        final itemRule = AnalyzeRule(baseUrl: sourceUrl)
          ..setContent(item)
          ..setSource(_sourceRuleContext(rule));
        final title = _extractArticleField(itemRule, rule.articleTitleRule);
        final url = _extractArticleField(
          itemRule,
          rule.articleUrlRule,
          isUrl: true,
        );
        if (title.isEmpty || url.isEmpty) continue;

        final description = _extractArticleField(
          itemRule,
          rule.articleDescriptionRule,
        );
        final articleContent = _extractArticleField(
          itemRule,
          rule.articleContentRule,
        );
        final imageUrl = _extractArticleField(
          itemRule,
          rule.articleImageRule,
          isUrl: true,
        );
        final time = _extractArticleField(itemRule, rule.articleTimeRule);

        articles.add(
          SubscriptionArticleData(
            sourceUrl: sourceUrl,
            title: title,
            articleUrl: _resolveUrl(url, sourceUrl),
            description: description.isNotEmpty ? description : null,
            content: articleContent.isNotEmpty ? articleContent : null,
            imageUrl: imageUrl.isNotEmpty
                ? _resolveUrl(imageUrl, sourceUrl)
                : null,
            publishTime: _parseTimestamp(time),
          ),
        );
      }
      return articles;
    } catch (e) {
      LogHelper.error('[订阅源] AnalyzeRule 规则解析失败', error: e);
      return [];
    }
  }

  static String _extractArticleField(
    AnalyzeRule rule,
    String? ruleStr, {
    bool isUrl = false,
  }) {
    if (ruleStr == null || ruleStr.isEmpty) return '';
    return rule.getString(ruleStr, isUrl: isUrl).trim();
  }

  static String parseArticleContentForTest({
    required String content,
    required String articleUrl,
    required SubscriptionSource source,
  }) {
    final rule = source.articleContentRule?.trim() ?? '';
    if (rule.isEmpty) return content;
    final analyzer = AnalyzeRule(baseUrl: articleUrl)
      ..setContent(content)
      ..setSource(_sourceRuleContext(source));
    return analyzer.getString(rule).trim();
  }

  static Map<String, String> _sourceRuleContext(SubscriptionSource source) => {
    'sourceUrl': source.sourceUrl,
    'sourceName': source.sourceName,
    'sourceGroup': source.sourceGroup ?? '',
    'jsLib': source.jsLib ?? '',
    'concurrentRate': source.concurrentRate ?? '',
    'header': source.header ?? '',
    'variable': source.variable ?? '',
    'articleContentRule': source.articleContentRule ?? '',
  };

  static String? _extractByRule(RegExpMatch match, String? rule) {
    if (rule == null || rule.isEmpty) return null;

    // 如果规则是数字，使用对应的捕获组
    final groupIndex = int.tryParse(rule);
    if (groupIndex != null) {
      return match.group(groupIndex);
    }

    // 否则尝试作为正则匹配
    return match.group(0);
  }

  // ========== 加密页面处理 ==========

  /// 检测是否为加密页面（需要解密才能获取内容）
  static bool _isEncryptedPage(String html) {
    // 只有同时包含加密库和加密参数才认为是加密页面
    final hasCryptoLib = html.contains('CryptoJS') || html.contains('aes.js');
    final hasEncryptedData =
        RegExp(r'c\s*=\s*"[0-9a-fA-F]+"').hasMatch(html) &&
        RegExp(r'iv\s*=\s*"[0-9a-fA-F]+"').hasMatch(html) &&
        RegExp(r'd\s*=\s*"[0-9a-fA-F]+"').hasMatch(html);
    return hasCryptoLib && hasEncryptedData;
  }

  /// 检测是否为 JavaScript 重定向页面（反爬虫机制）
  static bool _isJsRedirectPage(String html) {
    // 检测常见的 JS 重定向模式
    return (html.contains('function toNumbers') &&
            html.contains('document.cookie')) ||
        html.contains('window.location') ||
        html.contains('location.href') ||
        html.contains('location.replace');
  }

  /// 解密页面内容
  static Future<String?> _decryptPage(String html, String sourceUrl) async {
    try {
      // 提取加密参数
      final keyMatch = RegExp(r'c\s*=\s*"([^"]+)"').firstMatch(html);
      final ivMatch = RegExp(r'iv\s*=\s*"([^"]+)"').firstMatch(html);
      final dataMatch = RegExp(r'd\s*=\s*"([^"]+)"').firstMatch(html);

      if (keyMatch == null || ivMatch == null || dataMatch == null) {
        LogHelper.debug('[订阅源] 未找到加密参数');
        return null;
      }

      final keyHex = keyMatch.group(1)!;
      final ivHex = ivMatch.group(1)!;
      final dataHex = dataMatch.group(1)!;

      LogHelper.debug('[订阅源] 加密参数: key=$keyHex, iv=$ivHex');

      // 使用 encrypt 包进行 AES-CBC 解密
      final keyBytes = _hexToBytes(keyHex);
      final ivBytes = _hexToBytes(ivHex);
      final dataBytes = _hexToBytes(dataHex);

      final key = encrypt.Key(keyBytes);
      final iv = encrypt.IV(ivBytes);
      final encrypter = encrypt.Encrypter(
        encrypt.AES(key, mode: encrypt.AESMode.cbc),
      );

      final decrypted = encrypter.decryptBytes(
        encrypt.Encrypted(dataBytes),
        iv: iv,
      );
      return utf8.decode(decrypted, allowMalformed: true);
    } catch (e) {
      LogHelper.error('[订阅源] 解密失败', error: e);
      return null;
    }
  }

  /// 十六进制字符串转字节数组
  static Uint8List _hexToBytes(String hex) {
    final bytes = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < hex.length; i += 2) {
      bytes[i ~/ 2] = int.parse(hex.substring(i, i + 2), radix: 16);
    }
    return bytes;
  }

  /// 解析内容（自动检测格式）
  static List<SubscriptionArticleData> _parseContent(
    String content,
    String sourceUrl, {
    bool hasContentRule = false,
  }) {
    final trimmed = content.trim();

    if (trimmed.startsWith('<')) {
      final feed = RssService.tryParseFeedXml(content, sourceUrl);
      if (feed != null) {
        return feed
            .map(
              (article) => SubscriptionArticleData(
                sourceUrl: sourceUrl,
                title: article.title,
                articleUrl: article.link,
                description: article.description,
                // Feed summaries/content must not short-circuit a configured detail
                // rule through SubscriptionProvider's nonempty-content cache.
                content: hasContentRule ? null : article.content,
                imageUrl: article.image,
                publishTime: article.pubDate,
              ),
            )
            .toList();
      }
    }

    // 1. 优先尝试 JSON 格式（源仓库 JSON 列表）
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      LogHelper.debug('[订阅源] 检测到 JSON 格式');
      final jsonArticles = _tryParseJson(content, sourceUrl);
      if (jsonArticles.isNotEmpty) return jsonArticles;
    }

    // 2. 尝试 HTML 格式（网页链接列表）
    if (trimmed.contains('<html') ||
        trimmed.contains('<body') ||
        trimmed.contains('<a ')) {
      LogHelper.debug('[订阅源] 检测到 HTML 格式');
      final htmlArticles = _tryParseHtml(content, sourceUrl);
      if (htmlArticles.isNotEmpty) return htmlArticles;
    }

    // 3. 尝试纯文本格式（每行一个 URL）
    LogHelper.debug('[订阅源] 尝试纯文本格式解析');
    final textArticles = _tryParsePlainText(content, sourceUrl);
    if (textArticles.isNotEmpty) return textArticles;

    LogHelper.warning('[订阅源] 无法解析内容格式: $sourceUrl');
    LogHelper.debug(
      '[订阅源] 内容前 200 字符: ${trimmed.substring(0, trimmed.length > 200 ? 200 : trimmed.length)}',
    );
    return [];
  }

  /// 尝试 JSON 格式解析
  static List<SubscriptionArticleData> _tryParseJson(
    String content,
    String sourceUrl,
  ) {
    final trimmed = content.trim();
    // 快速检测：不是 JSON 格式直接返回
    if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) {
      return [];
    }

    try {
      final dynamic data = json.decode(trimmed);
      final articles = <SubscriptionArticleData>[];

      if (data is List) {
        // 直接是数组格式
        for (final item in data) {
          if (item is Map<String, dynamic>) {
            final article = _parseJsonItem(item, sourceUrl);
            if (article != null) articles.add(article);
          }
        }
      } else if (data is Map<String, dynamic>) {
        // 对象格式，尝试多种可能的字段名
        final list =
            data['data'] ??
            data['sources'] ??
            data['items'] ??
            data['list'] ??
            data['books'] ??
            data['rssSources'];
        if (list is List) {
          for (final item in list) {
            if (item is Map<String, dynamic>) {
              final article = _parseJsonItem(item, sourceUrl);
              if (article != null) articles.add(article);
            }
          }
        } else {
          // 单个对象，尝试解析为单篇文章
          final article = _parseJsonItem(data, sourceUrl);
          if (article != null) articles.add(article);
        }
      }

      if (articles.isNotEmpty) {
        LogHelper.info('[订阅源] JSON 解析成功: ${articles.length} 篇');
      }
      return articles;
    } catch (e) {
      LogHelper.debug('[订阅源] JSON 解析失败: $e');
      return [];
    }
  }

  /// 解析 JSON 数组中的单个项目
  /// 支持多种格式：书源、订阅源、RSS源等
  static SubscriptionArticleData? _parseJsonItem(
    Map<String, dynamic> item,
    String sourceUrl,
  ) {
    // 尝试多种字段名获取标题
    final title =
        item['name']?.toString() ??
        item['title']?.toString() ??
        item['bookSourceName']?.toString() ??
        item['sourceName']?.toString() ??
        item['rssSourceName']?.toString();

    // 尝试多种字段名获取 URL
    final url =
        item['url']?.toString() ??
        item['link']?.toString() ??
        item['bookSourceUrl']?.toString() ??
        item['sourceUrl']?.toString() ??
        item['rssSourceUrl']?.toString();

    if (title == null || title.isEmpty) return null;
    if (url == null || url.isEmpty) return null;

    return SubscriptionArticleData(
      sourceUrl: sourceUrl,
      title: title,
      articleUrl: url,
      description:
          item['description']?.toString() ??
          item['summary']?.toString() ??
          item['sourceComment']?.toString(),
      content: json.encode(item), // 保存原始 JSON 作为内容
      imageUrl:
          item['image']?.toString() ??
          item['icon']?.toString() ??
          item['sourceIcon']?.toString(),
      publishTime: _parseTimestamp(
        item['time'] ?? item['updateTime'] ?? item['lastUpdateTime'],
      ),
    );
  }

  /// 尝试 HTML 格式解析
  static List<SubscriptionArticleData> _tryParseHtml(
    String content,
    String sourceUrl,
  ) {
    final articles = <SubscriptionArticleData>[];

    try {
      final document = html_parser.parse(content);

      // 1. 尝试查找资源卡片（适配特定网站结构）
      final resourceItems = document.querySelectorAll(
        '.resource-item, .resource-card-wrapper, [class*="item"], [class*="card"]',
      );
      if (resourceItems.isNotEmpty) {
        LogHelper.debug('[订阅源] 找到 ${resourceItems.length} 个资源项');
        for (final item in resourceItems) {
          final linkEl = item.querySelector('a[href]');
          if (linkEl == null) continue;

          final href = linkEl.attributes['href'];
          if (href == null ||
              href.isEmpty ||
              href.startsWith('javascript:') ||
              href.startsWith('#')) {
            continue;
          }

          // 提取标题
          final titleEl = item.querySelector(
            'h5 span:last-child, h4 span:last-child, h3 span:last-child, .title, h5, h4, h3',
          );
          final title = titleEl?.text.trim();
          if (title == null || title.isEmpty) continue;

          // 提取描述
          final descEl = item.querySelector(
            '.resource-description, .description, .summary, p',
          );
          final description = descEl?.text.trim();

          final fullUrl = _resolveUrl(href, sourceUrl);
          articles.add(
            SubscriptionArticleData(
              sourceUrl: sourceUrl,
              title: title,
              articleUrl: fullUrl,
              description: description,
            ),
          );
        }

        if (articles.isNotEmpty) {
          LogHelper.info('[订阅源] HTML 解析成功（资源卡片）: ${articles.length} 篇');
          return articles;
        }
      }

      // 2. 通用 HTML 解析：查找所有带 href 的 <a> 标签
      final links = document.querySelectorAll('a[href]');
      LogHelper.debug('[订阅源] 找到 ${links.length} 个链接');
      for (final link in links) {
        final href = link.attributes['href'];
        if (href == null ||
            href.isEmpty ||
            href.startsWith('javascript:') ||
            href.startsWith('#')) {
          continue;
        }

        // 提取标题（优先使用链接文本，其次使用 title 属性）
        var title = link.text.trim();
        if (title.isEmpty) {
          title = link.attributes['title']?.trim() ?? '';
        }
        if (title.isEmpty) continue;

        // 过滤掉太短的标题（可能是导航链接）
        if (title.length < 2) continue;

        final fullUrl = _resolveUrl(href, sourceUrl);
        articles.add(
          SubscriptionArticleData(
            sourceUrl: sourceUrl,
            title: title,
            articleUrl: fullUrl,
          ),
        );
      }

      if (articles.isNotEmpty) {
        LogHelper.info('[订阅源] HTML 解析成功（通用）: ${articles.length} 篇');
      }
      return articles;
    } catch (e) {
      LogHelper.error('[订阅源] HTML 解析失败', error: e);
      return [];
    }
  }

  /// 尝试纯文本格式解析（每行一个 URL）
  static List<SubscriptionArticleData> _tryParsePlainText(
    String content,
    String sourceUrl,
  ) {
    final articles = <SubscriptionArticleData>[];
    final lines = content.split('\n');

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;

      // 检查是否是 URL
      if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
        articles.add(
          SubscriptionArticleData(
            sourceUrl: sourceUrl,
            title: _extractTitleFromUrl(trimmed),
            articleUrl: trimmed,
          ),
        );
      }
    }

    return articles;
  }

  /// 从 URL 提取标题
  static String _extractTitleFromUrl(String url) {
    try {
      final uri = Uri.parse(url);
      final path = uri.path;
      if (path.isNotEmpty && path != '/') {
        final segments = path.split('/').where((s) => s.isNotEmpty).toList();
        if (segments.isNotEmpty) {
          return segments.last.replaceAll(RegExp(r'\.(json|txt|xml)$'), '');
        }
      }
      return uri.host;
    } catch (e) {
      return url;
    }
  }

  /// 清理 URL：移除末尾的 JSON 参数
  static String _cleanUrl(String url) {
    final result = parseUrlWithConfig(url);
    return result.url;
  }

  /// 解析 URL 中的配置参数
  /// 格式: http://example.com/?i=1,{"webView": true}
  static UrlParseResult parseUrlWithConfig(String rawUrl) {
    final parts = LegadoUrlParser.splitOptions(rawUrl);
    return UrlParseResult(url: parts.url, config: parts.options);
  }

  /// Prepares the single browser navigation for a category without silently
  /// dropping URL method/body/header options.
  static SubscriptionWebViewRequest prepareWebViewRequest({
    required SourceEntry entry,
    required String sourceUrl,
    String? sourceHeader,
    Map<String, dynamic> sourceInfo = const {},
    bool enabledCookieJar = false,
  }) {
    final request = LegadoUrlParser.parse(
      entry.requestUrl,
      baseUrl: sourceUrl,
      variables: {
        'page': 1,
        'source': sourceInfo.isEmpty ? {'sourceUrl': sourceUrl} : sourceInfo,
      },
    );
    final uri = Uri.tryParse(request.url);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      throw const FormatException('WebView 分类地址必须为 HTTP 或 HTTPS');
    }
    if (request.method != 'GET' && request.method != 'POST') {
      throw UnsupportedError(
        'WebView 分类不支持 ${request.method} 请求，仅支持 GET 或 POST',
      );
    }
    if (request.proxy != null && request.proxy!.trim().isNotEmpty) {
      throw UnsupportedError('WebView 分类暂不支持 URL 级代理');
    }
    if ((request.bodyJs?.trim().isNotEmpty ?? false) || request.type != null) {
      throw UnsupportedError('WebView 页面不支持 bodyJs 或 type 响应转换选项');
    }
    if (request.retry > 0) {
      throw UnsupportedError('WebView 分类暂不支持 retry 请求选项');
    }
    if (request.body != null && request.method != 'POST') {
      throw UnsupportedError('WebView 分类仅支持 POST 请求正文');
    }

    final config = requestConfigFor(
      sourceUrl: request.url,
      header: sourceHeader,
      sourceInfo: sourceInfo.isEmpty ? {'sourceUrl': sourceUrl} : sourceInfo,
      urlHeaders: request.headers ?? const {},
      enabledCookieJar: enabledCookieJar,
    );
    if (config.proxy != null) {
      throw UnsupportedError('WebView 分类暂不支持源请求头中的代理设置');
    }

    final effectiveHeaders = LinkedHashMap<String, dynamic>(
      equals: (a, b) => a.toLowerCase() == b.toLowerCase(),
      hashCode: (key) => key.toLowerCase().hashCode,
    )..addAll(config.headers);
    String? cookie = _headerValue(effectiveHeaders, 'cookie');
    final userAgent =
        _headerValue(effectiveHeaders, 'user-agent') ??
        SourceRequestHeaders.defaultUserAgent;

    final requestHeaders = LinkedHashMap<String, String>(
      equals: (a, b) => a.toLowerCase() == b.toLowerCase(),
      hashCode: (key) => key.toLowerCase().hashCode,
    );
    requestHeaders.addAll(config.scriptHeaders);
    for (final loginHeader in SourceLoginHeaderStore.headersForUrl(
      request.url,
    ).entries) {
      if (!enabledCookieJar && loginHeader.key.toLowerCase() == 'cookie') {
        continue;
      }
      requestHeaders.putIfAbsent(loginHeader.key, () => loginHeader.value);
    }

    Uint8List? body;
    if (request.method == 'POST' && request.body != null) {
      final prepared = LegadoUrlParser.preparePostBody(
        request.body!,
        effectiveHeaders,
        charset: request.charset,
      );
      body = Uint8List.fromList(utf8.encode(prepared.body));
      final contentType = _headerValue(effectiveHeaders, 'content-type');
      if (contentType != null) requestHeaders['Content-Type'] = contentType;
    }

    final filteredHeaders = <String, String>{};
    var hasCustomUserAgent = false;
    for (final entry in requestHeaders.entries) {
      final name = entry.key.trim();
      final lowerName = name.toLowerCase();
      final value = entry.value.trim();
      if (lowerName == 'cookie') {
        cookie ??= value;
        continue;
      }
      if (lowerName == 'user-agent') {
        hasCustomUserAgent = true;
        continue;
      }
      if (_webViewManagedHeaders.contains(lowerName) ||
          lowerName.startsWith('sec-')) {
        throw UnsupportedError('WebView 浏览器管理请求头，无法覆盖：$name');
      }
      if (!_isValidWebViewHeaderName(name) ||
          value.contains('\r') ||
          value.contains('\n')) {
        throw FormatException('WebView 请求头格式无效：$name');
      }
      filteredHeaders[name] = value;
    }

    return SubscriptionWebViewRequest(
      url: request.url,
      method: request.method,
      headers: Map.unmodifiable(filteredHeaders),
      userAgent: userAgent,
      hasCustomUserAgent: hasCustomUserAgent,
      cookie: cookie?.trim().isEmpty == true ? null : cookie?.trim(),
      body: body,
      webJs: request.webJs,
      webViewDelayTime: request.webViewDelayTime,
    );
  }

  static const Set<String> _webViewManagedHeaders = {
    'accept-encoding',
    'connection',
    'content-length',
    'host',
    'keep-alive',
    'proxy-authorization',
    'proxy-connection',
    'te',
    'trailer',
    'transfer-encoding',
    'upgrade',
  };

  static bool _isValidWebViewHeaderName(String name) =>
      RegExp(r"^[!#$%&'*+.^_`|~0-9A-Za-z-]+$").hasMatch(name);

  static String? _headerValue(Map<String, dynamic> headers, String name) {
    final lowerName = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == lowerName) {
        return entry.value?.toString();
      }
    }
    return null;
  }

  /// Resolves categories at an asynchronous source boundary, never in build.
  /// Keep the result page-local: edits and login changes are visible on reopen.
  static Future<List<SourceEntry>> resolveSortUrl(SubscriptionSource source) {
    final baseUrl = _sourceKey(source.sourceUrl, source);
    return SourceJsLibrary.run(
      sourceKey: baseUrl,
      // Static menus must not download a library just to display their tabs.
      jsLib: UrlUtils.isDynamicScriptRule(source.sortUrl) ? source.jsLib : null,
      action: () async {
        var text = source.sortUrl?.trim() ?? '';
        final lower = text.toLowerCase();
        String? script;
        if (lower.startsWith('@js:')) {
          script = text.substring(4);
        } else if (lower.startsWith('<js>')) {
          if (!lower.endsWith('</js>')) {
            throw const FormatException('订阅分类脚本标签未闭合');
          }
          script = text.substring(4, text.length - 5);
        }
        if (script != null) {
          var hadHttpError = false;
          // Resolve explicit headers once per actual HTTP dependency. Cookie
          // and login state are read by AnalyzeUrl at send time.
          final result = await JsHttpScript.run(
            script: script,
            globals: {'baseUrl': baseUrl, 'source': source.toJson()},
            resultEncoder: '''function(value) {
              if (value == null) return '';
              if (typeof value !== 'string') throw new Error('Expected category text');
              return value;
            }''',
            fetch: (http) async {
              final config = requestConfigFor(
                sourceUrl: baseUrl,
                header: source.header,
                sourceInfo: source.toJson(),
                enabledCookieJar: source.enabledCookieJar == true,
              );
              final request = AnalyzeUrl.fromJsRequest(
                http,
                baseUrl: baseUrl,
                headerMap: config.scriptHeaders,
                sourceInfo: _sourceRuleContext(source),
                sourceKey: baseUrl,
                concurrentRate: source.concurrentRate,
                enabledCookieJar: source.enabledCookieJar == true,
              );
              request.proxy ??= config.proxy;
              final response = await request.requestJsResponse(http);
              if (response == null ||
                  response.statusCode < 200 ||
                  response.statusCode >= 300) {
                hadHttpError = true;
              }
              return response;
            },
          );
          if (result == null || (result.trim().isEmpty && hadHttpError)) {
            throw StateError('订阅分类脚本执行失败，请重试');
          }
          text = result.trim();
        }
        final entries = parseSortUrl(text);
        if (script != null && text.isNotEmpty && entries.isEmpty) {
          throw const FormatException('订阅分类结果应为“名称::地址”列表');
        }
        return entries
            .map(
              (entry) => SourceEntry(
                name: entry.name,
                url: UrlUtils.absolute(entry.url, baseUrl),
                config: entry.config,
              ),
            )
            .toList();
      },
    );
  }

  /// 解析 sortUrl 中的多源地址
  /// 支持格式：
  /// - 名称::地址,{"webView": true}
  /// - 名称1::地址1 && 名称2::地址2
  /// - 换行分隔
  static List<SourceEntry> parseSortUrl(String? sortUrl) {
    if (sortUrl == null || sortUrl.isEmpty) return [];

    try {
      final entries = <SourceEntry>[];

      final lines = _splitSortEntries(sortUrl);

      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;

        // 按 :: 分隔名称和地址
        final parts = trimmed.split('::');
        if (parts.length < 2) continue;

        final name = parts[0].trim();
        final fullUrl = parts
            .sublist(1)
            .join('::')
            .trim(); // 处理 URL 中可能包含 :: 的情况

        final result = parseUrlWithConfig(fullUrl);
        if (result.url.isEmpty) continue;
        entries.add(
          SourceEntry(name: name, url: result.url, config: result.config),
        );
      }

      if (entries.isEmpty) {
        LogHelper.warning('[订阅源] sortUrl 解析结果为空');
      }

      return entries;
    } catch (e) {
      LogHelper.error('[订阅源] sortUrl 解析异常', error: e);
      return [];
    }
  }

  // Split only category boundaries, preserving quoted/nested URL options and
  // templates. A new category has its own name:: prefix; && inside a URL stays.
  static Iterable<String> _splitSortEntries(String text) sync* {
    var start = 0;
    var depth = 0;
    String? quote;
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (quote != null) {
        if (c == r'\') {
          i++;
          continue;
        }
        if (c == quote) quote = null;
        continue;
      }
      if (depth > 0 && (c == '"' || c == "'")) {
        quote = c;
        continue;
      }
      if (c == '{' || c == '[' || c == '(') depth++;
      if ((c == '}' || c == ']' || c == ')') && depth > 0) depth--;
      if (depth != 0) continue;
      final separator = c == '\n'
          ? 1
          : text.startsWith('&&', i)
          ? 2
          : 0;
      if (separator == 0) continue;
      if (separator == 2 &&
          !RegExp(r'^\s*[^\r\n&{}]*?::').hasMatch(text.substring(i + 2))) {
        continue;
      }
      yield text.substring(start, i);
      i += separator - 1;
      start = i + 1;
    }
    yield text.substring(start);
  }

  /// 解析模板语法 {{@.选择器@属性}}
  static String parseTemplate(String template, dynamic document) {
    if (template.isEmpty || !template.contains('{{@.')) return template;

    final pattern = RegExp(r'\{\{@\.([^@]+)@(text|href|src|html)\}\}');
    return template.replaceAllMapped(pattern, (match) {
      final selector = match.group(1)!;
      final attr = match.group(2)!;

      try {
        final element = document.querySelector(selector);
        if (element == null) return '';

        switch (attr) {
          case 'text':
            return element.text?.trim() ?? '';
          case 'href':
            return element.attributes['href'] ?? '';
          case 'src':
            return element.attributes['src'] ?? '';
          case 'html':
            return element.innerHtml ?? '';
          default:
            return '';
        }
      } catch (e) {
        return '';
      }
    });
  }

  /// 规范化规则选择器
  /// 支持 - 前缀表示反转顺序
  /// 支持 class.xxx → .xxx 转换
  static String? normalizeRule(String? rule) {
    if (rule == null || rule.isEmpty) return null;

    String selector = rule;

    // 移除 - 前缀（反转标记）
    if (selector.startsWith('-')) {
      selector = selector.substring(1);
    }

    // 转换 class.xxx → .xxx
    selector = selector.replaceAll('class.', '.');

    // 移除多余空格
    selector = selector.trim();

    return selector.isEmpty ? null : selector;
  }

  /// 检查规则是否需要反转
  static bool shouldReverseRule(String? rule) {
    return rule != null && rule.startsWith('-');
  }

  /// 解析相对 URL
  static String _resolveUrl(String url, String baseUrl) {
    return UrlUtils.absolute(url, baseUrl);
  }

  /// 将书源 URL 中的分页模板替换为实际请求地址。
  static String resolveRequestUrl(String sourceUrl, {int page = 1}) {
    // Also used by pagination look-ahead. Keep all options in the identity
    // (POST pages can share a URL) and never run JS just to inspect hasMore.
    final parts = parseUrlWithConfig(sourceUrl);
    final url = parts.url
        .replaceAll('<page>', '$page')
        .replaceAll('<page-1>', '${page - 1}')
        .replaceAll('<page+1>', '${page + 1}');
    final rule = parts.config.isEmpty
        ? url
        : '$url,${jsonEncode(parts.config)}';
    return rule
        .replaceAll('{{page}}', '$page')
        .replaceAll('{{page-1}}', '${page - 1}')
        .replaceAll('{{page+1}}', '${page + 1}');
  }

  /// 解析时间戳
  static int _parseTimestamp(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) {
      return int.tryParse(value) ?? 0;
    }
    return 0;
  }

  static SubscriptionRequestConfig requestConfigFor({
    required String sourceUrl,
    String? header,
    bool enabledCookieJar = false,
    Map<String, dynamic> sourceInfo = const {},
    Map<String, dynamic> urlHeaders = const {},
  }) {
    final headers =
        LinkedHashMap<String, dynamic>(
          equals: (a, b) => a.toLowerCase() == b.toLowerCase(),
          hashCode: (key) => key.toLowerCase().hashCode,
        )..addAll(
          SourceHeaderResolver.parse(
            header,
            baseUrl: sourceUrl,
            variables: {'source': sourceInfo},
          ),
        );
    headers.addAll(urlHeaders);
    final scriptHeaders = SourceRequestHeaders.withoutMetadata(
      headers,
    ).map((key, value) => MapEntry(key, '$value'));
    // Explicit source headers win, including an explicitly supplied Cookie.
    // Keep other login headers when disabling automatic cookies.
    for (final entry in SourceLoginHeaderStore.headersForUrl(
      sourceUrl,
    ).entries) {
      if (!enabledCookieJar && entry.key.toLowerCase() == 'cookie') continue;
      headers.putIfAbsent(entry.key, () => entry.value);
    }
    if (enabledCookieJar && !headers.containsKey('Cookie')) {
      final cookie = SourceCookieStore.cookieForUrl(sourceUrl);
      if (cookie != null && cookie.isNotEmpty) headers['Cookie'] = cookie;
    }
    SourceRequestHeaders.applyDefaults(headers);
    final proxy = SourceRequestHeaders.proxyFromMetadata(headers);
    return SubscriptionRequestConfig(
      headers: SourceRequestHeaders.withoutMetadata(headers),
      scriptHeaders: scriptHeaders,
      proxy: proxy,
    );
  }
}

/// 订阅源配置（用于 JSON 导入）
class SubscriptionSourceConfig {
  final String sourceUrl;
  final String sourceName;
  final String? sourceIcon;
  final String? sourceGroup;
  final String? sourceComment;
  final bool enabled;
  final int customOrder;
  final bool singleUrl;
  final bool enableJs;
  final bool enabledCookieJar;
  final bool loadWithBaseUrl;
  final bool cacheFirst;
  final bool preload;
  final bool showWebLog;
  final int lastUpdateTime;
  final int articleStyle;
  final String? header;
  final String? variable;
  final String? variableComment;
  final String? sortUrl;
  final String? jsLib;
  final String? concurrentRate;
  final String? loginUrl;
  final String? loginUi;
  final String? loginCheckJs;
  final String? injectJs;
  final String? jsUrlInterceptor;
  final String? style;
  // 解析规则
  final String? articleListRule;
  final String? articleTitleRule;
  final String? articleDescriptionRule;
  final String? articleContentRule;
  final String? articleUrlRule;
  final String? articleImageRule;
  final String? articleTimeRule;
  final String? articleNextPageRule;
  // 内容处理
  final String? coverDecodeJs;
  final String? contentWhitelist;
  final String? contentBlacklist;

  const SubscriptionSourceConfig({
    required this.sourceUrl,
    required this.sourceName,
    this.sourceIcon,
    this.sourceGroup,
    this.sourceComment,
    this.enabled = true,
    this.customOrder = 0,
    this.singleUrl = false,
    this.enableJs = false,
    this.enabledCookieJar = false,
    this.loadWithBaseUrl = false,
    this.cacheFirst = false,
    this.preload = false,
    this.showWebLog = false,
    this.lastUpdateTime = 0,
    this.articleStyle = 0,
    this.header,
    this.variable,
    this.variableComment,
    this.sortUrl,
    this.jsLib,
    this.concurrentRate,
    this.loginUrl,
    this.loginUi,
    this.loginCheckJs,
    this.injectJs,
    this.jsUrlInterceptor,
    this.style,
    this.articleListRule,
    this.articleTitleRule,
    this.articleDescriptionRule,
    this.articleContentRule,
    this.articleUrlRule,
    this.articleImageRule,
    this.articleTimeRule,
    this.articleNextPageRule,
    this.coverDecodeJs,
    this.contentWhitelist,
    this.contentBlacklist,
  });
}

/// 订阅文章数据（用于解析结果传递）
class SubscriptionArticleData {
  final String sourceUrl;
  final String title;
  final String articleUrl;
  final String? description;
  final String? content;
  final String? imageUrl;
  final int publishTime;

  const SubscriptionArticleData({
    required this.sourceUrl,
    required this.title,
    required this.articleUrl,
    this.description,
    this.content,
    this.imageUrl,
    this.publishTime = 0,
  });

  SubscriptionArticleData withSourceUrl(String sourceUrl) =>
      SubscriptionArticleData(
        sourceUrl: sourceUrl,
        title: title,
        articleUrl: articleUrl,
        description: description,
        content: content,
        imageUrl: imageUrl,
        publishTime: publishTime,
      );
}

/// 一页订阅文章及其分页状态。
class SubscriptionArticlePageResult {
  final List<SubscriptionArticleData> articles;
  final String? nextPageUrl;
  final String requestUrl;
  final Set<String> requestKeys;

  const SubscriptionArticlePageResult({
    required this.articles,
    required this.requestUrl,
    this.nextPageUrl,
    this.requestKeys = const {},
  });

  factory SubscriptionArticlePageResult.empty({required String requestUrl}) =>
      SubscriptionArticlePageResult(articles: const [], requestUrl: requestUrl);
}

class _RepeatedSubscriptionPage implements Exception {
  const _RepeatedSubscriptionPage();
}

/// URL 解析结果
class UrlParseResult {
  final String url;
  final Map<String, dynamic> config;

  const UrlParseResult({required this.url, this.config = const {}});

  /// 是否使用 WebView 模式
  bool get useWebView => config['webView'] == true;
}

/// 多源地址条目
class SourceEntry {
  final String name;
  final String url;
  final Map<String, dynamic> config;

  const SourceEntry({
    required this.name,
    required this.url,
    this.config = const {},
  });

  /// 是否使用 WebView 模式
  bool get useWebView => config['webView'] == true;

  /// Browser navigation uses [url]; HTTP parsing must keep the URL options.
  String get requestUrl => config.isEmpty ? url : '$url,${jsonEncode(config)}';
}
