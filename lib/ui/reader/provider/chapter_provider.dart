import 'package:flutter/painting.dart';
import '../../../config/app_constants.dart';
import '../page_entities/text_page.dart';
import '../page_entities/text_line.dart';
import '../page_entities/text_char.dart';
import '../page_entities/text_paragraph.dart';
import '../page_entities/read_config.dart';
import '../../../utils/logger.dart';
import '../../../utils/text_sanitizer.dart';
import '../../../model/local_book/epub_content_marker.dart';

class StyledSegment {
  final String text;
  final bool isBold;
  final bool isItalic;
  final String? linkTarget;
  final bool isSuperscript;
  final EpubHeadingTypography? headingTypography;
  final EpubEmphasis? emphasis;
  final EpubScript? script;
  final EpubImageMarker? inlineImage;
  const StyledSegment({
    required this.text,
    this.isBold = false,
    this.isItalic = false,
    this.linkTarget,
    this.isSuperscript = false,
    this.headingTypography,
    this.emphasis,
    this.script,
    this.inlineImage,
  });
}

/// 返回阅读器实际用于分页的可见文本。
///
/// 搜索偏移必须和分页偏移来自同一份文本。EPUB 正文可能包含链接、锚点
/// 以及样式标记，这些标记在绘制前不会占用可见字符位置，因此搜索也不能
/// 直接基于带标记的缓存正文计算偏移。
String displayTextForSearch(String content) {
  final segments = _removeAnchorMarkers(parseStyledContent(content));
  return segments
      .map((segment) => segment.inlineImage == null ? segment.text : '\u2060')
      .join()
      .split('\n')
      .map((line) {
        if (EpubImageMarker.tryParse(line) != null) {
          return List.filled(line.length, '\u2060').join();
        }
        final marker = EpubParagraphMarker.tryParse(line);
        if (marker?.heading == null && marker?.paragraph == null) return line;
        // Retain pagination offsets while excluding heading metadata from matches.
        final hidden = List.filled(
          line.length - marker!.text.length,
          '\u2060',
        ).join();
        return '$hidden${marker.text}';
      })
      .join('\n');
}

List<StyledSegment> _removeAnchorMarkers(List<StyledSegment> segments) {
  final result = <StyledSegment>[];
  for (final segment in segments) {
    var start = 0;
    while (start < segment.text.length) {
      final markerStart = segment.text.indexOf('[[LEGADO_EPUB_ANCHOR|', start);
      if (markerStart < 0) {
        final tail = segment.text.substring(start);
        if (tail.isNotEmpty) {
          result.add(_copySegmentWithText(segment, tail));
        }
        break;
      }
      final markerText = segment.text.substring(markerStart);
      final markerLength = EpubAnchorMarker.prefixLength(markerText);
      if (markerLength == 0) {
        result.add(
          _copySegmentWithText(segment, segment.text.substring(start)),
        );
        break;
      }
      if (markerStart > start) {
        result.add(
          _copySegmentWithText(
            segment,
            segment.text.substring(start, markerStart),
          ),
        );
      }
      start = markerStart + markerLength;
    }
  }
  return result;
}

StyledSegment _copySegmentWithText(StyledSegment segment, String text) {
  return StyledSegment(
    text: text,
    isBold: segment.isBold,
    isItalic: segment.isItalic,
    linkTarget: segment.linkTarget,
    isSuperscript: segment.isSuperscript,
    headingTypography: segment.headingTypography,
    emphasis: segment.emphasis,
    script: segment.script,
    inlineImage: segment.inlineImage,
  );
}

