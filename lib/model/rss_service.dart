import 'package:dio/dio.dart';
import 'package:xml/xml.dart';
import '../data/entities/rss_article.dart';
import '../utils/logger.dart';
import 'dio_helper.dart';

/// RSS/Atom Feed 解析服务
class RssService {
  static final Dio _dio = DioHelper.create(receiveTimeout: const Duration(seconds: 15));

  /// 抓取并解析 RSS Feed
  static Future<List<RssArticle>> fetchFeed(String feedUrl, {String? header}) async {
    LogHelper.info('[RSS] 抓取 Feed: $feedUrl');

    try {
      final headers = _parseHeaders(header);
      final response = await _dio.get(
        feedUrl,
        options: Options(
          headers: headers,
          receiveTimeout: const Duration(seconds: 15),
          responseType: ResponseType.plain,
        ),
      );

      final xmlStr = response.data?.toString();
      if (xmlStr == null || xmlStr.isEmpty) {
        LogHelper.warning('[RSS] Feed 内容为空');
        return [];
      }

      return _parseFeedXml(xmlStr, feedUrl);
    } catch (e, stackTrace) {
      LogHelper.error('[RSS] 抓取 Feed 失败: $feedUrl', error: e, stackTrace: stackTrace);
      rethrow;
    }
  }

  /// 解析 RSS/Atom XML 字符串，供测试和已获取内容的调用方复用。
  static List<RssArticle> parseFeedXml(String xmlStr, String feedUrl) {
    return _parseFeedXml(xmlStr, feedUrl);
  }

  /// 解析 RSS/Atom XML
  static List<RssArticle> _parseFeedXml(String xmlStr, String feedUrl) {
    try {
      final doc = XmlDocument.parse(xmlStr);
      final root = doc.rootElement;
      final rootTag = root.name.local.toLowerCase();

      if (rootTag == 'rss' || rootTag == 'rdf') {
        return _parseRss(root, feedUrl);
      } else if (rootTag == 'feed') {
        return _parseAtom(root, feedUrl);
      }

      LogHelper.warning('[RSS] 未知 Feed 格式: $rootTag');
      return [];
    } catch (e, stackTrace) {
      LogHelper.error('[RSS] XML 解析失败', error: e, stackTrace: stackTrace);
      return [];
    }
  }

  /// 解析 RSS 2.0 格式
  static List<RssArticle> _parseRss(XmlElement root, String feedUrl) {
    final articles = <RssArticle>[];
    final channel = root.findElements('channel').firstOrNull;
    if (channel == null) return [];

    for (final item in channel.findElements('item')) {
      final title = _getText(item, 'title');
      final link = _getText(item, 'link');
      if (title.isEmpty || link.isEmpty) continue;

      articles.add(RssArticle(
        origin: feedUrl,
        title: title,
        link: link,
        description: _getText(item, 'description'),
        image: _getImage(item),
        content: _firstNonEmpty([
          _getText(item, 'content:encoded'),
          _getText(item, 'description'),
        ]),
        pubDate: _parseDate(_getText(item, 'pubDate')),
      ));
    }

    LogHelper.info('[RSS] 解析 RSS 完成: ${articles.length} 篇文章');
    return articles;
  }

  /// 解析 Atom 格式
  static List<RssArticle> _parseAtom(XmlElement root, String feedUrl) {
    final articles = <RssArticle>[];

    for (final entry in root.findElements('entry')) {
      final title = _getText(entry, 'title');
      final linkEl = entry.findElements('link').firstOrNull;
      final link = linkEl?.getAttribute('href') ?? '';
      if (title.isEmpty || link.isEmpty) continue;

      articles.add(RssArticle(
        origin: feedUrl,
        title: title,
        link: link,
        description: _getText(entry, 'summary'),
        image: _getImage(entry),
        content: _firstNonEmpty([
          _getText(entry, 'content'),
          _getText(entry, 'summary'),
        ]),
        pubDate: _parseDate(_firstNonEmpty([
          _getText(entry, 'updated'),
          _getText(entry, 'published'),
        ])),
      ));
    }

    LogHelper.info('[RSS] 解析 Atom 完成: ${articles.length} 篇文章');
    return articles;
  }

  static String _getText(XmlElement parent, String tag) {
    return parent.findElements(tag).firstOrNull?.innerText.trim() ?? '';
  }

  static String _firstNonEmpty(List<String> values) {
    for (final value in values) {
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  static String? _getImage(XmlElement item) {
    // <enclosure url="..." type="image/...">
    for (final enc in item.findElements('enclosure')) {
      final type = enc.getAttribute('type') ?? '';
      if (type.startsWith('image/')) {
        return enc.getAttribute('url');
      }
    }
    // <media:content url="...">
    for (final media in item.findElements('media:content')) {
      return media.getAttribute('url');
    }
    // 从 description 中提取第一个 <img>
    final desc = _getText(item, 'description');
    final imgMatch = RegExp(r'<img[^>]+src="([^"]+)"').firstMatch(desc);
    if (imgMatch != null) return imgMatch.group(1);
    return null;
  }

  static int _parseDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return 0;
    try {
      return DateTime.parse(dateStr).millisecondsSinceEpoch;
    } catch (_) {
      // 尝试常见格式
      for (final fmt in [
        RegExp(r'(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})'),
        RegExp(r'(\d{4})-(\d{2})-(\d{2}) (\d{2}):(\d{2}):(\d{2})'),
      ]) {
        final m = fmt.firstMatch(dateStr);
        if (m != null) {
          try {
            return DateTime(
              int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!),
              int.parse(m.group(4)!), int.parse(m.group(5)!), int.parse(m.group(6)!),
            ).millisecondsSinceEpoch;
          } catch (_) {}
        }
      }
      return 0;
    }
  }

  static Map<String, dynamic> _parseHeaders(String? header) {
    if (header == null || header.isEmpty) return {};
    try {
      return Map<String, dynamic>.from(
        Map<String, String>.fromEntries(
          header.split('\n').map((line) {
            final parts = line.split(':');
            if (parts.length >= 2) {
              return MapEntry(parts[0].trim(), parts.sublist(1).join(':').trim());
            }
            return MapEntry(line, '');
          }),
        ),
      );
    } catch (_) {
      return {};
    }
  }
}
