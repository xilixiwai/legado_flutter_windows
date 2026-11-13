import 'epub_heading.dart';
import 'epub_paragraph.dart';
import 'epub_image.dart';
export 'epub_heading.dart';
export 'epub_paragraph.dart';
export 'epub_image.dart';

class EpubImageMarker {
  static const String _prefix = '[[LEGADO_EPUB_IMAGE|';
  static const String _suffix = ']]';
  static const inlinePrefix = '[[LEGADO_EPUB_INLINE_IMAGE|';
  static const objectCharacter = '\uFFFC';

  final String path;
  final int width;
  final int height;
  final EpubImageStyle style;

  const EpubImageMarker({
    required this.path,
    required this.width,
    required this.height,
    this.style = const EpubImageStyle(),
  });

  static String encode({
    required String path,
    required int width,
    required int height,
    EpubImageStyle style = const EpubImageStyle(),
  }) {
    final metadata = style.isEmpty ? '' : '|s:${style.encode()}';
    return '$_prefix${Uri.encodeComponent(path)}|$width|$height$metadata$_suffix';
  }

  static EpubImageMarker? tryParse(String value) {
    final rawText = value.trim();
    final paragraph = EpubParagraphMarker.tryParse(rawText);
    var text = paragraph?.text.trim() ?? rawText;
    while (EpubAnchorMarker.prefixLength(text) > 0) {
      text = text.substring(EpubAnchorMarker.prefixLength(text));
    }
    if (!text.startsWith(_prefix) || !text.endsWith(_suffix)) return null;
    final payload = text.substring(
      _prefix.length,
      text.length - _suffix.length,
    );
    final parts = payload.split('|');
    if (parts.length != 3 && parts.length != 4) return null;
    final width = int.tryParse(parts[1]);
    final height = int.tryParse(parts[2]);
    if (width == null || height == null || width <= 0 || height <= 0) {
      return null;
    }
    try {
      final style = parts.length == 3
          ? const EpubImageStyle()
          : parts[3].startsWith('s:')
          ? EpubImageStyle.decode(parts[3].substring(2))
          : null;
      if (style == null) return null;
      return EpubImageMarker(
        path: Uri.decodeComponent(parts[0]),
        width: width,
        height: height,
        style: style,
      );
    } catch (_) {
      return null;
    }
  }

  static String encodeInline(EpubImageMarker image) => encode(
    path: image.path,
    width: image.width,
    height: image.height,
    style: image.style,
  ).replaceFirst(_prefix, inlinePrefix);

  static ({EpubImageMarker image, int length})? tryParseInline(
    String text,
    int offset,
  ) {
    if (!text.startsWith(inlinePrefix, offset)) return null;
    final end = text.indexOf(_suffix, offset + inlinePrefix.length);
    if (end < 0) return null;
    final image = tryParse(
      '$_prefix${text.substring(offset + inlinePrefix.length, end)}$_suffix',
    );
    return image == null ? null : (image: image, length: end + 2 - offset);
  }

  static List<EpubImageMarker> extract(String content) {
    return RegExp(r'\[\[LEGADO_EPUB_(?:INLINE_)?IMAGE\|[^\]]+\]\]')
        .allMatches(content)
        .map((m) => tryParseInline(m[0]!, 0)?.image ?? tryParse(m[0]!))
        .whereType<EpubImageMarker>()
        .toList();
  }
}

/// EPUB 正文缓存中的显示层标记处理工具。
///
/// 搜索使用缓存正文，分页则会剥离块级、锚点和链接标记。两条链路必须
/// 使用同一套可见文本，否则搜索命中偏移会落在错误页面。
class EpubContentMarker {
  static const String _anchorPrefix = '[[LEGADO_EPUB_ANCHOR|';

  static String stripForDisplay(String content) {
    return content.split('\n').map(_stripLine).join('\n');
  }

