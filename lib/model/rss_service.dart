import 'package:dio/dio.dart';
import 'package:xml/xml.dart';
import '../analyzer/source_js_library.dart';
import '../data/entities/rss_article.dart';
import '../utils/logger.dart';
import '../utils/source_header_resolver.dart';
import '../utils/url_utils.dart';
import 'dio_helper.dart';
import 'source_rate_limiter.dart';

/// RSS/Atom Feed 解析服务
class RssService {
  static final Dio _dio = DioHelper.create(
    receiveTimeout: const Duration(seconds: 15),
  );

  /// 抓取并解析 RSS Feed
  static Future<List<RssArticle>> fetchFeed(
    String feedUrl, {
    String? header,
    String? concurrentRate,
    bool enabledCookieJar = true,
    String? jsLib,
    Map<String, dynamic> sourceInfo = const {},
  }) async {
    LogHelper.info('[RSS] 抓取 Feed: $feedUrl');

    try {
      // Prepare the library before evaluating scripted/template headers. Keep
      // the persisted source identity (also the limiter/DB key) for this realm;
      // each refresh supplies fresh fields rather than caching credentials.
      final headers = await SourceJsLibrary.run(
        sourceKey: feedUrl,
        jsLib: jsLib,
        action: () => SourceHeaderResolver.parse(
          header,
          baseUrl: feedUrl,
          variables: {
            'source': {
              ...sourceInfo,
              'sourceUrl': feedUrl,
              'header': header,
              'jsLib': jsLib,
              'concurrentRate': concurrentRate,
              'enabledCookieJar': enabledCookieJar,
            },
          },
        ),
      );
      final response =
          await SourceRateLimiter(
            sourceKey: feedUrl,
            concurrentRate: concurrentRate,
          ).withLimit(
            () => _dio.get(
              feedUrl,
              options: Options(
                headers: headers,
                extra: {'enabledCookieJar': enabledCookieJar},
                receiveTimeout: const Duration(seconds: 15),
                responseType: ResponseType.plain,
              ),
            ),
          );

      final xmlStr = response.data?.toString();
      if (xmlStr == null || xmlStr.isEmpty) {
        LogHelper.warning('[RSS] Feed 内容为空');
        return [];
      }

      return parseFeedXml(
        xmlStr,
        feedUrl,
        baseUrl: DioHelper.responseUri(response).toString(),
      );
    } catch (e, stackTrace) {
      LogHelper.error(
        '[RSS] 抓取 Feed 失败: $feedUrl',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  /// 解析 RSS/Atom XML 字符串，供测试和已获取内容的调用方复用。
  static List<RssArticle> parseFeedXml(
    String xmlStr,
    String feedUrl, {
    String? baseUrl,
  }) {
    return tryParseFeedXml(xmlStr, feedUrl, baseUrl: baseUrl) ?? [];
  }

  /// null means this is not a valid feed. An empty list is a recognized feed
  /// with no articles, and must not fall through to HTML link extraction.
  static List<RssArticle>? tryParseFeedXml(
    String xmlStr,
    String feedUrl, {
    String? baseUrl,
  }) {
    try {
      final doc = XmlDocument.parse(xmlStr);
      final root = doc.rootElement;
      final rootTag = root.name.local.toLowerCase();

      if (rootTag == 'rss' || rootTag == 'rdf') {
        return _parseRss(root, feedUrl, baseUrl ?? feedUrl);
      } else if (rootTag == 'feed') {
        return _parseAtom(root, feedUrl, baseUrl ?? feedUrl);
      }

      return null;
    } catch (e, stackTrace) {
      LogHelper.debug('[RSS] 非有效 Feed XML: $e', stackTrace: stackTrace);
      return null;
    }
  }

  /// 解析 RSS 2.0 与 RSS 1.0（RDF）格式
  static List<RssArticle> _parseRss(
    XmlElement root,
    String feedUrl,
    String baseUrl,
  ) {
    final articles = <RssArticle>[];

    for (final item in _findRssItems(root)) {
      final title = _getText(item, 'title');
      final linkEl = item.findElements('link').firstOrNull;
      final link = linkEl == null
          ? ''
          : _resolveLink(linkEl.innerText, linkEl, baseUrl);
      if (title.isEmpty || link.isEmpty) continue;

      articles.add(
        RssArticle(
          origin: feedUrl,
          title: title,
          link: link,
          description: _getText(item, 'description'),
          image: _getImage(item, baseUrl),
          content: _firstNonEmpty([
            _getText(item, 'content:encoded'),
            _getText(item, 'description'),
          ]),
          // RSS 1.0 没有 pubDate，用 Dublin Core 的 dc:date（ISO 8601）。
          // 文章列表按 pubDate 倒序排，取不到会全为 0、顺序变成随机。
          pubDate: _parseDate(
            _firstNonEmpty([
              _getText(item, 'pubDate'),
              _getText(item, 'dc:date'),
            ]),
          ),
        ),
      );
    }

    LogHelper.info('[RSS] 解析 RSS 完成: ${articles.length} 篇文章');
    return articles;
  }

  /// 找出 feed 里的 item 节点，兼容 RSS 2.0 与 RSS 1.0 两种结构。
  ///
  /// RSS 2.0 里 `<item>` 在 `<channel>` 内部；RSS 1.0 / RDF 里它是 `<channel>`
  /// 的**兄弟节点**，channel 里只放 `<items><rdf:Seq>` 索引。上游 Kotlin 版用的
  /// 是 pull parser，在整篇文档里认 `item` 标签、根本不看 channel，所以两种结构
  /// 都能过；这里按同样的口径取。
  static Iterable<XmlElement> _findRssItems(XmlElement root) {
    final channel = root.findElements('channel').firstOrNull;
    final inChannel = channel?.findElements('item') ?? const <XmlElement>[];
    if (inChannel.isNotEmpty) return inChannel;
    // channel 里没有（RSS 1.0），退回根节点下找。
    return root.findElements('item');
  }

  /// 解析 Atom 格式
  static List<RssArticle> _parseAtom(
    XmlElement root,
    String feedUrl,
    String baseUrl,
  ) {
    final articles = <RssArticle>[];

    for (final entry in root.findElements('entry')) {
      final title = _getText(entry, 'title');
      final alternateLinks = entry.findElements('link').where((link) {
        final rel = link.getAttribute('rel') ?? 'alternate';
        return rel == 'alternate' &&
            (link.getAttribute('href')?.trim().isNotEmpty ?? false);
      });
      final linkEl =
          alternateLinks.where((link) {
            final type = link.getAttribute('type');
            return type == null ||
                type == 'text/html' ||
                type == 'application/xhtml+xml';
          }).firstOrNull ??
          alternateLinks.firstOrNull;
      final link = linkEl == null
          ? ''
          : _resolveLink(linkEl.getAttribute('href'), linkEl, baseUrl);
      if (title.isEmpty || link.isEmpty) continue;

      articles.add(
        RssArticle(
          origin: feedUrl,
          title: title,
          link: link,
          description: _getText(entry, 'summary'),
          image: _getImage(entry, baseUrl),
          content: _firstNonEmpty([
            _getText(entry, 'content'),
            _getText(entry, 'summary'),
          ]),
          pubDate: _parseDate(
            _firstNonEmpty([
              _getText(entry, 'updated'),
              _getText(entry, 'published'),
            ]),
          ),
        ),
      );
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

  // XML Base applies from the document root down to the URL-bearing element.
  // The persisted origin remains the user's source URL, even after redirects.
  static String _resolveLink(
    String? value,
    XmlElement element,
    String baseUrl,
  ) {
    final parents = <XmlElement>[];
    XmlNode? current = element;
    while (current != null) {
      if (current is XmlElement) parents.add(current);
      current = current.parent;
    }
    var resolvedBase = baseUrl;
    for (final parent in parents.reversed) {
      final declaredBase = parent.getAttribute('xml:base');
      if (declaredBase?.trim().isNotEmpty == true) {
        resolvedBase = UrlUtils.absolute(declaredBase, resolvedBase);
      }
    }
    return UrlUtils.absolute(value, resolvedBase);
  }

  static String? _getImage(XmlElement item, String baseUrl) {
    // <enclosure url="..." type="image/...">
    for (final enc in item.findElements('enclosure')) {
      final type = enc.getAttribute('type') ?? '';
      if (type.startsWith('image/')) {
        final image = _resolveLink(enc.getAttribute('url'), enc, baseUrl);
        if (image.isNotEmpty) return image;
      }
    }
    // <media:content url="...">
    for (final media in item.findElements('media:content')) {
      final image = _resolveLink(media.getAttribute('url'), media, baseUrl);
      if (image.isNotEmpty) return image;
    }
    // 从 description 中提取第一个 <img>
    final desc = _getText(item, 'description');
    final imgMatch = RegExp(r'<img[^>]+src="([^"]+)"').firstMatch(desc);
    if (imgMatch != null) {
      return _resolveLink(
        imgMatch.group(1),
        item.findElements('description').firstOrNull ?? item,
        baseUrl,
      );
    }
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
              int.parse(m.group(1)!),
              int.parse(m.group(2)!),
              int.parse(m.group(3)!),
              int.parse(m.group(4)!),
              int.parse(m.group(5)!),
              int.parse(m.group(6)!),
            ).millisecondsSinceEpoch;
          } catch (_) {}
        }
      }
      return 0;
    }
  }
}