/// 将包含格式标记的文本解析为样式段列表
/// 支持：**粗体** *斜体* <b></b> <i></i> <strong></strong> <em></em>
List<StyledSegment> parseStyledContent(
  String content, {
  bool headingRunsOnly = false,
}) {
  final segments = <StyledSegment>[];
  final buf = StringBuffer();
  int i = 0;

  void flush() {
    if (buf.isNotEmpty) {
      segments.add(StyledSegment(text: buf.toString()));
      buf.clear();
    }
  }

  while (i < content.length) {
    final script = EpubScriptMarker.tryParseOpen(content, i);
    if (script != null) {
      final end = content.indexOf(EpubScriptMarker.close, i + script.length);
      if (end >= 0) {
        flush();
        for (final child in parseStyledContent(
          content.substring(i + script.length, end),
          headingRunsOnly: true,
        )) {
          segments.add(
            StyledSegment(
              text: child.text,
              emphasis: child.emphasis,
              script: script.style,
              inlineImage: child.inlineImage,
            ),
          );
        }
        i = end + EpubScriptMarker.close.length;
        continue;
      }
    }
    final emphasis = EpubEmphasisMarker.tryParseOpen(content, i);
    if (emphasis != null) {
      final end = content.indexOf(
        EpubEmphasisMarker.close,
        i + emphasis.length,
      );
      if (end >= 0) {
        flush();
        segments.add(
          StyledSegment(
            text: content.substring(i + emphasis.length, end),
            emphasis: emphasis.style,
          ),
        );
        i = end + EpubEmphasisMarker.close.length;
        continue;
      }
    }
    final headingRun = EpubHeadingRunMarker.tryParseOpen(content, i);
    if (headingRun != null) {
      final end = content.indexOf(
        EpubHeadingRunMarker.close,
        i + headingRun.length,
      );
      if (end >= 0) {
        flush();
        segments.add(
          StyledSegment(
            text: content.substring(i + headingRun.length, end),
            headingTypography: headingRun.style,
          ),
        );
        i = end + EpubHeadingRunMarker.close.length;
        continue;
      }
    }
    final link = EpubLinkMarker.tryParseOpen(content, i);
    if (link != null) {
      final end = content.indexOf(EpubLinkMarker.close, i + link.length);
      if (end != -1) {
        flush();
        for (final child in parseStyledContent(
          content.substring(i + link.length, end),
          headingRunsOnly: true,
        )) {
          segments.add(
            StyledSegment(
              text: child.text,
              isBold: child.isBold,
              isItalic: child.isItalic,
              headingTypography: child.headingTypography,
              emphasis: child.emphasis,
              script: child.script,
              inlineImage: child.inlineImage,
              linkTarget: link.target,
              isSuperscript: link.superscript,
            ),
          );
        }
        i = end + EpubLinkMarker.close.length;
        continue;
      }
    }

    if (headingRunsOnly) {
      buf.write(content[i++]);
      continue;
    }

    // **bold**
    if (i + 1 < content.length && content[i] == '*' && content[i + 1] == '*') {
      final end = content.indexOf('**', i + 2);
      if (end != -1) {
        flush();
        segments.add(
          StyledSegment(text: content.substring(i + 2, end), isBold: true),
        );
        i = end + 2;
        continue;
      }
    }
    // *italic* (单个星号，排除 ** 的情况)
    if (content[i] == '*' &&
        (i + 1 >= content.length || content[i + 1] != '*') &&
        (i == 0 || content[i - 1] != '*')) {
      final end = content.indexOf('*', i + 1);
      if (end != -1) {
        flush();
        segments.add(
          StyledSegment(text: content.substring(i + 1, end), isItalic: true),
        );
        i = end + 1;
        continue;
      }
    }
    // <b>bold</b>
    if (i + 2 < content.length &&
        content.substring(i, i + 3).toLowerCase() == '<b>') {
      final end = content.toLowerCase().indexOf('</b>', i + 3);
      if (end != -1) {
        flush();
        segments.add(
          StyledSegment(text: content.substring(i + 3, end), isBold: true),
        );
        i = end + 4;
        continue;
      }
    }
    // <i>italic</i>
    if (i + 2 < content.length &&
        content.substring(i, i + 3).toLowerCase() == '<i>') {
      final end = content.toLowerCase().indexOf('</i>', i + 3);
      if (end != -1) {
        flush();
        segments.add(
          StyledSegment(text: content.substring(i + 3, end), isItalic: true),
        );
        i = end + 4;
        continue;
      }
    }
    // <strong>bold</strong>
    if (i + 7 < content.length &&
        content.substring(i, i + 8).toLowerCase() == '<strong>') {
      final end = content.toLowerCase().indexOf('</strong>', i + 8);
      if (end != -1) {
        flush();
        segments.add(
          StyledSegment(text: content.substring(i + 8, end), isBold: true),
        );
        i = end + 9;
        continue;
      }
    }
    // <em>italic</em>
    if (i + 3 < content.length &&
        content.substring(i, i + 4).toLowerCase() == '<em>') {
      final end = content.toLowerCase().indexOf('</em>', i + 4);
      if (end != -1) {
        flush();
        segments.add(
          StyledSegment(text: content.substring(i + 4, end), isItalic: true),
        );
        i = end + 5;
        continue;
      }
    }

    buf.write(content[i]);
    i++;
  }
  flush();
  if (!content.contains(EpubImageMarker.inlinePrefix)) return segments;
  // A finite image payload occupies one layout position. Keep literal body
  // text intact; never identify objects by a user's literal U+FFFC alone.
  final result = <StyledSegment>[];
  for (final segment in segments) {
    var start = 0;
    var offset = 0;
    while ((offset = segment.text.indexOf(
          EpubImageMarker.inlinePrefix,
          offset,
        )) >=
        0) {
      final parsed = EpubImageMarker.tryParseInline(segment.text, offset);
      if (parsed == null) {
        offset += EpubImageMarker.inlinePrefix.length;
        continue;
      }
      if (offset > start) {
        result.add(
          _copySegmentWithText(segment, segment.text.substring(start, offset)),
        );
      }
      result.add(
        StyledSegment(
          text: EpubImageMarker.objectCharacter,
          inlineImage: parsed.image,
          linkTarget: segment.linkTarget,
        ),
      );
      start = offset += parsed.length;
    }
    if (start < segment.text.length) {
      result.add(_copySegmentWithText(segment, segment.text.substring(start)));
    }
  }
  return result;
}

class PageProvider {
  final ReadConfig config;
  final double pageWidth;
  final double pageHeight;
  final bool _enableTextStyles;
  final Map<String, List<TextPage>> _cache = {};
  List<StyledSegment>? _currentStyledSegments;
  List<int> _segmentEnds = [];
  final Map<String, double> _listGutters = {};

  double _listInset(EpubParagraphStyle? paragraph) =>
      paragraph?.listItem?.groups.fold<double>(
        0,
        (v, g) => v + (_listGutters[g] ?? config.fontSize * 2),
      ) ??
      0;

  TextListMarker _measureListMarker(String label) {
    final m = _measureHeadingChar(
      label,
      config.fontSize,
      config.fontBold ? 700 : 400,
      italic: config.fontItalic,
    );
    return TextListMarker(
      label,
      m.width,
      m.height,
      m.baseline,
      config.fontSize,
    );
  }

  PageProvider({
    required this.config,
    required this.pageWidth,
    required this.pageHeight,
  }) : _enableTextStyles = config.enableTextStyles;

  double get contentWidth => pageWidth - config.pagePaddingHorizontal * 2;
  double get contentHeight => pageHeight - config.pagePaddingVertical * 2;

