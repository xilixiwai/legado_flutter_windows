import 'dart:convert';

import '../analyzer/analyze_rule.dart';

/// 发现页 URL 条目，解析自 BookSource.exploreUrl。
class ExploreUrlItem {
  final String title;
  final String url;
  final int flexGrow;
  final double flexBasisPercent;

  const ExploreUrlItem({
    required this.title,
    required this.url,
    this.flexGrow = 1,
    this.flexBasisPercent = 0.25,
  });

  bool get isHeader => url.isEmpty;

  /// 兼容源项目的发现地址格式：
  /// JSON 数组、`标题::URL` 列表、`@js:`/`<js>` 动态生成和单个 URL。
  static List<ExploreUrlItem> parse(String? exploreUrl, String bookSourceUrl) {
    if (exploreUrl == null || exploreUrl.trim().isEmpty) return [];

    final cleanUrl = _cleanBaseUrl(bookSourceUrl);
    final baseUri = Uri.tryParse(cleanUrl);
    var rule = _evaluateDynamicExploreUrl(exploreUrl.trim(), cleanUrl);

    if (_isDynamicScriptRule(rule)) {
      return [ExploreUrlItem(title: '动态发现', url: rule)];
    }

    if (rule.startsWith('[')) {
      try {
        final list = json.decode(rule) as List;
        return list.whereType<Map>().map((item) {
          final title = item['title']?.toString() ?? '';
          final style = item['style'] is Map ? item['style'] as Map : null;
          return ExploreUrlItem(
            title: title,
            url: _resolveUrl(item['url']?.toString() ?? '', baseUri, cleanUrl),
            flexGrow: style?['layout_flexGrow'] as int? ?? 1,
            flexBasisPercent:
                (style?['layout_flexBasisPercent'] as num?)?.toDouble() ?? 0.25,
          );
        }).toList();
      } catch (_) {}
    }

    final textItems = _parseTextKinds(rule, baseUri, cleanUrl);
    if (textItems.isNotEmpty) return textItems;

    if (rule.startsWith('http://') || rule.startsWith('https://')) {
      return [ExploreUrlItem(title: '发现', url: rule)];
    }

    return [
      ExploreUrlItem(title: '发现', url: _resolveUrl(rule, baseUri, cleanUrl)),
    ];
  }

  static String _evaluateDynamicExploreUrl(String exploreUrl, String baseUrl) {
    try {
      String? jsCode;
      final lowerExploreUrl = exploreUrl.toLowerCase();
      if (lowerExploreUrl.startsWith('@js:')) {
        jsCode = exploreUrl.substring(4);
      } else if (lowerExploreUrl.startsWith('<js>')) {
        final end = lowerExploreUrl.lastIndexOf('</js>');
        if (end > 4) jsCode = exploreUrl.substring(4, end);
      }
      if (jsCode == null || jsCode.trim().isEmpty) return exploreUrl;

      final rule = AnalyzeRule(baseUrl: baseUrl)..setContent('');
      final result = rule.getString('@js:$jsCode').trim();
      return result.isNotEmpty ? result : exploreUrl;
    } catch (_) {
      return exploreUrl;
    }
  }

  static List<ExploreUrlItem> _parseTextKinds(
    String rule,
    Uri? baseUri,
    String fallbackBase,
  ) {
    final parts = rule
        .split(RegExp(r'(&&|\r?\n)+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length <= 1 && !rule.contains('::')) return [];

    final items = <ExploreUrlItem>[];
    for (final part in parts) {
      final splitIndex = part.indexOf('::');
      if (splitIndex < 0) {
        items.add(ExploreUrlItem(title: part, url: ''));
        continue;
      }
      final title = part.substring(0, splitIndex).trim();
      final url = part.substring(splitIndex + 2).trim();
      items.add(
        ExploreUrlItem(
          title: title,
          url: _resolveUrl(url, baseUri, fallbackBase),
        ),
      );
    }
    return items;
  }

  static String _resolveUrl(String url, Uri? baseUri, String fallbackBase) {
    if (url.isEmpty) return '';
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    if (_isDynamicScriptRule(url)) return url;
    final protectedUrl = _protectTemplate(url);
    try {
      if (baseUri != null) {
        return _restoreTemplate(baseUri.resolve(protectedUrl).toString());
      }
    } catch (_) {}
    return _restoreTemplate(
      '$fallbackBase${url.startsWith('/') ? '' : '/'}$protectedUrl',
    );
  }

  static String _protectTemplate(String url) => url
      .replaceAll('{{', '__LEGADO_TEMPLATE_OPEN__')
      .replaceAll('}}', '__LEGADO_TEMPLATE_CLOSE__');

  static String _restoreTemplate(String url) => url
      .replaceAll('__LEGADO_TEMPLATE_OPEN__', '{{')
      .replaceAll('__LEGADO_TEMPLATE_CLOSE__', '}}');

  static bool _isDynamicScriptRule(String rule) {
    final lower = rule.trimLeft().toLowerCase();
    return lower.startsWith('@js:') || lower.startsWith('<js>');
  }

  /// 清理 bookSourceUrl 中的 Legado 自定义后缀（如 ##@xxx）。
  static String _cleanBaseUrl(String url) {
    final hashIdx = url.indexOf('##');
    if (hashIdx > 0) url = url.substring(0, hashIdx);
    url = url.trim();
    if (url.endsWith('/')) url = url.substring(0, url.length - 1);
    return url;
  }
}