  static String _stripLine(String line) {
    final block = EpubParagraphMarker.tryParse(line);
    final text = block?.text ?? line;
    final result = StringBuffer();
    var index = 0;

    while (index < text.length) {
      // Every supported inline marker begins with [[. Copy ordinary UTF-16
      // spans intact rather than trying every parser for every code unit.
      final nextMarker = text.indexOf('[[', index);
      if (nextMarker != index) {
        if (nextMarker < 0) {
          result.write(text.substring(index));
          break;
        }
        result.write(text.substring(index, nextMarker));
        index = nextMarker;
      }
      final image = EpubImageMarker.tryParseInline(text, index);
      if (image != null) {
        index += image.length;
        continue;
      }
      final script = EpubScriptMarker.tryParseOpen(text, index);
      if (script != null) {
        index += script.length;
        continue;
      }
      if (text.startsWith(EpubScriptMarker.close, index)) {
        index += EpubScriptMarker.close.length;
        continue;
      }
      final emphasis = EpubEmphasisMarker.tryParseOpen(text, index);
      if (emphasis != null) {
        index += emphasis.length;
        continue;
      }
      if (text.startsWith(EpubEmphasisMarker.close, index)) {
        index += EpubEmphasisMarker.close.length;
        continue;
      }
      final run = EpubHeadingRunMarker.tryParseOpen(text, index);
      if (run != null) {
        index += run.length;
        continue;
      }
      if (text.startsWith(EpubHeadingRunMarker.close, index)) {
        index += EpubHeadingRunMarker.close.length;
        continue;
      }
      final link = EpubLinkMarker.tryParseOpen(text, index);
      if (link != null) {
        index += link.length;
        continue;
      }
      if (text.startsWith(EpubLinkMarker.close, index)) {
        index += EpubLinkMarker.close.length;
        continue;
      }
      if (text.startsWith(_anchorPrefix, index)) {
        final markerLength = EpubAnchorMarker.prefixLength(
          text.substring(index),
        );
        if (markerLength > 0) {
          index += markerLength;
          continue;
        }
      }
      result.write(text[index]);
      index++;
    }
    return result.toString();
  }
}

/// EPUB 块级元素的排版元数据。
///
/// 正文缓存仍然使用文本格式。旧对齐标记保持可读，标题可附带有限元数据。
/// 新标记会改变缓存/分页 offset，不据此迁移历史坐标。
class EpubParagraphMarker {
  static const String _prefix = '[[LEGADO_EPUB_BLOCK|';
  static const String _suffix = ']]';

  static String encode(
    String alignment,
    String text, {
    EpubHeading? heading,
    EpubParagraphStyle? paragraph,
  }) {
    final metadata =
        '${heading == null ? '' : '|${heading.encode()}'}'
        '${paragraph == null || paragraph.isEmpty ? '' : '|p:${paragraph.encode()}'}';
    return '$_prefix$alignment$metadata$_suffix$text';
  }

  static ({
    String alignment,
    String text,
    EpubHeading? heading,
    EpubParagraphStyle? paragraph,
  })?
  tryParse(String value) {
    if (!value.startsWith(_prefix)) return null;
    final separator = value.indexOf(_suffix, _prefix.length);
    if (separator < 0) return null;
    final payload = value.substring(_prefix.length, separator).split('|');
    if (payload.length > 3) return null;
    final alignment = payload.first;
    if (!const {'left', 'center', 'right', 'justify'}.contains(alignment)) {
      return null;
    }
    EpubHeading? heading;
    EpubParagraphStyle? paragraph;
    for (final metadata in payload.skip(1)) {
      if (metadata.startsWith('p:')) {
        if (paragraph != null) return null;
        paragraph = EpubParagraphStyle.decode(metadata.substring(2));
        if (paragraph == null) return null;
      } else {
        if (heading != null) return null;
        heading = EpubHeading.decode(metadata);
        if (heading == null) return null;
      }
    }
    return (
      alignment: alignment,
      text: value.substring(separator + _suffix.length),
      heading: heading,
      paragraph: paragraph,
    );
  }

  /// Inspect the original leading blocks; never remove their styled content.
  static bool hasLeadingTitle(String content, String title) {
    final expected = title.replaceAll(RegExp(r'\s+'), '');
    var combined = '';
    var count = 0;
    for (final line in content.split('\n')) {
      final block = tryParse(line);
      final text = EpubContentMarker.stripForDisplay(
        line,
      ).replaceAll(RegExp(r'\s+'), '');
      if (block?.heading != null && combined.isEmpty && text.isNotEmpty) {
        return true;
      }
      if (text.isEmpty || EpubImageMarker.tryParse(line) != null) continue;
      combined += text;
      if (combined == expected) return true;
      if (!expected.startsWith(combined) || ++count >= 4) return false;
    }
    return false;
  }
}

