import 'dart:convert';

import 'package:html/parser.dart' as html_parser;

class SubscriptionContentDocument {
  SubscriptionContentDocument._();

  static String build({
    required String content,
    required String baseUrl,
    String? style,
    String? contentWhitelist,
    String? contentBlacklist,
  }) {
    final body = sanitizeHtml(
      content: content,
      baseUrl: baseUrl,
      contentWhitelist: contentWhitelist,
      contentBlacklist: contentBlacklist,
    );
    final css = style?.trim().isNotEmpty == true
        ? style!.trim()
        : '''
img { max-width: 100% !important; width: auto; height: auto; }
video { object-fit: fill; max-width: 100% !important; width: auto; height: auto; }
body { word-wrap: break-word; height: auto; max-width: 100%; width: auto; line-height: 1.65; padding: 16px; box-sizing: border-box; }
''';
    final safeBaseUrl = htmlEscape.convert(baseUrl);
    return '''
<!doctype html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<base href="$safeBaseUrl">
<style>$css</style>
</head>
<body>$body</body>
</html>
''';
  }

  static String sanitizeHtml({
    required String content,
    required String baseUrl,
    String? contentWhitelist,
    String? contentBlacklist,
  }) {
    final document = html_parser.parse(content);
    document.querySelectorAll('script').forEach((element) => element.remove());

    final blacklist = _patterns(contentBlacklist);
    final List<String> whitelist = blacklist.isEmpty
        ? _patterns(contentWhitelist)
        : const [];
    if (blacklist.isNotEmpty || whitelist.isNotEmpty) {
      const resourceTags = {
        'img',
        'video',
        'audio',
        'source',
        'iframe',
        'link',
      };
      final resources = document.querySelectorAll(
        '[src], [poster], link[href]',
      );
      for (final element in resources) {
        if (!resourceTags.contains(element.localName)) continue;
        final rawUrl =
            element.attributes['src'] ??
            element.attributes['poster'] ??
            element.attributes['href'];
        if (rawUrl == null || rawUrl.trim().isEmpty) continue;
        final url = _absoluteUrl(baseUrl, rawUrl);
        if (_shouldBlock(url, blacklist, whitelist)) element.remove();
      }
    }

    return document.body?.innerHtml ?? htmlEscape.convert(content);
  }

  static List<String> _patterns(String? raw) => (raw ?? '')
      .split(',')
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toList();

  static String _absoluteUrl(String baseUrl, String rawUrl) {
    final base = Uri.tryParse(baseUrl);
    return base?.resolve(rawUrl).toString() ?? rawUrl;
  }

  static bool _shouldBlock(
    String url,
    List<String> blacklist,
    List<String> whitelist,
  ) {
    if (blacklist.any((pattern) => _matches(url, pattern))) return true;
    return whitelist.isNotEmpty &&
        !whitelist.any((pattern) => _matches(url, pattern));
  }

  static bool _matches(String url, String pattern) {
    if (url.startsWith(pattern)) return true;
    try {
      return RegExp('^(?:$pattern)\$').hasMatch(url);
    } catch (_) {
      return false;
    }
  }
}
