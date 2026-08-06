import 'dart:io';
import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:html/dom.dart' as dom;
import 'package:html_unescape/html_unescape.dart';
import '../../config/app_constants.dart';
import '../../data/entities/book.dart';
import '../../utils/logger.dart';
import '../../utils/path_utils.dart';
import 'book_file_parser.dart';
import 'local_book_result.dart';

class EpubParser extends BookFileParser {
  @override
  List<String> get supportedExtensions => ['.epub'];

  @override
  Future<LocalBookResult> parse(File file) async {
    LogHelper.info('[EPUB] 开始解析: ${file.path}');
    final bookUrl = '${AppConstants.localScheme}${file.path}';

    final bytes = await file.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    // 1. 解析 container.xml 找到 OPF 文件路径
    final opfPath = _findOpfPath(archive);
    if (opfPath == null) {
      throw Exception('无法找到 OPF 文件');
    }
    LogHelper.debug('[EPUB] OPF 路径: $opfPath');

    // 2. 解析 OPF 获取元数据和章节列表
    final opfEntry = archive.findFile(opfPath);
    if (opfEntry == null) {
      throw Exception('无法读取 OPF 文件: $opfPath');
    }
    final opfContent = utf8.decode(opfEntry.content as List<int>);
    final opfDir = _dirname(opfPath);
    final metadata = _parseOpf(opfContent, opfDir);

    // 3. 按 spine 顺序提取章节内容
    final chapters = <_EpubChapter>[];
    for (final item in metadata.spineItems) {
      final href = item.href;
      final fullPath = opfDir.isNotEmpty ? '$opfDir/$href' : href;
      final entry = archive.findFile(fullPath);
      if (entry == null) {
        LogHelper.warning('[EPUB] 章节文件未找到: $fullPath');
        continue;
      }

      final xhtmlContent = utf8.decode(entry.content as List<int>);
      final plainText = _htmlToPlainText(xhtmlContent);
      if (plainText.trim().isEmpty) continue;

      final title =
          _extractTitleFromXhtml(xhtmlContent) ?? '第${chapters.length + 1}章';
      chapters.add(_EpubChapter(title: title, content: plainText));
    }

    if (chapters.isEmpty) {
      throw Exception('EPUB 未包含任何章节内容');
    }

    // 4. 拼接所有章节为纯文本，保存到缓存文件
    final buffer = StringBuffer();
    final localChapters = <LocalChapter>[];
    for (final chapter in chapters) {
      final startIndex = buffer.length;
      if (buffer.isNotEmpty) {
        buffer.write('\n\n');
      }
      buffer.write(chapter.title);
      buffer.write('\n\n');
      buffer.write(chapter.content);
      final endIndex = buffer.length;
      localChapters.add(
        LocalChapter(
          title: chapter.title,
          startIndex: startIndex,
          endIndex: endIndex,
        ),
      );
    }

    final fullContent = buffer.toString();

    // 5. 保存到缓存文件（供 readChapterContent 使用）
    // 缓存键必须和数据库中的 bookUrl 完全一致。
    // 旧实现这里使用原始文件路径，而阅读器使用 local://文件路径读取，
    // 两者的 hash 不同，导致 EPUB 已解析但正文缓存永远找不到。
    final cachePath = PathUtils.getEpubCachePath(bookUrl);
    final cacheFile = File(cachePath);
    await cacheFile.parent.create(recursive: true);
    await cacheFile.writeAsString(fullContent, flush: true);
    LogHelper.info('[EPUB] 缓存文件已保存: $cachePath (${fullContent.length} 字符)');

    // 6. 构建 Book 对象
    final book = Book(
      bookUrl: bookUrl,
      name: metadata.title ?? _basenameWithoutExt(file.path),
      author: metadata.author ?? '',
      coverUrl: null,
      intro: metadata.description,
      origin: AppConstants.localOrigin,
      charset: 'utf-8',
    );

    LogHelper.info('[EPUB] 解析完成: ${metadata.title}, ${chapters.length} 章');
    return LocalBookResult(
      book: book,
      chapters: localChapters,
      fullContent: '', // 内容已写入缓存文件，不占用内存
    );
  }

  /// 从 container.xml 找到 OPF 文件路径
  String? _findOpfPath(Archive archive) {
    final containerEntry = archive.findFile('META-INF/container.xml');
    if (containerEntry == null) return null;

    final xml = utf8.decode(containerEntry.content as List<int>);
    final doc = XmlDocument.parse(xml);
    final rootfiles = doc.findAllElements('rootfile');
    for (final rf in rootfiles) {
      final path = rf.getAttribute('full-path');
      if (path != null && path.isNotEmpty) return path;
    }
    return null;
  }

