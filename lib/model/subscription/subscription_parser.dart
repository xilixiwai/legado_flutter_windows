import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import '../../data/database/app_database.dart';
import '../../utils/logger.dart';
import '../dio_helper.dart';

/// 订阅源解析服务
/// 支持从源仓库网站抓取并解析书源列表
class SubscriptionParser {
  static final Dio _dio = DioHelper.create(receiveTimeout: const Duration(seconds: 30));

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
  static SubscriptionSourceConfig? _parseSourceConfig(Map<String, dynamic> json) {
    final sourceUrl = json['sourceUrl']?.toString();
    if (sourceUrl == null || sourceUrl.isEmpty) return null;

    return SubscriptionSourceConfig(
      sourceUrl: sourceUrl,
      sourceName: json['sourceName']?.toString() ?? '未命名',
      sourceIcon: json['sourceIcon']?.toString(),
      sourceGroup: json['sourceGroup']?.toString(),
      enabled: json['enabled'] as bool? ?? true,
      customOrder: json['customOrder'] as int? ?? 0,
      singleUrl: json['singleUrl'] as bool? ?? false,
      enableJs: json['enableJs'] as bool? ?? false,
      enabledCookieJar: json['enabledCookieJar'] as bool? ?? false,
      loadWithBaseUrl: json['loadWithBaseUrl'] as bool? ?? false,
      lastUpdateTime: json['lastUpdateTime'] as int? ?? 0,
      header: json['header']?.toString(),
      // 解析规则
      articleListRule: json['articleListRule']?.toString(),
      articleTitleRule: json['articleTitleRule']?.toString(),
      articleContentRule: json['articleContentRule']?.toString(),
      articleUrlRule: json['articleUrlRule']?.toString(),
      articleTimeRule: json['articleTimeRule']?.toString(),
    );
  }

  /// 将订阅源配置转换为数据库 Companion
  static SubscriptionSourcesCompanion configToCompanion(SubscriptionSourceConfig config) {
    return SubscriptionSourcesCompanion.insert(
      sourceUrl: config.sourceUrl,
      sourceName: Value(config.sourceName),
      sourceIcon: Value(config.sourceIcon),
      sourceGroup: Value(config.sourceGroup),
      enabled: Value(config.enabled),
      customOrder: Value(config.customOrder),
      singleUrl: Value(config.singleUrl),
      enableJs: Value(config.enableJs),
      enabledCookieJar: Value(config.enabledCookieJar),
      loadWithBaseUrl: Value(config.loadWithBaseUrl),
      lastUpdateTime: Value(config.lastUpdateTime),
      header: Value(config.header),
      articleListRule: Value(config.articleListRule),
      articleTitleRule: Value(config.articleTitleRule),
      articleContentRule: Value(config.articleContentRule),
      articleUrlRule: Value(config.articleUrlRule),
      articleTimeRule: Value(config.articleTimeRule),
    );
  }

  // ========== 文章抓取与解析 ==========

  /// 抓取订阅源内容，返回解析出的文章列表
  static Future<List<SubscriptionArticleData>> fetchArticles({
    required String sourceUrl,
    String? header,
    SubscriptionSource? sourceRule,
  }) async {
    LogHelper.info('[订阅源] 抓取内容: $sourceUrl');

    try {
      final headers = _parseHeaders(header);
      final response = await _dio.get(
        sourceUrl,
        options: Options(
          headers: headers,
          receiveTimeout: const Duration(seconds: 30),
          responseType: ResponseType.plain,
        ),
      );

      final content = response.data?.toString();
      if (content == null || content.isEmpty) {
        LogHelper.warning('[订阅源] 内容为空: $sourceUrl');
        return [];
      }

      // 如果有规则，使用规则解析
      if (sourceRule != null && sourceRule.articleListRule != null && sourceRule.articleListRule!.isNotEmpty) {
        return _parseWithRules(content, sourceUrl, sourceRule);
      }

      // 否则自动检测格式
      return _parseContent(content, sourceUrl);
    } catch (e, stackTrace) {
      LogHelper.error('[订阅源] 抓取失败: $sourceUrl', error: e, stackTrace: stackTrace);
      rethrow;
    }
  }