class EpubAnchorMarker {
  static const String _prefix = '[[LEGADO_EPUB_ANCHOR|';
  static const String _suffix = ']]';

  static String encode(String id, {String? documentPath}) {
    final key = documentPath == null || documentPath.isEmpty
        ? id
        : '$documentPath#$id';
    return '$_prefix${Uri.encodeComponent(key)}$_suffix';
  }

  static String? tryParsePrefix(String value) {
    if (!value.startsWith(_prefix)) return null;
    final end = value.indexOf(_suffix, _prefix.length);
    if (end < 0) return null;
    try {
      return Uri.decodeComponent(value.substring(_prefix.length, end));
    } catch (_) {
      return null;
    }
  }

  static int prefixLength(String value) {
    if (!value.startsWith(_prefix)) return 0;
    final end = value.indexOf(_suffix, _prefix.length);
    return end < 0 ? 0 : end + _suffix.length;
  }

  /// 比较正文中的锚点键和链接目标。
  ///
  /// 部分 EPUB 的链接使用相对包根路径，而正文解析时使用带 OPF 目录的
  /// 完整路径（或反过来）。片段 id 仍然是精确匹配，路径则允许一方是
  /// 另一方的目录后缀，避免这类合法的路径表示差异导致脚注无法跳转。
  static bool matchesTarget(String storedKey, String requestedTarget) {
    final stored = _splitTarget(storedKey);
    final requested = _splitTarget(requestedTarget);
    if (stored.fragment != requested.fragment ||
        stored.fragment.isEmpty ||
        requested.fragment.isEmpty) {
      return false;
    }
    if (stored.path == requested.path) return true;
    return stored.path.endsWith('/${requested.path}') ||
        requested.path.endsWith('/${stored.path}');
  }

  static ({String path, String fragment}) _splitTarget(String value) {
    final decoded = _decode(value.trim());
    final separator = decoded.lastIndexOf('#');
    final rawPath = separator < 0 ? decoded : decoded.substring(0, separator);
    final rawFragment = separator < 0 ? '' : decoded.substring(separator + 1);
    return (path: _normalizePath(rawPath), fragment: rawFragment);
  }

  static String _normalizePath(String value) {
    final parts = <String>[];
    for (final part in value.replaceAll('\\', '/').split('/')) {
      if (part.isEmpty || part == '.') continue;
      if (part == '..') {
        if (parts.isNotEmpty) parts.removeLast();
        continue;
      }
      parts.add(part);
    }
    return parts.join('/').toLowerCase();
  }

  static String _decode(String value) {
    try {
      return Uri.decodeComponent(value);
    } catch (_) {
      return value;
    }
  }
}

class EpubLinkMarker {
  static const String _openPrefix = '[[LEGADO_EPUB_LINK|';
  static const String _openSuffix = ']]';
  static const String close = '[[/LEGADO_EPUB_LINK]]';

  static String encodeOpen(String target, {bool superscript = false}) {
    final encodedTarget = Uri.encodeComponent(target);
    return '$_openPrefix$encodedTarget|${superscript ? 1 : 0}$_openSuffix';
  }

  static ({String target, bool superscript, int length})? tryParseOpen(
    String value,
    int offset,
  ) {
    if (offset < 0 ||
        offset >= value.length ||
        !value.startsWith(_openPrefix, offset)) {
      return null;
    }
    final end = value.indexOf(_openSuffix, offset + _openPrefix.length);
    if (end < 0) return null;
    final payload = value.substring(offset + _openPrefix.length, end);
    final separator = payload.lastIndexOf('|');
    if (separator <= 0) return null;
    try {
      return (
        target: Uri.decodeComponent(payload.substring(0, separator)),
        superscript: payload.substring(separator + 1) == '1',
        length: end + _openSuffix.length - offset,
      );
    } catch (_) {
      return null;
    }
  }
}