  List<TextPage> paginate({
    required String content,
    required int chapterIndex,
    String chapterTitle = '',
  }) {
    final cacheKey = '${chapterIndex}_${content.hashCode}';
    if (_cache.containsKey(cacheKey)) {
      LogHelper.debug('使用分页缓存: chapter=$chapterIndex');
      return _cache[cacheKey]!;
    }

    // 根据配置决定是否解析样式标记
    final bool enableStyles = _enableTextStyles;
    final parsedSegments = parseStyledContent(content);
    final styledSegments = _removeAnchorMarkers(
      enableStyles
          ? parsedSegments
          : parsedSegments
                .map(
                  (segment) => StyledSegment(
                    text: segment.text,
                    linkTarget: segment.linkTarget,
                    isSuperscript: segment.isSuperscript,
                    headingTypography: segment.headingTypography,
                    inlineImage: segment.inlineImage,
                  ),
                )
                .toList(),
    );
    _currentStyledSegments = styledSegments;
    var segmentEnd = 0;
    _segmentEnds = [
      for (final segment in styledSegments) segmentEnd += segment.text.length,
    ];
    final plainContent = styledSegments.map((s) => s.text).join();
    final anchorIdsByLine = _extractAnchorIdsByLine(content);
    final anchorOffsets = _extractAnchorOffsets(
      parsedSegments.map((s) => s.text).join(),
    );

    final pages = <TextPage>[];
    final paragraphs = _splitParagraphs(
      plainContent,
      anchorIdsByLine: anchorIdsByLine,
    );
    _listGutters.clear();
    for (final paragraph in paragraphs) {
      final item = paragraph.epubParagraph?.listItem;
      if (item == null) continue;
      for (final group in item.groups) {
        _listGutters.putIfAbsent(group, () => config.fontSize * 2);
      }
      if (item.label.isNotEmpty) {
        final width =
            _measureListMarker(item.label).width + config.fontSize * .5;
        if (width > _listGutters[item.groups.last]!) {
          _listGutters[item.groups.last] = width;
        }
      }
    }
    var currentLines = <TextLine>[];
    var currentAnchorIds = <String>{};
    var currentAnchorLines = <String, int>{};
    var currentHeight = 0.0;
    var pageIndex = 0;

    // 添加标题行
    if (chapterTitle.isNotEmpty &&
        !(paragraphs.any((p) => p.isEpubStyled) &&
            EpubParagraphMarker.hasLeadingTitle(content, chapterTitle))) {
      final titleLines = _paginateTitle(chapterTitle);
      currentLines.addAll(titleLines);
      currentHeight += titleLines.fold<double>(
        0,
        (height, line) => height + line.lineHeight,
      );
      currentHeight += config.paragraphSpacing * config.fontSize;
    }

    for (final paragraph in paragraphs) {
      final image = EpubImageMarker.tryParse(paragraph.text);
      final paragraphLines = image == null
          ? _paginateParagraph(
              paragraph,
              paragraphStartOffset: paragraph.startOffset,
            )
          : _createImageLines(
              image,
              startOffset: paragraph.startOffset,
              alignment: paragraph.alignment,
              isEpubStyled: paragraph.isEpubStyled,
              paragraph: paragraph.epubParagraph,
              linkTarget: _styleAt(paragraph.startOffset).linkTarget,
              firstPageAvailableHeight: _imageFirstPageAvailableHeight(
                currentLines: currentLines,
                currentHeight: currentHeight,
                paragraphSpacing: paragraph.paragraphSpacing,
              ),
            );

      final item = paragraph.epubParagraph?.listItem;
      if (item != null) {
        for (var n = 0; n < paragraphLines.length; n++) {
          var line = paragraphLines[n];
          var marker = n == 0 && item.first && item.label.isNotEmpty
              ? _measureListMarker(item.label)
              : null;
          if (marker != null) {
            marker = TextListMarker(
              marker.text,
              marker.width,
              marker.height,
              marker.baseline,
              marker.fontSize,
              (paragraph.epubParagraph?.left.resolve(
                        config.fontSize,
                        contentWidth,
                      ) ??
                      0) +
                  _listInset(paragraph.epubParagraph),
            );
            final baseline =
                line.bodyBaseline ??
                (line.titleLevel > 0 ? line.headingBaseline : marker.baseline);
            final ascent = baseline > marker.baseline
                ? baseline
                : marker.baseline;
            final textDescent = line.lineHeight - baseline;
            final markerDescent = marker.height - marker.baseline;
            final descent = textDescent > markerDescent
                ? textDescent
                : markerDescent;
            line = line.copyWith(
              lineHeight: ascent + descent,
              bodyBaseline: line.bodyBaseline == null ? null : ascent,
              headingBaseline: line.titleLevel > 0 ? ascent : null,
            );
          }
          paragraphLines[n] = line.copyWith(
            listItem: n == 0 ? item : item.continuation(),
            listMarker: marker,
          );
        }
      }
      if (paragraphLines.isNotEmpty) {
        paragraphLines[paragraphLines.length - 1] = paragraphLines.last
            .copyWith(isParagraphEnd: true);
      }

      // 设置段落首行的 topSpacing（渲染时会加上这段间距）
      if (paragraphLines.isNotEmpty && paragraph.paragraphSpacing > 0) {
        final firstLine = paragraphLines[0];
        paragraphLines[0] = firstLine.copyWith(
          topSpacing: paragraph.paragraphSpacing,
        );
      }

      final hasInlineImage = paragraphLines.any(
        (l) => l.chars.any((c) => c.inlineImage != null),
      );
      for (
        var lineNumber = 0;
        lineNumber < paragraphLines.length;
        lineNumber++
      ) {
        final line = paragraphLines[lineNumber];
        if (currentHeight + line.lineHeight + line.topSpacing > contentHeight &&
            currentLines.isNotEmpty) {
          pages.add(
            TextPage(
              lines: List.from(currentLines),
              pageIndex: pageIndex,
              chapterIndex: chapterIndex,
              chapterTitle: chapterTitle,
              startOffset: currentLines.isNotEmpty
                  ? currentLines.first.startOffset
                  : 0,
              pageHeight: pageHeight,
              pageWidth: pageWidth,
              anchorIds: Set<String>.from(currentAnchorIds),
              anchorLineIndices: Map<String, int>.from(currentAnchorLines),
            ),
          );
          pageIndex++;
          currentLines.clear();
          currentAnchorIds = <String>{};
          currentAnchorLines = <String, int>{};
          currentHeight = 0;
        }

        final anchors = paragraph.epubHeading == null && !hasInlineImage
            ? (lineNumber == 0 ? paragraph.anchorIds : const <String>{})
            : paragraph.anchorIds.where((anchor) {
                final offset = anchorOffsets[anchor] ?? paragraph.startOffset;
                final end = lineNumber + 1 < paragraphLines.length
                    ? paragraphLines[lineNumber + 1].startOffset
                    : paragraph.startOffset + paragraph.text.length + 1;
                return (lineNumber == 0 || offset >= line.startOffset) &&
                    offset < end;
              }).toSet();
        if (anchors.isNotEmpty) {
          currentAnchorIds.addAll(anchors);
          for (final anchor in anchors) {
            currentAnchorLines.putIfAbsent(anchor, () => currentLines.length);
          }
        }
        currentLines.add(line);
        currentHeight += line.lineHeight + line.topSpacing;
      }
    }

    // 添加最后一页
    if (currentLines.isNotEmpty) {
      pages.add(
        TextPage(
          lines: List.from(currentLines),
          pageIndex: pageIndex,
          chapterIndex: chapterIndex,
          chapterTitle: chapterTitle,
          startOffset: currentLines.isNotEmpty
              ? currentLines.first.startOffset
              : 0,
          pageHeight: pageHeight,
          pageWidth: pageWidth,
          anchorIds: Set<String>.from(currentAnchorIds),
          anchorLineIndices: Map<String, int>.from(currentAnchorLines),
        ),
      );
    }

    _cache[cacheKey] = pages;
    return pages;
  }

