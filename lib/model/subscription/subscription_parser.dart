import 'dart:convert';
import 'package:dio/dio.dart';
import '../../utils/logger.dart';
import '../dio_helper.dart';

/// 订阅源解析服务
/// 支持从源仓库网站抓取并解析书源列表
class SubscriptionParser {
  static final Dio _dio = DioHelper.create(receiveTimeout: const Duration(seconds: 30));

  /// 抓取订阅源内容，返回解析出的文章列表
  static Future<List<SubscriptionArticleData>> fetchArticles({
    required String sourceUrl,
    String? header,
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

      // 尝试不同格式解析
      return _parseContent(content, sourceUrl);
    } catch (e, stackTrace) {
      LogHelper.error('[订阅源] 抓取失败: $sourceUrl', error: e, stackTrace: stackTrace);
      rethrow;
    }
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