  /// 解析 OPF 文件
  _OpfMetadata _parseOpf(String opfContent, String opfDir) {
    final doc = XmlDocument.parse(opfContent);

    // 提取元数据
    String? title;
    String? author;
    String? description;
    String? coverImagePath;

    final metadata = doc.findAllElements('metadata').firstOrNull;
    if (metadata != null) {
      title = _getElementText(metadata, 'title');
      author = _getElementText(metadata, 'creator');
      description = _getElementText(metadata, 'description');
    }

    // 构建 id -> href 映射
    final manifest = <String, _ManifestItem>{};
    final manifestEl = doc.findAllElements('manifest').firstOrNull;
    if (manifestEl != null) {
      for (final item in manifestEl.findAllElements('item')) {
        final id = item.getAttribute('id') ?? '';
        final href = item.getAttribute('href') ?? '';
        final mediaType = item.getAttribute('media-type') ?? '';
        if (id.isNotEmpty && href.isNotEmpty) {
          manifest[id] = _ManifestItem(
            id: id,
            href: _decodeHref(href),
            mediaType: mediaType,
          );
        }
        // 检测封面图
        if (mediaType.startsWith('image/') &&
            (id.toLowerCase().contains('cover') ||
                href.toLowerCase().contains('cover'))) {
          coverImagePath = opfDir.isNotEmpty ? '$opfDir/$href' : href;
        }
      }
    }

    // 提取 spine（阅读顺序）
    final spineItems = <_ManifestItem>[];
    final spineEl = doc.findAllElements('spine').firstOrNull;
    if (spineEl != null) {
      for (final itemRef in spineEl.findAllElements('itemref')) {
        final idRef = itemRef.getAttribute('idref') ?? '';
        if (manifest.containsKey(idRef)) {
          final item = manifest[idRef]!;
          // 只包含 XHTML 内容文件
          if (item.mediaType.contains('html') ||
              item.mediaType.contains('xml')) {
            spineItems.add(item);
          }
        }
      }
    }

    return _OpfMetadata(
      title: title,
      author: author,
      description: description,
      coverImagePath: coverImagePath,
      spineItems: spineItems,
    );
  }

  /// XHTML 转纯文本
  String _htmlToPlainText(String xhtml) {
    try {
      final doc = html_parser.parse(xhtml);
      final buffer = StringBuffer();

      void walkNode(dynamic node) {
        if (node is dom.Element) {
          final tag = node.localName?.toLowerCase() ?? '';
          // 块级标签前换行
          if ([
            'p',
            'div',
            'h1',
            'h2',
            'h3',
            'h4',
            'h5',
            'h6',
            'br',
            'li',
            'blockquote',
          ].contains(tag)) {
            if (buffer.isNotEmpty && !buffer.toString().endsWith('\n')) {
              buffer.write('\n');
            }
          }
          // 标题加空行
          if (tag.startsWith('h') && tag.length == 2) {
            buffer.write('\n');
          }
          // 递归处理子节点
          for (final child in node.nodes) {
            walkNode(child);
          }
          // 块级标签后换行
          if ([
            'p',
            'div',
            'h1',
            'h2',
            'h3',
            'h4',
            'h5',
            'h6',
            'li',
            'blockquote',
          ].contains(tag)) {
            if (!buffer.toString().endsWith('\n')) {
              buffer.write('\n');
            }
          }
          // br 标签
          if (tag == 'br') {
            buffer.write('\n');
          }
        } else if (node is dom.Text) {
          final text = node.text;
          if (text.isNotEmpty) {
            buffer.write(text);
          }
        }
      }

      for (final node in doc.body?.nodes ?? []) {
        walkNode(node);
      }

      // 清理多余空行
      var result = buffer.toString();
      result = RegExp(r'\n{3,}').allMatches(result).isEmpty
          ? result
          : result.replaceAll(RegExp(r'\n{3,}'), '\n\n');
      result = result.trim();

      // 解码 HTML 实体
      return HtmlUnescape().convert(result);
    } catch (e) {
      LogHelper.error('[EPUB] HTML 转文本失败', error: e);
      return '';
    }
  }

  /// 从 XHTML 提取标题
  String? _extractTitleFromXhtml(String xhtml) {
    try {
      final doc = html_parser.parse(xhtml);
      // 尝试 <h1>-<h3>
      for (final tag in ['h1', 'h2', 'h3']) {
        final el = doc.querySelector(tag);
        if (el != null && el.text.trim().isNotEmpty) {
          return el.text.trim();
        }
      }
      // 尝试 <title>
      final titleEl = doc.querySelector('title');
      if (titleEl != null && titleEl.text.trim().isNotEmpty) {
        return titleEl.text.trim();
      }
    } catch (_) {}
    return null;
  }

  String _getElementText(XmlElement parent, String name) {
    final el = parent.findAllElements(name).firstOrNull;
    return el?.innerText.trim() ?? '';
  }

  String _decodeHref(String href) {
    return Uri.decodeComponent(href);
  }

  String _dirname(String path) {
    final lastSlash = path.lastIndexOf('/');
    return lastSlash > 0 ? path.substring(0, lastSlash) : '';
  }

  String _basenameWithoutExt(String path) {
    var name = path.replaceAll('\\', '/');
    final lastSlash = name.lastIndexOf('/');
    if (lastSlash >= 0) name = name.substring(lastSlash + 1);
    final lastDot = name.lastIndexOf('.');
    if (lastDot > 0) name = name.substring(0, lastDot);
    return name;
  }
}

class _EpubChapter {
  final String title;
  final String content;
  const _EpubChapter({required this.title, required this.content});
}

class _ManifestItem {
  final String id;
  final String href;
  final String mediaType;
  const _ManifestItem({
    required this.id,
    required this.href,
    required this.mediaType,
  });
}

class _OpfMetadata {
  final String? title;
  final String? author;
  final String? description;
  final String? coverImagePath;
  final List<_ManifestItem> spineItems;
  const _OpfMetadata({
    this.title,
    this.author,
    this.description,
    this.coverImagePath,
    required this.spineItems,
  });
}