  double _imageFirstPageAvailableHeight({
    required List<TextLine> currentLines,
    required double currentHeight,
    required double paragraphSpacing,
  }) {
    final available = contentHeight - currentHeight - paragraphSpacing;
    final emptyPageAvailable = (contentHeight - paragraphSpacing).clamp(
      1.0,
      contentHeight,
    );
    if (currentLines.isEmpty) return emptyPageAvailable;

    // Do not leave a tiny image fragment at the bottom of a page. A title or
    // caption normally leaves enough room and should stay attached to the
    // image; ordinary text with only a few pixels left starts the image on
    // the next page instead.
    final minimumFragmentHeight = config.actualLineHeight * 4;
    return available >= minimumFragmentHeight ? available : emptyPageAvailable;
  }

  List<TextLine> _createImageLines(
    EpubImageMarker image, {
    required int startOffset,
    TextLineAlignment alignment = TextLineAlignment.left,
    bool isEpubStyled = false,
    required double firstPageAvailableHeight,
    EpubParagraphStyle? paragraph,
    String? linkTarget,
  }) {
    final sourceWidth = image.width.toDouble().clamp(1.0, double.infinity);
    final sourceHeight = image.height.toDouble().clamp(1.0, double.infinity);
    final left =
        (paragraph?.left.resolve(config.fontSize, contentWidth) ?? 0.0) +
        _listInset(paragraph);
    final right =
        paragraph?.right.resolve(config.fontSize, contentWidth) ?? 0.0;
    final availableWidth = (contentWidth - left - right).clamp(
      0.0,
      double.infinity,
    );
    final size = image.style.fit(
      intrinsicWidth: sourceWidth,
      intrinsicHeight: sourceHeight,
      fontSize: config.fontSize,
      availableWidth: availableWidth,
    );
    final displayWidth = size.width;
    final displayHeight = size.height;
    if (displayWidth <= 0 || displayHeight <= 0) return [];
    final lines = <TextLine>[];
    var sourceTop = 0.0;
    var remainingHeight = displayHeight;
    var availableHeight = firstPageAvailableHeight.clamp(1.0, contentHeight);

    while (remainingHeight > 0) {
      final sliceHeight = remainingHeight < availableHeight
          ? remainingHeight
          : availableHeight;
      final last = sliceHeight == remainingHeight;
      final sourceSliceHeight = last
          ? 1.0 - sourceTop
          : sliceHeight / displayHeight;
      lines.add(
        TextLine(
          chars: const [],
          lineHeight: sliceHeight,
          lineWidth: displayWidth,
          startOffset: startOffset,
          isParagraphEnd: false,
          isImage: true,
          imagePath: image.path,
          imageWidth: displayWidth,
          imageHeight: sliceHeight,
          imageSourceTop: sourceTop,
          imageSourceHeight: sourceSliceHeight,
          alignment: isEpubStyled ? alignment : TextLineAlignment.center,
          isEpubStyled: isEpubStyled,
          leftInset: left,
          layoutWidth: availableWidth,
          imageLinkTarget: linkTarget,
        ),
      );
      sourceTop += sourceSliceHeight;
      remainingHeight = last ? 0 : remainingHeight - sliceHeight;
      availableHeight = contentHeight;
    }
    return lines;
  }

  TextLineAlignment _parseAlignment(String? alignment) {
    switch (alignment) {
      case 'center':
        return TextLineAlignment.center;
      case 'right':
        return TextLineAlignment.right;
      case 'justify':
        return TextLineAlignment.justify;
      default:
        return TextLineAlignment.left;
    }
  }

