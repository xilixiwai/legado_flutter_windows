import 'dart:convert';

/// 发现页 URL 条目，解析自 BookSource.exploreUrl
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

  /// 解析 exploreUrl 字符串为条目列表
  /// 支持 JSON 数组格式和简单 URL
  static List<ExploreUrlItem> parse(String? exploreUrl, String bookSourceUrl) {
    if (exploreUrl == null || exploreUrl.trim().isEmpty) return [];

    final trimmed = exploreUrl.trim();
    // 清理 bookSourceUrl 中的 ##@ 后缀（Legado 自定义标识）
    final cleanUrl = _cleanBaseUrl(bookSourceUrl);
    final baseUri = Uri.tryParse(cleanUrl);
    final baseOrigin = baseUri != null ? '${baseUri.scheme}://${baseUri.host}' : cleanUrl;

    // 尝试 JSON 数组格式
    if (trimmed.startsWith('[')) {
      try {
        final list = json.decode(trimmed) as List;
        return list.whereType<Map<String, dynamic>>().map((item) {
          final title = item['title']?.toString() ?? '';
          var url = item['url']?.toString() ?? '';
          final style = item['style'] as Map<String, dynamic>?;
          final flexGrow = style?['layout_flexGrow'] as int? ?? 1;
          final flexBasisPercent = (style?['layout_flexBasisPercent'] as num?)?.toDouble() ?? 0.25;

          // 相对 URL 转绝对 URL
          if (url.isNotEmpty && !url.startsWith('http')) {
            url = '$baseOrigin${url.startsWith('/') ? '' : '/'}$url';
          }

          return ExploreUrlItem(
            title: title,
            url: url,
            flexGrow: flexGrow,
            flexBasisPercent: flexBasisPercent,
          );
        }).toList();
      } catch (_) {}
    }

    // 简单 URL 格式
    if (trimmed.startsWith('http')) {
      return [ExploreUrlItem(title: '发现', url: trimmed)];
    }
    return [ExploreUrlItem(title: '发现', url: '$baseOrigin${trimmed.startsWith('/') ? '' : '/'}$trimmed')];
  }

  /// 清理 bookSourceUrl 中的 Legado 自定义后缀（##@xxx）
  static String _cleanBaseUrl(String url) {
    // 移除 ## 及之后的内容（Legado 自定义标识）
    final hashIdx = url.indexOf('##');
    if (hashIdx > 0) url = url.substring(0, hashIdx);
    // 移除首尾空白
    url = url.trim();
    // 移除末尾多余的 /
    if (url.endsWith('/')) url = url.substring(0, url.length - 1);
    return url;
  }
}
