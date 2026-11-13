import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:html_unescape/html_unescape.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import '../../config/app_constants.dart';
import '../../data/entities/book.dart';
import '../../utils/logger.dart';
import '../../utils/path_utils.dart';
import 'book_file_parser.dart';
import 'epub_content_marker.dart';
import 'epub_document_context.dart';
import 'epub_style_resolver.dart';
import 'local_book_result.dart';

class EpubBookInfo {
  final String? title;
  final String? author;
  final String? description;

  const EpubBookInfo({this.title, this.author, this.description});
}

class EpubParser extends BookFileParser {
  static const int cacheVersion = 11;
  static final Map<String, Future<void>> _cacheBuilds = {};

  @override
  List<String> get supportedExtensions => ['.epub'];

  /// Verify the source element before extending feedback over a list item.
  /// Reads only; existing chapter caches and their offsets remain untouched.
  Future<String?> listItemForAnchor(File file, String target) async {
    final separator = target.lastIndexOf('#');
    if (separator <= 0) return null;
    final path = target.substring(0, separator);
    final fragment = target.substring(separator + 1);
    final archive = ZipDecoder().decodeBytes(await file.readAsBytes());
    final entries = archive.files
        .where(
          (entry) =>
              entry.isFile &&
              EpubAnchorMarker.matchesTarget('${entry.name}#$fragment', target),
        )
        .toList();
    final entry =
        archive.findFile(path) ?? (entries.length == 1 ? entries.single : null);
    if (entry == null) return null;
    final document = _cleanHtmlDocument(_decodeText(_entryBytes(entry)));
    final items = document.querySelectorAll('li');
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if ((item.attributes['id'] ?? item.attributes['name']) == fragment) {
        return '${entry.name}#li$i';
      }
    }
    return null;
  }

  /// 只校验 EPUB 包结构并读取元数据，不生成章节正文缓存。
  Future<EpubBookInfo> inspect(File file) async {
    final package = await _openPackage(file);
    return EpubBookInfo(
      title: _nonEmpty(package.metadata.title),
      author: _nonEmpty(package.metadata.author),
      description: _nonEmpty(package.metadata.description),
    );
  }

  /// 判断现有正文缓存是否由当前解析格式生成，且源文件没有变化。
  static Future<bool> isCacheValid(File file, String bookUrl) async {
    final cacheFile = File(PathUtils.getEpubCachePath(bookUrl));
    final metaFile = File(PathUtils.getEpubCacheMetaPath(bookUrl));
    if (!await cacheFile.exists() || !await metaFile.exists()) return false;

    try {
      final meta = jsonDecode(await metaFile.readAsString());
      if (meta is! Map<String, dynamic>) return false;
      final stat = await file.stat();
      final imageCount = meta['imageCount'] as int? ?? 0;
      var assetsValid = imageCount == 0;
      if (imageCount > 0) {
        final assetDir = Directory(PathUtils.getEpubAssetDir(bookUrl));
        if (await assetDir.exists()) {
          final extractedCount = await assetDir
              .list(recursive: true, followLinks: false)
              .where((entity) => entity is File)
              .length;
          assetsValid = extractedCount >= imageCount;
        }
      }
      return assetsValid &&
          meta['version'] == cacheVersion &&
          meta['sourceSize'] == stat.size &&
          meta['sourceModified'] == stat.modified.millisecondsSinceEpoch;
    } catch (_) {
      return false;
    }
  }

  /// 确保 EPUB 正文缓存存在且对应当前源文件。
  ///
  /// 阅读器的正文读取、字数预加载和章节初始化可能同时触发这里。用书籍
  /// 地址合并同一轮构建，避免多个调用同时解压同一个 EPUB，造成重复 IO 或
  /// 互相覆盖半成品缓存。
  static Future<void> ensureCache(File file, String bookUrl) async {
    if (await isCacheValid(file, bookUrl)) return;

    final pending = _cacheBuilds[bookUrl];
    if (pending != null) {
      await pending;
      return;
    }

    final future = EpubParser().parse(file).then((_) {});
    _cacheBuilds[bookUrl] = future;
    try {
      await future;
    } finally {
      if (identical(_cacheBuilds[bookUrl], future)) {
        _cacheBuilds.remove(bookUrl);
      }
    }
  }

  @override
  Future<LocalBookResult> parse(File file) async {
    LogHelper.info('[EPUB] 开始解析: ${file.path}');
    final bookUrl = '${AppConstants.localScheme}${file.path}';
    final package = await _openPackage(file);
    final images = await _extractImages(package.archive, bookUrl);
    final documents = _EpubDocuments(package.archive);

    final tocEntries = _parseTableOfContents(package);
    final chapters = tocEntries.isNotEmpty
        ? _buildChaptersFromToc(package, tocEntries, images, documents)
        : _buildChaptersFromSpine(package, images, documents);

    if (chapters.isEmpty) {
      throw const FormatException('EPUB 未包含任何可阅读章节');
    }

    final buffer = StringBuffer();
    final localChapters = <LocalChapter>[];
    for (final chapter in chapters) {
      if (buffer.isNotEmpty) buffer.write('\n\n');
      final startIndex = buffer.length;
      final hasOriginalTitle = EpubParagraphMarker.hasLeadingTitle(
        chapter.content,
        chapter.title,
      );
      if (!hasOriginalTitle) buffer.write(chapter.title);
      if (chapter.content.isNotEmpty) {
        if (!hasOriginalTitle) buffer.write('\n\n');
        buffer.write(chapter.content);
      }
      final endIndex = buffer.length;
      localChapters.add(
        LocalChapter(
          title: chapter.title,
          startIndex: startIndex,
          endIndex: endIndex,
          isVolume: chapter.isVolume,
          level: chapter.level,
          parentId: chapter.parentId,
        ),
      );
    }

    final fullContent = buffer.toString();
    final cachePath = PathUtils.getEpubCachePath(bookUrl);
    final cacheFile = File(cachePath);
    await cacheFile.parent.create(recursive: true);
    await cacheFile.writeAsString(fullContent, flush: true);

    final stat = await file.stat();
    await File(PathUtils.getEpubCacheMetaPath(bookUrl)).writeAsString(
      jsonEncode({
        'version': cacheVersion,
        'sourceSize': stat.size,
        'sourceModified': stat.modified.millisecondsSinceEpoch,
        'imageCount': images.length,
      }),
      flush: true,
    );
    LogHelper.info('[EPUB] 缓存文件已保存: $cachePath (${fullContent.length} 字符)');

    final metadata = package.metadata;
    final book = Book(
      bookUrl: bookUrl,
      name: _nonEmpty(metadata.title) ?? _basenameWithoutExt(file.path),
      author: _nonEmpty(metadata.author) ?? '',
      intro: _nonEmpty(metadata.description),
      origin: AppConstants.localOrigin,
      originName: p.basename(file.path),
      charset: 'utf-8',
      totalChapterNum: localChapters.length,
      latestChapterTitle: localChapters.last.title,
      latestChapterTime: stat.modified.millisecondsSinceEpoch,
    );

    LogHelper.info(
      '[EPUB] 解析完成: ${book.name}, ${localChapters.length} 章 '
      '(目录=${tocEntries.isNotEmpty ? "TOC" : "spine"})',
    );
    return LocalBookResult(
      book: book,
      chapters: localChapters,
      fullContent: fullContent,
    );
  }

  Future<_EpubPackage> _openPackage(File file) async {
    if (!await file.exists()) {
      throw FileSystemException('EPUB 文件不存在', file.path);
    }
    if (await file.length() <= 0) {
      throw const FormatException('EPUB 文件为空');
    }

    final bytes = await file.readAsBytes();
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (e) {
      throw FormatException('EPUB ZIP 结构损坏: $e');
    }

    final opfPath = _findOpfPath(archive);
    if (opfPath == null) {
      throw const FormatException('EPUB 缺少 META-INF/container.xml 或 OPF 路径');
    }
    final opfEntry = archive.findFile(opfPath);
    if (opfEntry == null) {
      throw FormatException('EPUB 无法读取 OPF 文件: $opfPath');
    }

    final opfContent = _decodeText(_entryBytes(opfEntry));
    final metadata = _parseOpf(opfContent, opfPath);
    if (metadata.spineItems.isEmpty) {
      throw const FormatException('EPUB spine 为空');
    }
    return _EpubPackage(archive: archive, metadata: metadata);
  }

  String? _findOpfPath(Archive archive) {
    final containerEntry = archive.findFile('META-INF/container.xml');
    if (containerEntry == null) return null;

    try {
      final doc = XmlDocument.parse(_decodeText(_entryBytes(containerEntry)));
      for (final element in doc.descendants.whereType<XmlElement>()) {
        if (element.name.local != 'rootfile') continue;
        final path = element.getAttribute('full-path');
        if (path != null && path.trim().isNotEmpty) {
          return _normalizeArchivePath(path);
        }
      }
    } catch (e) {
      LogHelper.warning('[EPUB] container.xml 解析失败', error: e);
    }
    return null;
  }

  _OpfMetadata _parseOpf(String opfContent, String opfPath) {
    final doc = XmlDocument.parse(opfContent);
    final metadataElement = _firstElement(doc, 'metadata');
    final title = metadataElement == null
        ? null
        : _elementTexts(metadataElement, 'title').firstOrNull;
    final authors = metadataElement == null
        ? const <String>[]
        : _elementTexts(metadataElement, 'creator');
    final description = metadataElement == null
        ? null
        : _elementTexts(metadataElement, 'description').firstOrNull;

    String? coverId;
    if (metadataElement != null) {
      for (final element
          in metadataElement.descendants.whereType<XmlElement>()) {
        if (element.name.local == 'meta' &&
            element.getAttribute('name')?.toLowerCase() == 'cover') {
          coverId = element.getAttribute('content');
          break;
        }
      }
    }

    final manifest = <String, _ManifestItem>{};
    final manifestElement = _firstElement(doc, 'manifest');
    if (manifestElement != null) {
      for (final item in manifestElement.descendants.whereType<XmlElement>()) {
        if (item.name.local != 'item') continue;
        final id = item.getAttribute('id')?.trim() ?? '';
        final href = item.getAttribute('href')?.trim() ?? '';
        if (id.isEmpty || href.isEmpty) continue;
        manifest[id] = _ManifestItem(
          id: id,
          href: _decodeHref(href),
          path: _resolveArchivePath(opfPath, href),
          mediaType: item.getAttribute('media-type') ?? '',
          properties: item.getAttribute('properties') ?? '',
        );
      }
    }

    final spineItems = <_ManifestItem>[];
    final spineElement = _firstElement(doc, 'spine');
    final tocId = spineElement?.getAttribute('toc');
    if (spineElement != null) {
      for (final itemRef in spineElement.descendants.whereType<XmlElement>()) {
        if (itemRef.name.local != 'itemref') continue;
        final item = manifest[itemRef.getAttribute('idref')];
        if (item != null && item.isHtml) spineItems.add(item);
      }
    }

    final tocItem =
        manifest[tocId] ??
        manifest.values
            .where((item) => item.mediaType == 'application/x-dtbncx+xml')
            .firstOrNull;
    final navItem = manifest.values
        .where(
          (item) => item.properties
              .split(RegExp(r'\s+'))
              .map((value) => value.toLowerCase())
              .contains('nav'),
        )
        .firstOrNull;

    _ManifestItem? coverItem = coverId == null ? null : manifest[coverId];
    coverItem ??= manifest.values
        .where(
          (item) =>
              item.mediaType.startsWith('image/') &&
              ('${item.id} ${item.href}').toLowerCase().contains('cover'),
        )
        .firstOrNull;

    return _OpfMetadata(
      title: _nonEmpty(title),
      author: authors.where((value) => value.trim().isNotEmpty).join('；'),
      description: _nonEmpty(description),
      coverImagePath: coverItem?.path,
      spineItems: spineItems,
      tocItem: tocItem,
      navItem: navItem,
    );
  }

  List<_TocEntry> _parseTableOfContents(_EpubPackage package) {
    final navItem = package.metadata.navItem;
    if (navItem != null) {
      final entries = _parseNavDocument(package.archive, navItem);
      if (entries.isNotEmpty) return entries;
    }

    final tocItem = package.metadata.tocItem;
    if (tocItem != null) {
      final entries = _parseNcx(package.archive, tocItem);
      if (entries.isNotEmpty) return entries;
    }
    return [];
  }

  List<_TocEntry> _parseNcx(Archive archive, _ManifestItem tocItem) {
    final entry = archive.findFile(tocItem.path);
    if (entry == null) return [];

    try {
      final doc = XmlDocument.parse(_decodeText(_entryBytes(entry)));
      final navMap = _firstElement(doc, 'navMap');
      if (navMap == null) return [];
      final result = <_TocEntry>[];

      void walk(List<XmlElement> nodes, int depth, String? parentId) {
        for (final node in nodes) {
          final children = node.children
              .whereType<XmlElement>()
              .where((element) => element.name.local == 'navPoint')
              .toList();
          final contentElement = node.descendants
              .whereType<XmlElement>()
              .where((element) => element.name.local == 'content')
              .firstOrNull;
          final src = contentElement?.getAttribute('src')?.trim() ?? '';
          final title = node.descendants
              .whereType<XmlElement>()
              .where((element) => element.name.local == 'text')
              .map((element) => element.innerText.trim())
              .where((value) => value.isNotEmpty)
              .firstOrNull;

          var nextParentId = parentId;
          if (src.isNotEmpty) {
            final target = _resolveTarget(tocItem.path, src);
            final id = 'epub-toc-${result.length}';
            result.add(
              _TocEntry(
                id: id,
                title: _nonEmpty(title) ?? '无标题章节',
                path: target.path,
                fragmentId: target.fragmentId,
                isVolume: children.isNotEmpty,
                level: children.isNotEmpty ? depth : depth + 1,
                parentId: parentId,
              ),
            );
            nextParentId = id;
          }
          walk(children, depth + 1, nextParentId);
        }
      }

      final roots = navMap.children
          .whereType<XmlElement>()
          .where((element) => element.name.local == 'navPoint')
          .toList();
      walk(roots, 0, null);
      return _deduplicateToc(result);
    } catch (e) {
      LogHelper.warning('[EPUB] NCX 目录解析失败，回退 spine', error: e);
      return [];
    }
  }

  List<_TocEntry> _parseNavDocument(Archive archive, _ManifestItem navItem) {
    final entry = archive.findFile(navItem.path);
    if (entry == null) return [];

    try {
      final doc = html_parser.parse(_decodeText(_entryBytes(entry)));
      final navElements = doc.querySelectorAll('nav');
      if (navElements.isEmpty) return [];
      final nav = navElements.firstWhere((element) {
        final type =
            element.attributes['epub:type'] ?? element.attributes['type'] ?? '';
        return type.toLowerCase().split(RegExp(r'\s+')).contains('toc') ||
            element.id.toLowerCase() == 'toc';
      }, orElse: () => navElements.first);
      final rootList = nav.children
          .where((element) => element.localName?.toLowerCase() == 'ol')
          .firstOrNull;
      if (rootList == null) return [];

      final result = <_TocEntry>[];
      void walk(dom.Element list, int depth, String? parentId) {
        for (final item in list.children.where(
          (element) => element.localName?.toLowerCase() == 'li',
        )) {
          final directLabel = item.children
              .where(
                (element) =>
                    element.localName?.toLowerCase() == 'a' ||
                    element.localName?.toLowerCase() == 'span',
              )
              .firstOrNull;
          final nestedList = item.children
              .where((element) => element.localName?.toLowerCase() == 'ol')
              .firstOrNull;
          final href = directLabel?.attributes['href']?.trim() ?? '';
          var nextParentId = parentId;
          if (href.isNotEmpty) {
            final target = _resolveTarget(navItem.path, href);
            final id = 'epub-toc-${result.length}';
            result.add(
              _TocEntry(
                id: id,
                title: _nonEmpty(directLabel?.text) ?? '无标题章节',
                path: target.path,
                fragmentId: target.fragmentId,
                isVolume: nestedList != null,
                level: nestedList != null ? depth : depth + 1,
                parentId: parentId,
              ),
            );
            nextParentId = id;
          }
          if (nestedList != null) walk(nestedList, depth + 1, nextParentId);
        }
      }

      walk(rootList, 0, null);
      return _deduplicateToc(result);
    } catch (e) {
      LogHelper.warning('[EPUB] NAV 目录解析失败，回退 NCX/spine', error: e);
      return [];
    }
  }

  List<_TocEntry> _deduplicateToc(List<_TocEntry> entries) {
    final seen = <String>{};
    return entries.where((entry) {
      final key = '${entry.path}#${entry.fragmentId ?? ""}';
      return seen.add(key);
    }).toList();
  }

  List<_EpubChapter> _buildChaptersFromToc(
    _EpubPackage package,
    List<_TocEntry> entries,
    Map<String, _ExtractedImage> images,
    _EpubDocuments documents,
  ) {
    final chapters = <_EpubChapter>[];
    final spinePaths = package.metadata.spineItems
        .map((item) => item.path)
        .toList();
    final firstTocIndex = spinePaths.indexOf(entries.first.path);

    // 与源项目一致：保留正式目录之前的扉页、序言等可读内容。
    if (firstTocIndex > 0) {
      for (var i = 0; i < firstTocIndex; i++) {
        final path = spinePaths[i];
        final xhtml = _readArchiveText(package.archive, path);
        if (xhtml == null) continue;
        final content = _htmlToPlainText(
          xhtml,
          archive: package.archive,
          documentPath: path,
          images: images,
          documents: documents,
        );
        if (content.isEmpty) continue;
        chapters.add(
          _EpubChapter(
            title: _extractTitleFromXhtml(xhtml) ?? '--卷首--',
            content: content,
          ),
        );
      }
    }

    for (var i = 0; i < entries.length; i++) {
      final current = entries[i];
      final next = i + 1 < entries.length ? entries[i + 1] : null;
      var content = _extractTocContent(
        package.archive,
        spinePaths,
        current,
        next,
        images,
        documents,
      );
      chapters.add(
        _EpubChapter(
          title: current.title,
          content: content,
          isVolume: current.isVolume,
          level: current.level,
          parentId: current.parentId,
        ),
      );
    }
    return chapters;
  }

  String _extractTocContent(
    Archive archive,
    List<String> spinePaths,
    _TocEntry current,
    _TocEntry? next,
    Map<String, _ExtractedImage> images,
    _EpubDocuments documents,
  ) {
    final currentIndex = spinePaths.indexOf(current.path);
    final nextIndex = next == null ? -1 : spinePaths.indexOf(next.path);
    final parts = <String>[];

    void addRange(String path, String? startId, String? endId) {
      final xhtml = _readArchiveText(archive, path);
      if (xhtml == null) return;
      final text = _htmlRangeToPlainText(
        xhtml,
        startId,
        endId,
        archive: archive,
        documentPath: path,
        images: images,
        documents: documents,
      );
      if (text.isNotEmpty) parts.add(text);
    }

    if (currentIndex < 0) {
      addRange(
        current.path,
        current.fragmentId,
        next?.path == current.path ? next?.fragmentId : null,
      );
      return parts.join('\n\n');
    }

    if (next != null && nextIndex == currentIndex) {
      addRange(current.path, current.fragmentId, next.fragmentId);
      return parts.join('\n\n');
    }

    addRange(current.path, current.fragmentId, null);
    final endExclusive = nextIndex > currentIndex
        ? nextIndex
        : spinePaths.length;
    for (var i = currentIndex + 1; i < endExclusive; i++) {
      addRange(spinePaths[i], null, null);
    }
    if (next != null &&
        nextIndex > currentIndex &&
        next.fragmentId != null &&
        next.fragmentId!.isNotEmpty) {
      addRange(next.path, null, next.fragmentId);
    }
    return parts.join('\n\n');
  }

  List<_EpubChapter> _buildChaptersFromSpine(
    _EpubPackage package,
    Map<String, _ExtractedImage> images,
    _EpubDocuments documents,
  ) {
    final chapters = <_EpubChapter>[];
    for (final item in package.metadata.spineItems) {
      final xhtml = _readArchiveText(package.archive, item.path);
      if (xhtml == null) {
        LogHelper.warning('[EPUB] 章节文件未找到: ${item.path}');
        continue;
      }
      final content = _htmlToPlainText(
        xhtml,
        archive: package.archive,
        documentPath: item.path,
        images: images,
        documents: documents,
      );
      if (content.isEmpty) continue;
      final title = _extractTitleFromXhtml(xhtml) ?? '第${chapters.length + 1}章';
      chapters.add(_EpubChapter(title: title, content: content));
    }
    return chapters;
  }

  String _htmlRangeToPlainText(
    String xhtml,
    String? startFragmentId,
    String? endFragmentId, {
    required Archive archive,
    required String documentPath,
    required Map<String, _ExtractedImage> images,
    required _EpubDocuments documents,
  }) {
    final context = documents.contextFor(documentPath, xhtml);
    final range = context.range(startId: startFragmentId, endId: endFragmentId);
    return _htmlToPlainText(
      xhtml,
      archive: archive,
      documentPath: documentPath,
      images: images,
      documents: documents,
      range: range,
    );
  }

  dom.Document _cleanHtmlDocument(String xhtml) {
    final doc = html_parser.parse(xhtml);
    doc
        .querySelectorAll('script, style, noscript, template')
        .forEach((element) => element.remove());
    doc
        .querySelectorAll('[hidden], [style]')
        .where((element) {
          if (element.attributes.containsKey('hidden')) return true;
          final style = element.attributes['style']?.toLowerCase() ?? '';
          return RegExp(r'display\s*:\s*none').hasMatch(style);
        })
        .toList()
        .forEach((element) => element.remove());
    doc.querySelectorAll('rp').forEach((element) => element.remove());
    return doc;
  }

  String _htmlToPlainText(
    String xhtml, {
    required Archive archive,
    required String documentPath,
    required Map<String, _ExtractedImage> images,
    required _EpubDocuments documents,
    EpubDocumentRange? range,
  }) {
    try {
      final context = documents.contextFor(documentPath, xhtml);
      final documentStyles = documents.stylesFor(context);
      final activeRange = range ?? context.range();
      final doc = context.document;
      final listItems = <dom.Element, EpubListItem>{};
      final listNodes = doc.querySelectorAll('ul, ol');
      final itemNodes = doc.querySelectorAll('li');
      String ownText(dom.Node node) => node.nodes
          .map(
            (child) =>
                child is dom.Element &&
                    (child.localName == 'ul' || child.localName == 'ol')
                ? ''
                : child is dom.Text
                ? child.text
                : ownText(child),
          )
          .join();
      for (final list in listNodes) {
        final parents = <dom.Element>[list];
        for (var p = list.parent; p != null; p = p.parent) {
          if (p.localName == 'ul' || p.localName == 'ol') parents.insert(0, p);
        }
        var ordinal = int.tryParse(list.attributes['start'] ?? '') ?? 1;
        for (final item in list.children.where((e) => e.localName == 'li')) {
          if (list.localName == 'ol') {
            ordinal = int.tryParse(item.attributes['value'] ?? '') ?? ordinal;
          }
          listItems[item] = EpubListItem(
            id: '$documentPath#li${itemNodes.indexOf(item)}',
            groups: parents
                .map((p) => '$documentPath#list${listNodes.indexOf(p)}')
                .toList(),
            type: documentStyles.computedStyleFor(item).listStyleType,
            ordinal: ordinal++,
            manual: EpubListItem.hasWrittenLabel(ownText(item)),
          );
        }
      }
      final blocks = <String>[];
      final buffer = StringBuffer();
      var bufferAlignment = 'left';
      EpubHeading? activeHeading;
      EpubParagraphStyle? activeParagraph;
      EpubListItem? activeList;
      var paragraphFirst = true;
      final inlineImages = <dom.Element>{};

      // Eligibility only, not another CSS cascade: unsupported image flow must
      // retain the block fallback. Be conservative for documents/books using
      // float or vertical alignment that the existing resolver cannot retain.
      bool hasUnsupportedImageFlow(String css) {
        final clean = css.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
        for (final m in RegExp(
          r'(?:^|[;{])\s*(float|vertical-align)\s*:\s*([^;}]+)',
          caseSensitive: false,
        ).allMatches(clean)) {
          final value = m[2]!.toLowerCase().replaceAll('!important', '').trim();
          if (m[1]!.toLowerCase() == 'float') {
            if (value != 'none') return true;
          } else if (!const {
                'baseline',
                'super',
                'sub',
                'inherit',
                'initial',
                'unset',
              }.contains(value) &&
              EpubBaselineShift.parse(
                    value,
                    const EpubHeadingLength(em: 1),
                    const EpubHeadingLength(em: 1),
                  ) ==
                  null) {
            return true;
          }
        }
        return false;
      }

      final conservativeImageFallback =
          archive.files.any(
            (file) =>
                file.isFile &&
                documentStyles.loadedSources.contains(
                  _normalizeArchivePath(file.name),
                ) &&
                file.name.toLowerCase().endsWith('.css') &&
                hasUnsupportedImageFlow(
                  utf8.decode(file.content as List<int>, allowMalformed: true),
                ),
          ) ||
          doc
              .querySelectorAll('style, [style]')
              .any(
                (element) => hasUnsupportedImageFlow(
                  element.localName == 'style'
                      ? element.text
                      : element.attributes['style']!,
                ),
              );

      // Find visible text in the same inline flow, stopping at computed block
      // boundaries, explicit line breaks and other images. Size is irrelevant.
      bool hasInlineText(dom.Element image, bool before) {
        int inspect(dom.Node node) {
          if (!activeRange.intersects(node)) return 0;
          if (node is dom.Text) return node.text.trim().isEmpty ? 0 : 1;
          if (node is! dom.Element) return 0;
          final s = documentStyles.computedStyleFor(node);
          if (s.isHidden) return 0;
          if (s.isBlock ||
              const {'br', 'img', 'image'}.contains(node.localName)) {
            return -1;
          }
          for (final child in before ? node.nodes.reversed : node.nodes) {
            final result = inspect(child);
            if (result != 0) return result;
          }
          return 0;
        }

        dom.Node current = image;
        while (current.parentNode != null) {
          final parent = current.parentNode!;
          final siblings = parent.nodes;
          final index = siblings.indexOf(current);
          for (
            var i = index + (before ? -1 : 1);
            i >= 0 && i < siblings.length;
            i += before ? -1 : 1
          ) {
            final result = inspect(siblings[i]);
            if (result != 0) return result > 0;
          }
          if (parent is dom.Element &&
              documentStyles.computedStyleFor(parent).isBlock) {
            break;
          }
          current = parent;
        }
        return false;
      }

      EpubListItem? takeList(String text) {
        if (EpubContentMarker.stripForDisplay(text).trim().isEmpty) return null;
        final item = activeList;
        activeList = item?.continuation();
        return item;
      }

      String normalize(String value) {
        var result = HtmlUnescape().convert(value);
        result = result.replaceAll(RegExp(r'[ \t\u00a0]+'), ' ');
        result = result.replaceAll(RegExp(r' *\n *'), '\n');
        return activeHeading == null
            ? result.trim()
            : result.replaceAll(
                RegExp(r'^[ \t\r\n\u00a0]+|[ \t\r\n\u00a0]+$'),
                '',
              );
      }

      void flushBlock() {
        final text = normalize(buffer.toString());
        if (text.isNotEmpty) {
          final visible = EpubContentMarker.stripForDisplay(text).trim();
          final parts = activeHeading == null ? text.split('\n') : [text];
          for (final part in parts) {
            final item = takeList(part);
            blocks.add(
              EpubParagraphMarker.encode(
                bufferAlignment,
                part,
                heading: visible.isEmpty ? null : activeHeading,
                paragraph:
                    item == null &&
                        (activeHeading != null || activeParagraph == null)
                    ? null
                    : EpubParagraphStyle(
                        left:
                            activeParagraph?.left ??
                            const EpubParagraphLength(),
                        right:
                            activeParagraph?.right ??
                            const EpubParagraphLength(),
                        indent: activeParagraph?.indent,
                        lineHeight: activeParagraph?.lineHeight,
                        first: paragraphFirst,
                        listItem: item,
                      ),
              ),
            );
            if (EpubContentMarker.stripForDisplay(part).trim().isNotEmpty) {
              paragraphFirst = false;
            }
          }
        }
        buffer.clear();
        bufferAlignment = 'left';
      }

      void appendText(
        String text,
        String alignment, [
        EpubHeadingTypography? typography,
        EpubEmphasis? emphasis,
        EpubScript? script,
      ]) {
        if (buffer.isEmpty) bufferAlignment = alignment;
        final body = emphasis == null
            ? text
            : EpubEmphasisMarker.encode(emphasis, text);
        buffer.write(
          activeHeading != null && typography != null
              ? EpubHeadingRunMarker.encode(
                  typography,
                  text.replaceAll(RegExp(r'\s+'), ' '),
                )
              : script != null
              ? EpubScriptMarker.encode(script, body)
              : body,
        );
      }

      void walkNode(
        dom.Node node, [
        String inheritedAlignment = 'left',
        bool superscript = false,
        bool footnote = false,
      ]) {
        if (!activeRange.intersects(node)) return;
        if (node is dom.Element) {
          final tag = node.localName?.toLowerCase() ?? '';
          final titleMatch = RegExp(r'^h([1-6])$').firstMatch(tag);
          final style = documentStyles.computedStyleFor(node);
          if (const {
                'script',
                'style',
                'noscript',
                'template',
                'rp',
              }.contains(tag) ||
              node.attributes.containsKey('hidden') ||
              (style.isHidden &&
                  (activeHeading != null || titleMatch != null)) ||
              RegExp(
                r'display\s*:\s*none',
              ).hasMatch(node.attributes['style']?.toLowerCase() ?? '')) {
            return;
          }
          if (tag == 'img' || tag == 'image') {
            if (superscript) {
              // 很多中文 EPUB 使用 <a class="footnote"><img
              // src="note.png"></a> 表示行内脚注。把这种小图当成整行图片
              // 会拆断段落且丢失点击目标；阅读器统一显示为可点击“注”号。
              final alt = node.attributes['alt']?.trim() ?? '';
              appendText(alt.isEmpty ? '注' : alt, inheritedAlignment);
              return;
            }
            final source =
                node.attributes['src'] ??
                node.attributes['xlink:href'] ??
                node.attributes['href'];
            if (source != null && source.trim().isNotEmpty) {
              final archivePath = _resolveArchivePath(documentPath, source);
              final image = images[archivePath];
              if (image != null) {
                final imageAnchor =
                    node.attributes['id'] ?? node.attributes['name'];
                final anchorMarker =
                    activeRange.includes(node) &&
                        imageAnchor != null &&
                        imageAnchor.trim().isNotEmpty
                    ? EpubAnchorMarker.encode(
                        imageAnchor.trim(),
                        documentPath: documentPath,
                      )
                    : '';
                if (tag == 'img' &&
                    activeHeading == null &&
                    !conservativeImageFallback &&
                    !style.isBlock &&
                    !style.isHidden &&
                    style.script == null &&
                    style.verticalAlign == 'baseline' &&
                    style.marginLeft.isZero &&
                    style.marginRight.isZero &&
                    EpubParagraphLength.fromHeading(
                      style.headingMarginTop,
                    ).isZero &&
                    EpubParagraphLength.fromHeading(
                      style.headingMarginBottom,
                    ).isZero &&
                    (hasInlineText(node, true) || hasInlineText(node, false))) {
                  final siblings = node.parentNode!.nodes;
                  final at = siblings.indexOf(node);
                  // Source indentation adjacent to an inline image is not a
                  // paragraph break. Trim only this text node's newline suffix;
                  // never consume a preceding <br> or another block boundary.
                  if (at > 0 && siblings[at - 1] is dom.Text) {
                    final previous = (siblings[at - 1] as dom.Text).text;
                    final whitespace = RegExp(
                      r'[ \t\r\n]+$',
                    ).firstMatch(previous)?[0];
                    if (whitespace != null &&
                        whitespace.contains('\n') &&
                        buffer.toString().endsWith(whitespace)) {
                      final text = buffer.toString();
                      buffer.clear();
                      buffer.write(
                        text.substring(0, text.length - whitespace.length),
                      );
                    }
                  }
                  inlineImages.add(node);
                  appendText(
                    '$anchorMarker${EpubImageMarker.encodeInline(EpubImageMarker(path: image.path, width: image.width, height: image.height, style: style.image))}',
                    inheritedAlignment,
                  );
                  return;
                }
                flushBlock();
                final marker = EpubImageMarker.encode(
                  path: image.path,
                  width: image.width,
                  height: image.height,
                  style: style.image,
                );
                final left =
                    activeParagraph?.left ?? const EpubParagraphLength();
                final right =
                    activeParagraph?.right ?? const EpubParagraphLength();
                final imageParagraph = EpubParagraphStyle(
                  listItem: takeList(marker),
                  left: left + style.marginLeft.within(left, right),
                  right: right + style.marginRight.within(left, right),
                  before: [
                    if (style.hasMarginTop)
                      EpubParagraphLength.fromHeading(
                        style.headingMarginTop,
                      ).within(left, right),
                  ],
                  after: [
                    if (style.hasMarginBottom)
                      EpubParagraphLength.fromHeading(
                        style.headingMarginBottom,
                      ).within(left, right),
                  ],
                );
                blocks.add(
                  EpubParagraphMarker.encode(
                    style.isBlock ? style.markerAlignment : inheritedAlignment,
                    '$anchorMarker$marker',
                    heading: activeHeading,
                    paragraph: imageParagraph,
                  ),
                );
              }
            }
            return;
          }
          // text-align belongs to the containing block, not its first span.
          final alignment = style.isBlock || tag == 'body'
              ? style.markerAlignment
              : inheritedAlignment;
          final isSuperscript =
              superscript || tag == 'sup' || _isEpubNoteref(node);
          if (tag == 'br') {
            // Preserve a forced line break inside one logical heading. Source
            // XHTML whitespace is collapsed separately in heading text runs.
            appendText(activeHeading == null ? '\n' : '\u2028', alignment);
            return;
          }
          final anchorId = node.attributes['id'] ?? node.attributes['name'];
          final previousHeading = activeHeading;
          if (style.isBlock || titleMatch != null) {
            flushBlock();
          }
          final previousList = activeList;
          if (tag == 'li' && listItems.containsKey(node)) {
            activeList = listItems[node];
            // A chapter beginning inside an existing item is a continuation.
            if (!activeRange.includes(node)) {
              dom.Node? firstVisible(dom.Node n) {
                if (n is dom.Text && n.text.trim().isNotEmpty) return n;
                if (n is dom.Element && n.localName == 'img') return n;
                for (final child in n.nodes) {
                  final found = firstVisible(child);
                  if (found != null) return found;
                }
                return null;
              }

              final first = firstVisible(node);
              if (first == null || !activeRange.includes(first)) {
                activeList = activeList!.continuation();
              }
            }
          }
          final previousParagraph = activeParagraph;
          final previousFirst = paragraphFirst;
          final parentLeft =
              previousParagraph?.left ?? const EpubParagraphLength();
          final parentRight =
              previousParagraph?.right ?? const EpubParagraphLength();
          if (style.isBlock && activeHeading == null && titleMatch == null) {
            activeParagraph = EpubParagraphStyle(
              left:
                  parentLeft + style.marginLeft.within(parentLeft, parentRight),
              right:
                  parentRight +
                  style.marginRight.within(parentLeft, parentRight),
              indent: style.textIndent?.within(parentLeft, parentRight),
              lineHeight: !style.hasAuthorLineHeight
                  ? null
                  : EpubParagraphLength.fromHeading(
                      style.headingTypography.lineHeight ??
                          style.headingTypography.fontSize.scaled(
                            style.headingTypography.lineHeightFactor,
                          ),
                    ),
            );
            paragraphFirst = true;
          }
          final titleStart = blocks.length;
          void finishParagraph() {
            if (style.isBlock &&
                titleMatch == null &&
                previousHeading == null) {
              // A container's margins belong only to its outer boundaries.
              // Retain individual margins so adjacent/parent-child positive
              // margins collapse at the final containing width.
              final visibleBlocks = <int>[
                for (var i = titleStart; i < blocks.length; i++)
                  if (EpubContentMarker.stripForDisplay(
                    blocks[i],
                  ).trim().isNotEmpty)
                    i,
              ];
              if (visibleBlocks.isNotEmpty) {
                for (final index in {visibleBlocks.first, visibleBlocks.last}) {
                  final block = EpubParagraphMarker.tryParse(blocks[index]);
                  if (block == null || block.heading != null) {
                    continue;
                  }
                  final updated =
                      (block.paragraph ?? const EpubParagraphStyle())
                          .withMargins(
                            top:
                                index == visibleBlocks.first &&
                                    style.hasMarginTop
                                ? EpubParagraphLength.fromHeading(
                                    style.headingMarginTop,
                                  ).within(parentLeft, parentRight)
                                : null,
                            bottom:
                                index == visibleBlocks.last &&
                                    style.hasMarginBottom
                                ? EpubParagraphLength.fromHeading(
                                    style.headingMarginBottom,
                                  ).within(parentLeft, parentRight)
                                : null,
                          );
                  blocks[index] = EpubParagraphMarker.encode(
                    block.alignment,
                    block.text,
                    paragraph: updated,
                  );
                }
              }
              activeParagraph = previousParagraph;
              paragraphFirst = previousFirst;
            }
          }

          if (titleMatch != null) {
            activeHeading = EpubHeading(
              level: int.parse(titleMatch[1]!),
              attributes: node.attributes.map(
                (k, v) => MapEntry(k.toString(), v),
              ),
              document: documentPath,
              typography: style.headingTypography,
              marginTop: style.headingMarginTop,
              marginBottom: style.headingMarginBottom,
            );
          } else if (activeHeading != null && style.isBlock) {
            activeHeading = activeHeading!.forChildBlock(
              style.headingTypography,
            );
          }
          // EPUB 的脚注目标经常写成 <a id="fn1"></a> 或把 id 放在
          // span 等行内元素上。旧实现只记录块级元素的 id，点击这类脚注时
          // 会出现“未找到内部链接锚点”。锚点本身不参与显示，因此可安全地
          // 插入当前文本流，并在分页前剥离。
          if (activeRange.includes(node) &&
              anchorId != null &&
              anchorId.trim().isNotEmpty) {
            appendText(
              EpubAnchorMarker.encode(
                anchorId.trim(),
                documentPath: documentPath,
              ),
              alignment,
            );
          }
          if (tag == 'a') {
            final target = _resolveInternalLinkTarget(
              documentPath,
              node.attributes['href'],
              archive,
            );
            if (target != null) {
              final bubble = isSuperscript || _hasOnlySuperscriptContent(node);
              appendText(
                EpubLinkMarker.encodeOpen(target, superscript: bubble),
                alignment,
              );
              for (final child in node.nodes) {
                walkNode(child, alignment, isSuperscript || bubble, bubble);
              }
              appendText(EpubLinkMarker.close, alignment);
              if (style.isBlock) flushBlock();
              finishParagraph();
              activeHeading = previousHeading;
              return;
            }
          }
          for (final child in node.nodes) {
            walkNode(child, alignment, isSuperscript, footnote);
          }
          if (style.isBlock || titleMatch != null) flushBlock();
          finishParagraph();
          if (titleMatch != null) {
            final fragments = <int>[];
            for (var i = titleStart; i < blocks.length; i++) {
              if (EpubParagraphMarker.tryParse(blocks[i])?.heading != null) {
                fragments.add(i);
              }
            }
            for (final i in fragments) {
              final block = EpubParagraphMarker.tryParse(blocks[i])!;
              blocks[i] = EpubParagraphMarker.encode(
                block.alignment,
                block.text,
                heading: block.heading!.fragment(
                  first: i == fragments.first,
                  last: i == fragments.last,
                ),
                paragraph: block.paragraph,
              );
            }
          }
          activeHeading = previousHeading;
          if (tag == 'li') activeList = previousList;
        } else if (node is dom.Text && node.text.isNotEmpty) {
          var text = node.text;
          final siblings = node.parentNode!.nodes;
          final at = siblings.indexOf(node);
          if (at > 0 && inlineImages.contains(siblings[at - 1])) {
            final whitespace = RegExp(r'^[ \t\r\n]+').firstMatch(text)?[0];
            if (whitespace != null && whitespace.contains('\n')) {
              text = text.substring(whitespace.length);
            }
          }
          appendText(
            text,
            inheritedAlignment,
            node.parent == null
                ? null
                : documentStyles
                      .computedStyleFor(node.parent!)
                      .headingTypography,
            node.parent == null
                ? null
                : documentStyles.computedStyleFor(node.parent!).emphasis,
            footnote || activeHeading != null || node.parent == null
                ? null
                : documentStyles.computedStyleFor(node.parent!).script,
          );
        }
      }

      final body = doc.body;
      if (body != null) walkNode(body);
      for (final message in documentStyles.diagnostics) {
        LogHelper.debug('[EPUB CSS] $message');
      }
      flushBlock();
      return blocks.join('\n');
    } catch (e) {
      LogHelper.error('[EPUB] HTML 转文本失败', error: e);
      return '';
    }
  }

  String? _extractTitleFromXhtml(String xhtml) {
    try {
      final doc = _cleanHtmlDocument(xhtml);
      for (final tag in ['h1', 'h2', 'h3', 'title']) {
        final text = doc.querySelector(tag)?.text.trim();
        if (text != null && text.isNotEmpty) return text;
      }
    } catch (_) {}
    return null;
  }

  // The inverse nesting <a><sup>n</sup></a> is also a footnote. A mixed
  // link (text + a superscript exponent) must keep its per-character styles.
  bool _hasOnlySuperscriptContent(dom.Element element) {
    var seen = false;
    bool visit(dom.Node node, bool raised) {
      if (node is dom.Text) {
        if (node.text.trim().isEmpty) return true;
        seen = true;
        return raised;
      }
      if (node is! dom.Element) return true;
      final sup = raised || node.localName == 'sup';
      if (node.localName == 'img' || node.localName == 'image') {
        seen = true;
        return sup;
      }
      return node.nodes.every((child) => visit(child, sup));
    }

    return visit(element, false) && seen;
  }

  bool _isEpubNoteref(dom.Element element) {
    final type =
        (element.attributes['epub:type'] ??
                element.attributes['type'] ??
                element.attributes['role'] ??
                '')
            .toLowerCase();
    final classes = element.classes.map((value) => value.toLowerCase());
    final tag = element.localName?.toLowerCase();
    final href = element.attributes['href']?.trim() ?? '';
    final isFootnoteAnchor =
        tag == 'a' &&
        href.isNotEmpty &&
        classes.any(
          (value) =>
              value == 'footnote' ||
              value == 'foot-note' ||
              value == 'note-ref' ||
              value == 'note-link',
        );
    return type.split(RegExp(r'\s+')).contains('noteref') ||
        type.contains('doc-noteref') ||
        isFootnoteAnchor ||
        classes.any(
          (value) =>
              value == 'noteref' ||
              value.contains('footnote') && value.contains('ref'),
        );
  }

  String? _resolveInternalLinkTarget(
    String basePath,
    String? href,
    Archive archive,
  ) {
    if (href == null || href.trim().isEmpty) return null;
    final decoded = _decodeHref(href.trim());
    if (decoded.contains('://') || decoded.startsWith('mailto:')) return null;
    final target = _resolveTarget(basePath, decoded);
    final fragment = target.fragmentId;
    if (fragment == null || fragment.isEmpty) return null;
    var path = target.path;
    // 实际 EPUB 存在正文 href 写 .html、包内却只有同名 .xhtml 的情况。
    // 只在原文件缺失时兼容同目录的确切文件，不合并两种扩展名的锚点。
    if (path.endsWith('.html') && archive.findFile(path) == null) {
      final xhtmlPath = '${path.substring(0, path.length - 5)}.xhtml';
      if (archive.findFile(xhtmlPath)?.isFile == true) path = xhtmlPath;
    }
    return '$path#$fragment';
  }

  Future<Map<String, _ExtractedImage>> _extractImages(
    Archive archive,
    String bookUrl,
  ) async {
    final assetDir = Directory(PathUtils.getEpubAssetDir(bookUrl));
    if (await assetDir.exists()) {
      await assetDir.delete(recursive: true);
    }
    final result = <String, _ExtractedImage>{};
    const imageExtensions = {'.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp'};

    for (final entry in archive.files) {
      if (!entry.isFile) continue;
      final archivePath = _normalizeArchivePath(entry.name);
      if (archivePath.startsWith('../') ||
          !imageExtensions.contains(
            p.posix.extension(archivePath).toLowerCase(),
          )) {
        continue;
      }
      try {
        final bytes = _entryBytes(entry);
        final size = _readImageSize(bytes) ?? const _ImageSize(1200, 800);
        final localPath = p.joinAll([
          assetDir.path,
          ...archivePath.split('/').where((part) => part.isNotEmpty),
        ]);
        final output = File(localPath);
        await output.parent.create(recursive: true);
        await output.writeAsBytes(bytes, flush: true);
        result[archivePath] = _ExtractedImage(
          path: output.path,
          width: size.width,
          height: size.height,
        );
      } catch (e) {
        LogHelper.warning('[EPUB] 图片资源提取失败: $archivePath', error: e);
      }
    }
    return result;
  }

  _ImageSize? _readImageSize(List<int> bytes) {
    if (bytes.length >= 24 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4e &&
        bytes[3] == 0x47) {
      return _ImageSize(_readUint32(bytes, 16), _readUint32(bytes, 20));
    }
    if (bytes.length >= 10 &&
        (ascii.decode(bytes.sublist(0, 6), allowInvalid: true) == 'GIF87a' ||
            ascii.decode(bytes.sublist(0, 6), allowInvalid: true) ==
                'GIF89a')) {
      return _ImageSize(bytes[6] | (bytes[7] << 8), bytes[8] | (bytes[9] << 8));
    }
    if (bytes.length >= 4 && bytes[0] == 0xff && bytes[1] == 0xd8) {
      var offset = 2;
      while (offset + 8 < bytes.length) {
        if (bytes[offset] != 0xff) {
          offset++;
          continue;
        }
        final marker = bytes[offset + 1];
        if (marker == 0xd8 || marker == 0xd9) {
          offset += 2;
          continue;
        }
        final length = (bytes[offset + 2] << 8) | bytes[offset + 3];
        if (length < 2 || offset + length + 2 > bytes.length) break;
        const startOfFrameMarkers = {
          0xc0,
          0xc1,
          0xc2,
          0xc3,
          0xc5,
          0xc6,
          0xc7,
          0xc9,
          0xca,
          0xcb,
          0xcd,
          0xce,
          0xcf,
        };
        if (startOfFrameMarkers.contains(marker)) {
          final height = (bytes[offset + 5] << 8) | bytes[offset + 6];
          final width = (bytes[offset + 7] << 8) | bytes[offset + 8];
          if (width > 0 && height > 0) return _ImageSize(width, height);
        }
        offset += length + 2;
      }
    }
    return null;
  }

  int _readUint32(List<int> bytes, int offset) =>
      (bytes[offset] << 24) |
      (bytes[offset + 1] << 16) |
      (bytes[offset + 2] << 8) |
      bytes[offset + 3];

  String? _readArchiveText(Archive archive, String path) {
    final entry = archive.findFile(path);
    if (entry == null) return null;
    return _decodeText(_entryBytes(entry));
  }

  List<int> _entryBytes(ArchiveFile entry) {
    // 用 readBytes() 而不是 content：archive 4.x 的 `content` 在解压失败时
    // 静默返回 Uint8List(0)（archive_file.dart 里 `readBytes() ?? _emptyData`），
    // 读不出来和真的空文件就分不开了，坏章节会渲染成空白而不是报错。
    // readBytes() 仍然返回可空，保留了这个区分。
    final bytes = entry.readBytes();
    if (bytes == null) {
      throw FormatException('EPUB 条目无法读取: ${entry.name}');
    }
    return bytes;
  }

  String _decodeText(List<int> bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xef &&
        bytes[1] == 0xbb &&
        bytes[2] == 0xbf) {
      return utf8.decode(bytes.sublist(3), allowMalformed: true);
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  XmlElement? _firstElement(XmlNode node, String localName) => node.descendants
      .whereType<XmlElement>()
      .where((element) => element.name.local == localName)
      .firstOrNull;

  List<String> _elementTexts(XmlElement parent, String localName) => parent
      .descendants
      .whereType<XmlElement>()
      .where((element) => element.name.local == localName)
      .map((element) => element.innerText.trim())
      .where((value) => value.isNotEmpty)
      .toList();

  _ArchiveTarget _resolveTarget(String basePath, String href) {
    final decoded = _decodeHref(href);
    final hashIndex = decoded.indexOf('#');
    final pathPart = hashIndex >= 0 ? decoded.substring(0, hashIndex) : decoded;
    final fragment = hashIndex >= 0 ? decoded.substring(hashIndex + 1) : null;
    return _ArchiveTarget(
      path: pathPart.isEmpty
          ? basePath
          : _resolveArchivePath(basePath, pathPart),
      fragmentId: _nonEmpty(fragment),
    );
  }

  String _resolveArchivePath(String basePath, String href) {
    final cleanHref = _decodeHref(href).split('?').first.split('#').first;
    if (cleanHref.startsWith('/')) {
      return _normalizeArchivePath(cleanHref.substring(1));
    }
    final baseDir = p.posix.dirname(basePath);
    return _normalizeArchivePath(p.posix.join(baseDir, cleanHref));
  }

  String _normalizeArchivePath(String path) {
    var normalized = p.posix.normalize(path.replaceAll('\\', '/'));
    while (normalized.startsWith('./')) {
      normalized = normalized.substring(2);
    }
    return normalized;
  }

  String _decodeHref(String href) {
    try {
      return Uri.decodeComponent(href);
    } catch (_) {
      return href;
    }
  }

  static String? _nonEmpty(String? value) {
    final normalized = value?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  String _basenameWithoutExt(String path) => p.basenameWithoutExtension(path);
}

class _EpubPackage {
  final Archive archive;
  final _OpfMetadata metadata;

  const _EpubPackage({required this.archive, required this.metadata});
}

/// Per-parse document cache: ranges of one XHTML share its original tree and
/// resolver; neither is reused for another XHTML or another book.
class _EpubDocuments {
  final Archive archive;
  late final EpubResourceIndex _resourceIndex = EpubResourceIndex(archive);
  final Map<String, EpubDocumentContext> _contexts = {};
  final Map<String, EpubStyleResolver> _styles = {};
  _EpubDocuments(this.archive);

  EpubDocumentContext contextFor(String path, String xhtml) =>
      _contexts.putIfAbsent(path, () => EpubDocumentContext(path, xhtml));

  EpubStyleResolver stylesFor(EpubDocumentContext context) =>
      _styles.putIfAbsent(
        context.path,
        () =>
            EpubStyleResolver(context, archive, resourceIndex: _resourceIndex),
      );
}

class _EpubChapter {
  final String title;
  final String content;
  final bool isVolume;
  final int level;
  final String? parentId;

  const _EpubChapter({
    required this.title,
    required this.content,
    this.isVolume = false,
    this.level = 1,
    this.parentId,
  });
}

class _TocEntry {
  final String id;
  final String title;
  final String path;
  final String? fragmentId;
  final bool isVolume;
  final int level;
  final String? parentId;

  const _TocEntry({
    required this.id,
    required this.title,
    required this.path,
    this.fragmentId,
    this.isVolume = false,
    this.level = 1,
    this.parentId,
  });
}

class _ArchiveTarget {
  final String path;
  final String? fragmentId;

  const _ArchiveTarget({required this.path, this.fragmentId});
}

class _ExtractedImage {
  final String path;
  final int width;
  final int height;

  const _ExtractedImage({
    required this.path,
    required this.width,
    required this.height,
  });
}

class _ImageSize {
  final int width;
  final int height;

  const _ImageSize(this.width, this.height);
}

class _ManifestItem {
  final String id;
  final String href;
  final String path;
  final String mediaType;
  final String properties;

  const _ManifestItem({
    required this.id,
    required this.href,
    required this.path,
    required this.mediaType,
    required this.properties,
  });

  bool get isHtml => mediaType.contains('html') || mediaType.contains('xml');
}

class _OpfMetadata {
  final String? title;
  final String? author;
  final String? description;
  final String? coverImagePath;
  final List<_ManifestItem> spineItems;
  final _ManifestItem? tocItem;
  final _ManifestItem? navItem;

  const _OpfMetadata({
    this.title,
    this.author,
    this.description,
    this.coverImagePath,
    required this.spineItems,
    this.tocItem,
    this.navItem,
  });
}
