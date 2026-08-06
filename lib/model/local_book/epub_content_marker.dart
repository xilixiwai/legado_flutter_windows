class EpubImageMarker {
  static const String _prefix = '[[LEGADO_EPUB_IMAGE|';
  static const String _suffix = ']]';

  final String path;
  final int width;
  final int height;

  const EpubImageMarker({
    required this.path,
    required this.width,
    required this.height,
  });

  static String encode({
    required String path,
    required int width,
    required int height,
  }) {
    return '$_prefix${Uri.encodeComponent(path)}|$width|$height$_suffix';
  }

  static EpubImageMarker? tryParse(String value) {
    final rawText = value.trim();
    final paragraph = EpubParagraphMarker.tryParse(rawText);
    final text = paragraph?.text.trim() ?? rawText;
    if (!text.startsWith(_prefix) || !text.endsWith(_suffix)) return null;
    final payload = text.substring(
      _prefix.length,
      text.length - _suffix.length,
    );
    final parts = payload.split('|');
    if (parts.length != 3) return null;
    final width = int.tryParse(parts[1]);
    final height = int.tryParse(parts[2]);
    if (width == null || height == null || width <= 0 || height <= 0) {
      return null;
    }
    try {
      return EpubImageMarker(
        path: Uri.decodeComponent(parts[0]),
        width: width,
        height: height,
      );
    } catch (_) {
      return null;
    }
  }

  static List<EpubImageMarker> extract(String content) =>
      content.split('\n').map(tryParse).whereType<EpubImageMarker>().toList();
}

/// EPUB 块级元素的排版元数据。
///
/// 正文缓存仍然使用文本格式，避免改动章节偏移和搜索链路；这个前缀会在
/// 分页前被剥离，只负责把 XHTML/CSS 的段落对齐方式传递到阅读器。
class EpubParagraphMarker {
  static const String _prefix = '[[LEGADO_EPUB_BLOCK|';
  static const String _suffix = ']]';

  static String encode(String alignment, String text) {
    return '$_prefix$alignment$_suffix$text';
  }

  static ({String alignment, String text})? tryParse(String value) {
    if (!value.startsWith(_prefix)) return null;
    final separator = value.indexOf(_suffix, _prefix.length);
    if (separator < 0) return null;
    final alignment = value.substring(_prefix.length, separator);
    if (!const {'left', 'center', 'right', 'justify'}.contains(alignment)) {
      return null;
    }
    return (
      alignment: alignment,
      text: value.substring(separator + _suffix.length),
    );
  }
}