  /// 使用规则解析文章列表
  static List<SubscriptionArticleData> _parseWithRules(String content, String sourceUrl, SubscriptionSource rule) {
    final articles = <SubscriptionArticleData>[];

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
          articles.add(SubscriptionArticleData(
            sourceUrl: sourceUrl,
            title: title,
            articleUrl: _resolveUrl(url, sourceUrl),
            publishTime: _parseTimestamp(time),
          ));
        }
      }
    } catch (e) {
      LogHelper.error('[订阅源] 规则解析失败', error: e);
    }

    return articles;
  }

  /// 从匹配结果中提取内容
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

  /// 解析内容（自动检测格式）
  static List<SubscriptionArticleData> _parseContent(String content, String sourceUrl) {
    // 1. 尝试 JSON 格式（源仓库 JSON 列表）
    final jsonArticles = _tryParseJson(content, sourceUrl);
    if (jsonArticles.isNotEmpty) return jsonArticles;

    // 2. 尝试 HTML 格式（网页链接列表）
    final htmlArticles = _tryParseHtml(content, sourceUrl);
    if (htmlArticles.isNotEmpty) return htmlArticles;

    // 3. 尝试纯文本格式（每行一个 URL）
    final textArticles = _tryParsePlainText(content, sourceUrl);
    if (textArticles.isNotEmpty) return textArticles;

    LogHelper.warning('[订阅源] 无法解析内容格式: $sourceUrl');
    return [];
  }

  /// 尝试 JSON 格式解析
  static List<SubscriptionArticleData> _tryParseJson(String content, String sourceUrl) {
    try {
      final dynamic data = json.decode(content);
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
        // 对象格式，可能有 data/sources/items 字段
        final list = data['data'] ?? data['sources'] ?? data['items'] ?? data['list'];
        if (list is List) {
          for (final item in list) {
            if (item is Map<String, dynamic>) {
              final article = _parseJsonItem(item, sourceUrl);
              if (article != null) articles.add(article);
            }
          }
        }
      }

      return articles;
    } catch (e) {
      return [];
    }
  }

  /// 解析 JSON 数组中的单个项目
  static SubscriptionArticleData? _parseJsonItem(Map<String, dynamic> item, String sourceUrl) {
    final title = item['name']?.toString() ?? item['title']?.toString() ?? item['bookSourceName']?.toString();
    final url = item['url']?.toString() ?? item['link']?.toString() ?? item['bookSourceUrl']?.toString();
    if (title == null || url == null) return null;

    return SubscriptionArticleData(
      sourceUrl: sourceUrl,
      title: title,
      articleUrl: url,
      description: item['description']?.toString() ?? item['summary']?.toString(),
      content: json.encode(item), // 保存原始 JSON 作为内容
      imageUrl: item['image']?.toString() ?? item['icon']?.toString(),
      publishTime: _parseTimestamp(item['time'] ?? item['updateTime']),
    );
  }

  /// 尝试 HTML 格式解析
  static List<SubscriptionArticleData> _tryParseHtml(String content, String sourceUrl) {
    final articles = <SubscriptionArticleData>[];

    // 匹配 <a href="...">title</a> 模式
    final linkRegex = RegExp('<a[^>]+href=["\']([^"\']+)["\'][^>]*>([^<]+)</a>', caseSensitive: false);
    for (final match in linkRegex.allMatches(content)) {
      final url = match.group(1);
      final title = match.group(2)?.trim();
      if (url == null || title == null || title.isEmpty) continue;
      if (url.startsWith('javascript:') || url.startsWith('#')) continue;

      // 构建完整 URL
      final fullUrl = _resolveUrl(url, sourceUrl);
      articles.add(SubscriptionArticleData(
        sourceUrl: sourceUrl,
        title: title,
        articleUrl: fullUrl,
      ));
    }

    return articles;
  }

  /// 尝试纯文本格式解析（每行一个 URL）
  static List<SubscriptionArticleData> _tryParsePlainText(String content, String sourceUrl) {
    final articles = <SubscriptionArticleData>[];
    final lines = content.split('\n');

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;

      // 检查是否是 URL
      if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
        articles.add(SubscriptionArticleData(
          sourceUrl: sourceUrl,
          title: _extractTitleFromUrl(trimmed),
          articleUrl: trimmed,
        ));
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

  /// 解析相对 URL
  static String _resolveUrl(String url, String baseUrl) {
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    try {
      final base = Uri.parse(baseUrl);
      return base.resolve(url).toString();
    } catch (e) {
      return url;
    }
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

  /// 解析自定义请求头
  static Map<String, String>? _parseHeaders(String? header) {
    if (header == null || header.isEmpty) return null;
    final headers = <String, String>{};
    for (final line in header.split('\n')) {
      final parts = line.split(':');
      if (parts.length >= 2) {
        headers[parts[0].trim()] = parts.sublist(1).join(':').trim();
      }
    }
    return headers.isEmpty ? null : headers;
  }
}

/// 订阅源配置（用于 JSON 导入）
class SubscriptionSourceConfig {
  final String sourceUrl;
  final String sourceName;
  final String? sourceIcon;
  final String? sourceGroup;
  final bool enabled;
  final int customOrder;
  final bool singleUrl;
  final bool enableJs;
  final bool enabledCookieJar;
  final bool loadWithBaseUrl;
  final int lastUpdateTime;
  final String? header;
  final String? articleListRule;
  final String? articleTitleRule;
  final String? articleContentRule;
  final String? articleUrlRule;
  final String? articleTimeRule;

  const SubscriptionSourceConfig({
    required this.sourceUrl,
    required this.sourceName,
    this.sourceIcon,
    this.sourceGroup,
    this.enabled = true,
    this.customOrder = 0,
    this.singleUrl = false,
    this.enableJs = false,
    this.enabledCookieJar = false,
    this.loadWithBaseUrl = false,
    this.lastUpdateTime = 0,
    this.header,
    this.articleListRule,
    this.articleTitleRule,
    this.articleContentRule,
    this.articleUrlRule,
    this.articleTimeRule,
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
}