  List<TextParagraph> _splitParagraphs(
    String content, {
    List<Set<String>> anchorIdsByLine = const [],
  }) {
    final paragraphs = <TextParagraph>[];
    final lines = content.split('\n');
    var consecutiveEmpty = 0;
    bool isFirst = true;
    var sourceOffset = 0;
    final pendingAnchorIds = <String>{};
    var precedingHeadingMargin = 0.0;
    var precedingBodyMargin = 0.0;
    var precedingBodyHasMargin = false;

    for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
      final line = lines[lineIndex];
      final marker = EpubParagraphMarker.tryParse(line);
      final heading = marker?.heading;
      final image = EpubImageMarker.tryParse(line);
      final body =
          marker?.paragraph ??
          (marker != null && heading == null
              ? const EpubParagraphStyle()
              : null);
      final rawText = marker?.text ?? line;
      final lineAnchorIds = lineIndex < anchorIdsByLine.length
          ? anchorIdsByLine[lineIndex]
          : const <String>{};
      final trimmed = heading == null
          ? rawText.trim()
          : rawText.replaceAll(
              RegExp(r'^[ \t\r\n\u00a0]+|[ \t\r\n\u00a0]+$'),
              '',
            );
      final trimOffset = rawText.indexOf(trimmed);
      final textOffset =
          sourceOffset +
          (marker == null ? 0 : line.length - rawText.length) +
          (trimOffset < 0 ? 0 : trimOffset);
      sourceOffset += line.length + 1;

      if (trimmed.isEmpty) {
        pendingAnchorIds.addAll(lineAnchorIds);
        consecutiveEmpty++;
        continue;
      }

      double spacing;
      final normalSpacing = _effectiveParagraphSpacing();
      if (isFirst) {
        spacing = 0;
        isFirst = false;
      } else if (consecutiveEmpty > 0) {
        spacing = normalSpacing;
      } else {
        spacing = normalSpacing;
      }
      consecutiveEmpty = 0;
      if (heading != null) {
        final top = heading.first
            ? heading.marginTop.resolve(config.fontSize, contentWidth)
            : 0.0;
        spacing = top > precedingHeadingMargin ? top : precedingHeadingMargin;
      } else if (precedingHeadingMargin > spacing) {
        spacing = precedingHeadingMargin;
      }
      precedingHeadingMargin = heading != null && heading.last
          ? heading.marginBottom.resolve(config.fontSize, contentWidth)
          : 0;
      if (body != null &&
          (image != null ||
              config.paragraphSpacingSource ==
                  ParagraphStyleSource.automatic)) {
        double margin(List<EpubParagraphLength> values) =>
            values.fold<double>(0, (max, v) {
              final n = v.resolve(config.fontSize, contentWidth);
              return n > max ? n : max;
            });
        final top = margin(body.before);
        final headingSpacing = heading == null ? 0.0 : spacing;
        final authorSpacing =
            body.before.isNotEmpty || precedingBodyHasMargin || !body.first;
        if (authorSpacing) {
          spacing = top > precedingBodyMargin ? top : precedingBodyMargin;
        } else if (heading == null) {
          spacing = paragraphs.isEmpty
              ? 0
              : (ReaderDefaults.paragraphSpacing * config.fontSize).clamp(
                  0.0,
                  ReaderDefaults.lineHeight * config.fontSize * .55,
                );
        }
        // A block image inside a heading retains both its own spacing and
        // the existing heading boundary; no body default replaces the latter.
        if (headingSpacing > spacing) spacing = headingSpacing;
        // A heading's existing spacing is kept independently of body sources.
        final priorHeading = paragraphs.isEmpty
            ? null
            : paragraphs.last.epubHeading;
        if (priorHeading != null && priorHeading.last) {
          final bottom = priorHeading.marginBottom.resolve(
            config.fontSize,
            contentWidth,
          );
          if (bottom > spacing) spacing = bottom;
        }
        precedingBodyMargin = margin(body.after);
        precedingBodyHasMargin = body.after.isNotEmpty;
      } else {
        if (precedingBodyMargin > spacing) spacing = precedingBodyMargin;
        precedingBodyMargin = 0;
        precedingBodyHasMargin = false;
      }

      paragraphs.add(
        TextParagraph(
          text: trimmed,
          lines: [],
          isTitle: heading != null,
          titleLevel: heading?.level ?? 0,
          epubHeading: heading,
          epubParagraph: body,
          paragraphSpacing: spacing,
          alignment: _parseAlignment(marker?.alignment),
          startOffset: textOffset,
          isEpubStyled:
              marker != null ||
              _hasInlineGeometry(textOffset, textOffset + trimmed.length),
          anchorIds: {...pendingAnchorIds, ...lineAnchorIds},
        ),
      );
      pendingAnchorIds.clear();
    }

    return paragraphs;
  }

  List<Set<String>> _extractAnchorIdsByLine(String content) {
    final result = <Set<String>>[];
    for (final line in content.split('\n')) {
      final block = EpubParagraphMarker.tryParse(line);
      final text = block?.text ?? line;
      final anchors = <String>{};
      var offset = 0;
      while (offset < text.length) {
        final markerStart = text.indexOf('[[LEGADO_EPUB_ANCHOR|', offset);
        if (markerStart < 0) break;
        final markerText = text.substring(markerStart);
        final markerLength = EpubAnchorMarker.prefixLength(markerText);
        if (markerLength <= 0) break;
        final anchor = EpubAnchorMarker.tryParsePrefix(markerText);
        if (anchor != null) anchors.add(anchor);
        offset = markerStart + markerLength;
      }
      result.add(anchors);
    }
    return result;
  }

  Map<String, int> _extractAnchorOffsets(String content) {
    final result = <String, int>{};
    var source = 0;
    var visible = 0;
    while (source < content.length) {
      final start = content.indexOf('[[LEGADO_EPUB_ANCHOR|', source);
      if (start < 0) break;
      visible += start - source;
      final marker = content.substring(start);
      final length = EpubAnchorMarker.prefixLength(marker);
      if (length == 0) {
        source = start + 1;
        visible++;
        continue;
      }
      final id = EpubAnchorMarker.tryParsePrefix(marker);
      if (id != null) result.putIfAbsent(id, () => visible);
      source = start + length;
    }
    return result;
  }

  double _effectiveParagraphSpacing({bool title = false}) {
    final raw = config.paragraphSpacing * config.fontSize * (title ? 1.5 : 1.0);
    final maxSpacing = config.actualLineHeight * (title ? 0.75 : 0.55);
    return raw.clamp(0.0, maxSpacing);
  }

  List<TextLine> _paginateTitle(String title) {
    final lines = <TextLine>[];
    final chars = <TextChar>[];
    final fontSize = config.fontSize * 1.2;
    var width = 0.0;

    void flush() {
      if (chars.isEmpty) return;
      lines.add(
        _createLine(List<TextChar>.from(chars), fontSize, true, width: width),
      );
      chars.clear();
      width = 0;
    }

    for (final rune in title.runes) {
      final char = String.fromCharCode(rune);
      final charWidth = _measureChar(char, fontSize);
      if (width + charWidth > contentWidth && chars.isNotEmpty) {
        flush();
      }
      chars.add(TextChar.fromChar(char, width: charWidth, height: fontSize));
      width += charWidth;
    }
    flush();
    return lines;
  }

  List<TextLine> _paginateParagraph(
    TextParagraph paragraph, {
    int paragraphStartOffset = 0,
  }) {
    final lines = <TextLine>[];
    final text = paragraph.text;
    final blockType =
        paragraph.epubHeading?.blockTypography ??
        paragraph.epubHeading?.typography;
    final fontSize =
        blockType?.fontSize.resolve(config.fontSize) ??
        (paragraph.isTitle ? config.fontSize * 1.2 : config.fontSize);
    final body = paragraph.epubParagraph;
    final authorIndent =
        body != null && config.indentSource == ParagraphStyleSource.automatic;
    final indent =
        body?.listItem == null &&
            !authorIndent &&
            config.enableIndent &&
            !paragraph.isTitle
        ? '　　'
        : '';
    final insetLeft =
        (body?.left.resolve(config.fontSize, contentWidth) ?? 0.0) +
        _listInset(body);
    final insetRight =
        body?.right.resolve(config.fontSize, contentWidth) ?? 0.0;
    final bodyWidth = (contentWidth - insetLeft - insetRight).clamp(
      fontSize,
      double.infinity,
    );
    final firstIndent = authorIndent && body.first
        ? body.indent?.resolve(config.fontSize, contentWidth) ??
              (body.listItem == null ? fontSize * 2 : 0)
        : 0.0;
    double lineInset() => insetLeft + (lines.isEmpty ? firstIndent : 0);
    double lineWidth() => (bodyWidth - (lines.isEmpty ? firstIndent : 0)).clamp(
      fontSize,
      double.infinity,
    );
    final bodyLineHeight =
        body != null &&
            config.lineHeightSource == ParagraphStyleSource.automatic
        ? body.lineHeight?.resolve(config.fontSize, contentWidth) ??
              ReaderDefaults.lineHeight * config.fontSize
        : null;
    final globalOffset = paragraphStartOffset;
    final preciseBody = paragraph.isEpubStyled && paragraph.epubHeading == null;

    var currentChars = <TextChar>[];
    var currentWidth = 0.0;
    var currentLineStartOffset = globalOffset;

    // 添加缩进
    if (indent.isNotEmpty) {
      for (int i = 0; i < indent.length; i++) {
        final char = indent[i];
        final metric = preciseBody
            ? _measureHeadingChar(
                char,
                fontSize,
                config.fontBold ? 700 : 400,
                italic: config.fontItalic,
              )
            : null;
        final charWidth = metric?.width ?? _measureChar(char, fontSize);
        currentChars.add(
          TextChar.fromChar(
            char,
            width: charWidth,
            height: metric?.height ?? fontSize,
            epubEmphasis: preciseBody ? const EpubEmphasis() : null,
            bodyBaseline: metric?.baseline,
            glyphWidth: metric?.width,
          ),
        );
        currentWidth += charWidth;
      }
    }

    for (var i = 0; i < text.length;) {
      final nextOffset = TextSanitizer.nextScalarBoundary(text, i);
      final char = text.substring(i, nextOffset);
      final style = _styleAt(globalOffset + i);
      final headingType = paragraph.epubHeading == null
          ? null
          : style.headingTypography ?? blockType;
      final baseFontSize =
          headingType?.fontSize.resolve(config.fontSize) ??
          style.script?.fontSize.resolve(config.fontSize) ??
          fontSize;
      final charFontSize = style.isSuperscript
          ? baseFontSize * 0.72
          : baseFontSize;
      if (char == '\u2028' && paragraph.epubHeading != null) {
        lines.add(
          _createLine(
            currentChars,
            fontSize,
            true,
            heading: paragraph.epubHeading,
            alignment: paragraph.alignment,
            isEpubStyled: true,
            width: currentWidth,
            startOffset: currentLineStartOffset,
          ),
        );
        currentChars = [];
        currentWidth = 0;
        currentLineStartOffset = globalOffset + nextOffset;
        i = nextOffset;
        continue;
      }
      final emphasis = preciseBody
          ? style.emphasis ?? const EpubEmphasis()
          : null;
      final image = style.inlineImage;
      final imageSize = image?.style.fit(
        intrinsicWidth: image.width.toDouble(),
        intrinsicHeight: image.height.toDouble(),
        fontSize: config.fontSize,
        availableWidth: bodyWidth,
      );
      final metrics = imageSize != null
          ? (
              width: imageSize.width,
              height: imageSize.height,
              baseline: imageSize.height,
            )
          : headingType != null
          ? _measureHeadingChar(char, charFontSize, headingType.weight)
          : emphasis == null
          ? null
          : _measureHeadingChar(
              char,
              charFontSize,
              emphasis.effectiveWeight(
                enabled: true,
                forceBold: config.fontBold,
              ),
              italic: emphasis.effectiveItalic(
                enabled: true,
                forceItalic: config.fontItalic,
              ),
            );
      var charWidth =
          metrics?.width ??
          _measureChar(
            char,
            charFontSize,
            isBold: style.isBold,
            isItalic: style.isItalic,
          );
      if (style.isSuperscript && style.linkTarget != null) {
        charWidth += _superscriptLinkExtraWidth(
          text,
          i,
          globalOffset,
          baseFontSize,
          style.linkTarget!,
          preciseBody: preciseBody,
        );
      }

      var wrapWidth = charWidth;
      if (preciseBody &&
          style.isSuperscript &&
          style.linkTarget != null &&
          (i == 0 ||
              !_styleAt(globalOffset + i - 1).isSuperscript ||
              _styleAt(globalOffset + i - 1).linkTarget != style.linkTarget)) {
        final runWidth = _superscriptLinkExtraWidth(
          text,
          i,
          globalOffset,
          baseFontSize,
          style.linkTarget!,
          preciseBody: true,
          entireRun: true,
        );
        if (runWidth <= lineWidth()) wrapWidth = runWidth;
      }
      // 检查是否需要换行
      if (currentWidth + wrapWidth > lineWidth() && currentChars.isNotEmpty) {
        // Move a partially measured word to the next line. If it starts the
        // line already, split at the current character so a long word cannot
        // grow beyond the available width. Reprocess the suffix with its
        // original offsets/styles and the next line's actual paragraph width.
        var breakAt = currentChars.length;
        if (image == null && currentChars.last.inlineImage == null) {
          var next = char;
          while (breakAt > 0 &&
              currentChars[breakAt - 1].inlineImage == null &&
              !_shouldBreakBefore(next, currentChars[breakAt - 1].char)) {
            next = currentChars[--breakAt].char;
          }
        }
        final indentCount = lines.isEmpty ? indent.length : 0;
        if (breakAt <= indentCount) {
          breakAt = currentChars.length;
          // A full-line word followed by closing punctuation still needs a
          // bounded fallback: keep its last character with the punctuation.
          var next = char;
          while (breakAt > indentCount &&
              !_allowsPunctuationBreak(next, currentChars[breakAt - 1].char)) {
            next = currentChars[--breakAt].char;
          }
          if (breakAt <= indentCount) breakAt = currentChars.length;
        }
        // Do not emit a separate line consisting only of synthetic indentation.
        if (breakAt > indentCount) {
          final rewind = currentChars
              .skip(breakAt)
              .fold(0, (sum, c) => sum + c.char.length);
          if (rewind > 0) {
            currentChars = currentChars.sublist(0, breakAt);
            currentWidth = currentChars.fold(0.0, (sum, c) => sum + c.width);
          }
          lines.add(
            _createLine(
              currentChars,
              fontSize,
              paragraph.isTitle,
              alignment: paragraph.alignment,
              isEpubStyled: paragraph.isEpubStyled,
              heading: paragraph.epubHeading,
              leftInset: lineInset(),
              layoutWidth: body == null ? null : lineWidth(),
              bodyLineHeight: bodyLineHeight,
              width: currentWidth,
              startOffset: currentLineStartOffset,
            ),
          );
          currentChars = [];
          currentWidth = 0;
          currentLineStartOffset = globalOffset + i - rewind;
          if (rewind > 0) {
            i -= rewind;
            continue;
          }
        }
      }

      currentChars.add(
        TextChar.fromChar(
          char,
          inlineImage: image,
          width: charWidth,
          height: metrics?.height ?? charFontSize,
          epubEmphasis: emphasis,
          bodyBaseline: preciseBody ? metrics?.baseline : null,
          bodyFontSize: preciseBody && style.script != null
              ? charFontSize
              : null,
          baselineShift: preciseBody
              ? style.script?.shift.resolve(config.fontSize) ?? 0
              : 0,
          glyphWidth: preciseBody ? metrics?.width : null,
          headingFontSize: headingType == null ? null : charFontSize,
          headingWeight: headingType?.weight,
          headingBaseline: metrics?.baseline ?? 0,
          headingLineHeight: headingType?.height(config.fontSize) ?? 0,
          isBold: style.isBold,
          isItalic: style.isItalic,
          isLink: style.linkTarget != null,
          linkTarget: style.linkTarget,
          isSuperscript: style.isSuperscript,
        ),
      );
      currentWidth += charWidth;
      i = nextOffset;
    }

    // 添加最后一行
    if (currentChars.isNotEmpty ||
        paragraph.epubHeading != null && text.endsWith('\u2028')) {
      lines.add(
        _createLine(
          currentChars,
          fontSize,
          paragraph.isTitle,
          alignment: paragraph.alignment,
          isEpubStyled: paragraph.isEpubStyled,
          heading: paragraph.epubHeading,
          leftInset: lineInset(),
          layoutWidth: body == null ? null : lineWidth(),
          bodyLineHeight: bodyLineHeight,
          width: currentWidth,
          startOffset: currentLineStartOffset,
        ),
      );
    }

    return lines;
  }

  double _superscriptLinkExtraWidth(
    String text,
    int index,
    int globalOffset,
    double fontSize,
    String target, {
    bool preciseBody = false,
    bool entireRun = false,
  }) {
    var runStart = index;
    while (runStart > 0) {
      final previous = _styleAt(globalOffset + runStart - 1);
      if (!previous.isSuperscript || previous.linkTarget != target) break;
      runStart = TextSanitizer.boundaryBefore(text, runStart - 1);
    }

    final charEnd = TextSanitizer.nextScalarBoundary(text, index);
    var runEnd = charEnd;
    while (runEnd < text.length) {
      final next = _styleAt(globalOffset + runEnd);
      if (!next.isSuperscript || next.linkTarget != target) break;
      runEnd = TextSanitizer.nextScalarBoundary(text, runEnd);
    }
    if (charEnd != runEnd && (!preciseBody || index != runStart)) return 0;

    var rawRunWidth = 0.0;
    var glyphHeight = 0.0;
    final superscriptFontSize = fontSize * 0.72;
    for (var i = runStart; i < runEnd;) {
      final nextOffset = TextSanitizer.nextScalarBoundary(text, i);
      final char = text.substring(i, nextOffset);
      final runStyle = _styleAt(globalOffset + i);
      final em = runStyle.emphasis ?? const EpubEmphasis();
      final metric = preciseBody
          ? _measureHeadingChar(
              char,
              superscriptFontSize,
              em.effectiveWeight(enabled: true, forceBold: config.fontBold),
              italic: em.effectiveItalic(
                enabled: true,
                forceItalic: config.fontItalic,
              ),
            )
          : null;
      if (metric != null && metric.height > glyphHeight) {
        glyphHeight = metric.height;
      }
      rawRunWidth +=
          metric?.width ??
          _measureChar(
            char,
            superscriptFontSize,
            isBold: runStyle.isBold,
            isItalic: runStyle.isItalic,
          );
      i = nextOffset;
    }

    // TextPagePainter 会按注号文本宽度绘制圆形标记。把边框和前后留白
    // 一并计入布局宽度，避免注号压住后一个正文字符。
    final markerWidth = (rawRunWidth + 4).clamp(
      preciseBody && glyphHeight + 2 > superscriptFontSize + 1
          ? glyphHeight + 2
          : superscriptFontSize + 1,
      double.infinity,
    );
    final reservedWidth =
        superscriptLinkLeadingGap + markerWidth + superscriptLinkTrailingGap;
    if (entireRun) return reservedWidth;
    if (preciseBody) {
      final padding = (markerWidth - rawRunWidth) / 2;
      return (index == runStart ? superscriptLinkLeadingGap + padding : 0) +
          (charEnd == runEnd ? superscriptLinkTrailingGap + padding : 0);
    }
    return reservedWidth > rawRunWidth ? reservedWidth - rawRunWidth : 0;
  }

  TextLine _createLine(
    List<TextChar> chars,
    double fontSize,
    bool isTitle, {
    double? width,
    int startOffset = 0,
    TextLineAlignment alignment = TextLineAlignment.left,
    bool isEpubStyled = false,
    EpubHeading? heading,
    double leftInset = 0,
    double? layoutWidth,
    double? bodyLineHeight,
  }) {
    final double lineWidth =
        width ?? chars.fold<double>(0.0, (sum, c) => sum + c.width);
    var lineHeight = isTitle
        ? config.actualLineHeight * 1.3
        : bodyLineHeight ?? config.actualLineHeight;
    var baseline = 0.0;
    if (heading != null) {
      var ascent = 0.0;
      var descent = 0.0;
      lineHeight = (heading.blockTypography ?? heading.typography).height(
        config.fontSize,
      );
      for (final char in chars) {
        if (char.headingBaseline > ascent) ascent = char.headingBaseline;
        if (char.height - char.headingBaseline > descent) {
          descent = char.height - char.headingBaseline;
        }
        if (char.headingLineHeight > lineHeight) {
          lineHeight = char.headingLineHeight;
        }
      }
      if (ascent + descent > lineHeight) lineHeight = ascent + descent;
      baseline = (lineHeight - ascent - descent) / 2 + ascent;
    }

    double? bodyBaseline;
    if (heading == null && isEpubStyled) {
      // Keep the existing bubble's size and position relative to body text,
      // but reserve its actual vertical extent inside the line and hit region.
      final unshiftedBaseline = chars.fold<double>(
        0,
        (v, c) => (c.bodyBaseline ?? 0) > v ? c.bodyBaseline! : v,
      );
      chars = chars
          .map(
            (c) => c.isSuperscript && c.isLink
                ? c.copyWith(
                    baselineShift:
                        unshiftedBaseline -
                        (c.bodyBaseline ?? 0) +
                        fontSize * .12,
                  )
                : c,
          )
          .toList();
      var ascent = 0.0, descent = 0.0;
      for (final c in chars) {
        final padding = c.isSuperscript && c.isLink ? 1.5 : 0.0;
        final a = (c.bodyBaseline ?? 0) + c.baselineShift + padding;
        if (a > ascent) ascent = a;
        final d = c.height - (c.bodyBaseline ?? 0) - c.baselineShift + padding;
        if (d > descent) descent = d;
      }
      if (ascent + descent > lineHeight) lineHeight = ascent + descent;
      bodyBaseline = ascent;
    }
    return TextLine(
      chars: chars,
      bodyBaseline: bodyBaseline,
      lineHeight: lineHeight,
      lineWidth: lineWidth,
      startOffset: startOffset,
      isTitle: isTitle,
      alignment: alignment,
      isEpubStyled: isEpubStyled,
      titleLevel: heading?.level ?? 0,
      headingBaseline: baseline,
      leftInset: leftInset,
      layoutWidth: layoutWidth,
    );
  }

  final Map<String, ({double width, double height, double baseline})>
  _headingMetrics = {};
  ({double width, double height, double baseline}) _measureHeadingChar(
    String char,
    double size,
    int weight, {
    bool italic = false,
  }) {
    final key = '$char/$size/$weight/$italic';
    return _headingMetrics.putIfAbsent(key, () {
      final painter = TextPainter(
        text: TextSpan(
          text: char,
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.values[weight ~/ 100 - 1],
            fontStyle: italic ? FontStyle.italic : FontStyle.normal,
            fontFamily: config.fontFamily.isEmpty ? null : config.fontFamily,
            letterSpacing: config.letterSpacing,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final result = (
        width: painter.width,
        height: painter.height,
        baseline: painter.computeDistanceToActualBaseline(
          TextBaseline.alphabetic,
        ),
      );
      painter.dispose();
      return result;
    });
  }

  static final Map<String, double> _charWidthCache = {};

  StyledSegment _styleAt(int globalIndex) {
    if (_currentStyledSegments == null) return const StyledSegment(text: '');
    var low = 0;
    var high = _segmentEnds.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (globalIndex < _segmentEnds[mid]) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
    return low < _segmentEnds.length
        ? _currentStyledSegments![low]
        : const StyledSegment(text: '');
  }

  bool _hasInlineGeometry(int start, int end) {
    var offset = 0;
    for (final segment in _currentStyledSegments ?? const <StyledSegment>[]) {
      final next = offset + segment.text.length;
      if (offset >= end) break;
      if (next > start &&
          (segment.emphasis != null ||
              segment.script != null ||
              segment.isSuperscript && segment.linkTarget != null)) {
        return true;
      }
      offset = next;
    }
    return false;
  }

  double _measureChar(
    String char,
    double fontSize, {
    bool isBold = false,
    bool isItalic = false,
  }) {
    final code = char.length == 1 ? char.codeUnitAt(0) : char.runes.first;
    if (code >= 0x4E00 && code <= 0x9FFF) {
      return fontSize;
    }
    if (code >= 0x3000 && code <= 0x303F) {
      return fontSize;
    }
    if (code >= 0xFF00 && code <= 0xFFEF) {
      return fontSize;
    }
    final effectiveBold = isBold || config.fontBold;
    final effectiveItalic = isItalic || config.fontItalic;
    final key =
        '${code}_${fontSize}_${config.fontFamily}_${config.letterSpacing}_${effectiveBold}_$effectiveItalic';
    return _charWidthCache.putIfAbsent(key, () {
      final textPainter = TextPainter(
        text: TextSpan(
          text: char,
          style: TextStyle(
            fontSize: fontSize,
            fontFamily: config.fontFamily.isNotEmpty ? config.fontFamily : null,
            letterSpacing: config.letterSpacing,
            fontWeight: effectiveBold ? FontWeight.bold : FontWeight.normal,
            fontStyle: effectiveItalic ? FontStyle.italic : FontStyle.normal,
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      return textPainter.width;
    });
  }

  bool _shouldBreakBefore(String current, String previous) {
    if (!_allowsPunctuationBreak(current, previous)) return false;

    // Prefer intact Latin words / identifiers; oversized runs use the bounded
    // character fallback in _paginateParagraph. URL separators stay ordinary
    // break opportunities, with no URL recognition or generated links.
    return !(_isEnglish(current) && _isEnglish(previous));
  }

  bool _allowsPunctuationBreak(String current, String previous) {
    // 标点符号不能在行首
    const punctuationAtStart = '，。！？、；：）】》…';
    if (punctuationAtStart.contains(current)) return false;

    // 标点符号不能在行尾
    const punctuationAtEnd = '（【《';
    if (punctuationAtEnd.contains(previous)) return false;

    return true;
  }

  bool _isEnglish(String char) {
    return RegExp(r'[a-zA-Z0-9_]').hasMatch(char);
  }

  void clearCache() {
    _cache.clear();
    LogHelper.debug('分页缓存已清除');
  }

  void clearChapterCache(int chapterIndex) {
    _cache.removeWhere((key, _) => key.startsWith('${chapterIndex}_'));
    LogHelper.debug('章节分页缓存已清除: chapter=$chapterIndex');
  }
}
