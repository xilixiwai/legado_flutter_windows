import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../page_entities/read_config.dart';
import '../page_entities/text_char.dart';
import '../page_entities/text_line.dart';
import '../page_entities/text_page.dart';

class SuperscriptLinkRun {
  final List<TextChar> chars;
  final double startX;
  final double width;

  const SuperscriptLinkRun({
    required this.chars,
    required this.startX,
    required this.width,
  });

  String get text => chars.map((char) => char.char).join();
}

/// 将同一个 EPUB 脚注链接的连续字符合并为一个绘制单元。
///
/// 多位脚注编号（如 33）应绘制成一个椭圆标记，而不是为每个数字分别画圈。
List<SuperscriptLinkRun> collectSuperscriptLinkRuns(List<TextChar> chars) {
  final runs = <SuperscriptLinkRun>[];
  var index = 0;
  var currentX = 0.0;
  while (index < chars.length) {
    final char = chars[index];
    if (!char.isLink || !char.isSuperscript) {
      currentX += char.width;
      index++;
      continue;
    }

    final startX = currentX;
    final runChars = <TextChar>[];
    final target = char.linkTarget;
    while (index < chars.length) {
      final current = chars[index];
      if (!current.isLink ||
          !current.isSuperscript ||
          current.linkTarget != target) {
        break;
      }
      runChars.add(current);
      currentX += current.width;
      index++;
    }
    runs.add(
      SuperscriptLinkRun(
        chars: runChars,
        startX: startX,
        width: currentX - startX,
      ),
    );
  }
  return runs;
}

class TextPagePainter extends CustomPainter {
  final TextPage page;
  final ReadConfig config;
  final int currentLineIndex;
  final int? selectionStartLine;
  final int? selectionStartChar;
  final int? selectionEndLine;
  final int? selectionEndChar;
  final Color? selectionColor;
  final ui.Image? backgroundImage;
  final String? searchKeyword;
  final int? searchHitStartOffset;
  final int? searchHitEndOffset;
  final int searchHighlightVersion;
  final ValueListenable<String?>? epubLinkHighlight;
  final int pageStartOffset;
  final bool drawBackground;
  final bool drawContent;
  final Map<String, ui.Image> inlineImages;

  TextPagePainter({
    required this.page,
    required this.config,
    this.currentLineIndex = -1,
    this.selectionStartLine,
    this.selectionStartChar,
    this.selectionEndLine,
    this.selectionEndChar,
    this.selectionColor,
    this.backgroundImage,
    this.searchKeyword,
    this.searchHitStartOffset,
    this.searchHitEndOffset,
    this.searchHighlightVersion = 0,
    this.epubLinkHighlight,
    this.pageStartOffset = 0,
    this.drawBackground = true,
    this.drawContent = true,
    this.inlineImages = const {},
  }) : super(repaint: epubLinkHighlight);

  @override
  void paint(Canvas canvas, Size size) {
    if (drawBackground) {
      _drawBackground(canvas, size);
    }
    if (drawContent) {
      _drawPageContent(canvas, size);
    }
  }

  void _drawBackground(Canvas canvas, Size size) {
    if (config.useAppBackground) return;
    final backgroundColor =
        config.effectiveBackgroundColor == Colors.transparent &&
            backgroundImage == null
        ? Colors.white
        : config.effectiveBackgroundColor;
    if ((backgroundColor.a * 255).round() > 0 || backgroundImage == null) {
      final paint = Paint()..color = backgroundColor;
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);
    }

    if (!config.showNightModeColors && backgroundImage != null) {
      final img = backgroundImage!;
      final opacity = config.effectiveBackgroundImageOpacity;
      final scaleX = size.width / img.width;
      final scaleY = size.height / img.height;
      final scale = scaleX > scaleY ? scaleX : scaleY;
      final dstWidth = img.width * scale;
      final dstHeight = img.height * scale;
      final dstX = (size.width - dstWidth) / 2;
      final dstY = (size.height - dstHeight) / 2;
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromLTWH(dstX, dstY, dstWidth, dstHeight),
        Paint()
          ..colorFilter = ColorFilter.mode(
            Colors.white.withAlpha((opacity * 255).round()),
            BlendMode.modulate,
          ),
      );
    }
  }

  void _drawPageContent(Canvas canvas, Size size) {
    var currentY = config.pagePaddingVertical;
    final target = epubLinkHighlight?.value;
    final highlight = target == null
        ? null
        : page.highlightRangeForTarget(target);

    for (var i = 0; i < page.lines.length; i++) {
      final line = page.lines[i];
      currentY += line.topSpacing;
      if (highlight != null && i >= highlight.start && i < highlight.end) {
        var rect = Rect.fromLTWH(
          config.pagePaddingHorizontal + line.leftInset,
          currentY,
          line.layoutWidth ?? size.width - config.pagePaddingHorizontal * 2,
          line.lineHeight,
        );
        final markerRect = highlight.listMarker
            ? line.listMarkerRect(
                size.width,
                config.pagePaddingHorizontal,
                currentY,
              )
            : null;
        if (markerRect != null) rect = rect.expandToInclude(markerRect);
        canvas.drawRect(
          rect,
          Paint()..color = Colors.orange.withValues(alpha: 0.3),
        );
      }
      _drawLine(canvas, line, currentY, size.width, i == currentLineIndex);
      currentY += line.lineHeight;
    }
  }

  void _drawLine(
    Canvas canvas,
    TextLine line,
    double y,
    double pageWidth,
    bool isCurrentLine,
  ) {
    final marker = line.listMarker;
    if (marker != null) {
      final rect = line.listMarkerRect(
        pageWidth,
        config.pagePaddingHorizontal,
        y,
      )!;
      final painter = TextPainter(
        text: TextSpan(
          text: marker.text,
          style: TextStyle(
            fontSize: marker.fontSize,
            fontFamily: config.fontFamily.isEmpty ? null : config.fontFamily,
            fontWeight: config.fontBold ? FontWeight.bold : FontWeight.normal,
            fontStyle: config.fontItalic ? FontStyle.italic : FontStyle.normal,
            letterSpacing: config.letterSpacing,
            color: config.effectiveTextColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, rect.topLeft);
      painter.dispose();
    }
    if (line.isImage) {
      _drawImageLine(canvas, line, y, pageWidth);
    } else if (line.isTitle && line.titleLevel == 0) {
      _drawTitleLine(canvas, line, y, pageWidth);
    } else {
      _drawTextLine(canvas, line, y, pageWidth, isCurrentLine);
    }
  }

  void _drawImageLine(
    Canvas canvas,
    TextLine line,
    double y,
    double pageWidth,
  ) {
    final path = line.imagePath;
    final image = path == null ? null : inlineImages[path];
    if (image == null || line.imageWidth <= 0 || line.imageHeight <= 0) {
      return;
    }
    final sourceTopFraction = line.imageSourceTop.clamp(0.0, 1.0);
    final sourceHeightFraction = line.imageSourceHeight.clamp(
      0.0,
      1.0 - sourceTopFraction,
    );
    final sourceTop = image.height * sourceTopFraction;
    final sourceHeight = image.height * sourceHeightFraction;
    if (sourceHeight <= 0) return;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, sourceTop, image.width.toDouble(), sourceHeight),
      line.imageRect(pageWidth, config.pagePaddingHorizontal, y),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  void _drawTitleLine(
    Canvas canvas,
    TextLine line,
    double y,
    double pageWidth,
  ) {
    final x = (pageWidth - line.lineWidth) / 2;
    _drawLineText(canvas, line, x, y, config.fontSize * 1.2, true);
  }

  void _drawTextLine(
    Canvas canvas,
    TextLine line,
    double y,
    double pageWidth,
    bool isCurrentLine,
  ) {
    final contentWidth = pageWidth - config.pagePaddingHorizontal * 2;
    final lineWidth = line.lineWidth;
    final left = config.pagePaddingHorizontal;
    final x = line.leftInPage(pageWidth, left);

    if (line.usesCharacterGeometry) {
      final positions = line.characterLefts(contentWidth);
      final lineIndex = page.lines.indexOf(line);
      final selection = _getSelectionForLine(lineIndex);
      final keyword = searchKeyword?.toLowerCase();
      final matches = <int>{};
      final hitRange = _searchRangeForLine(line);
      if (keyword != null && keyword.isNotEmpty && hitRange != null) {
        final start = line.charIndexForUtf16(hitRange.start);
        final end = line.charIndexForUtf16(hitRange.end, roundUp: true);
        matches.addAll(List.generate(end - start, (i) => start + i));
      } else if (keyword != null && keyword.isNotEmpty) {
        final text = line.lineText.toLowerCase();
        var start = 0;
        while ((start = text.indexOf(keyword, start)) >= 0) {
          final absolute =
              line.startOffset +
              start -
              (line.titleLevel == 0
                  ? _syntheticIndentLength(line.lineText)
                  : 0);
          if (searchHitStartOffset == null ||
              absolute >= searchHitStartOffset! &&
                  (searchHitEndOffset == null ||
                      absolute + keyword.length <= searchHitEndOffset!)) {
            final first = line.charIndexForUtf16(start);
            final last = line.charIndexForUtf16(
              start + keyword.length,
              roundUp: true,
            );
            matches.addAll(List.generate(last - first, (i) => first + i));
          }
          start += keyword.length;
        }
      }
      for (var i = 0; i < line.chars.length; i++) {
        final selected =
            selectionColor != null &&
            _isLineInSelection(lineIndex) &&
            i >= selection.$1 &&
            i < selection.$2;
        if (selected || matches.contains(i)) {
          canvas.drawRect(
            line.characterRect(i, positions).shift(Offset(x, y)),
            Paint()
              ..color = selected
                  ? selectionColor!
                  : Colors.orange.withValues(alpha: .6),
          );
        }
      }
      // Highlight every character before drawing grouped footnote bubbles.
      for (var i = 0; i < line.chars.length; i++) {
        final char = line.chars[i];
        final charY = y + line.characterTop(char);
        if (char.inlineImage != null) {
          final image = inlineImages[char.inlineImage!.path];
          if (image != null) {
            canvas.drawImageRect(
              image,
              Rect.fromLTWH(
                0,
                0,
                image.width.toDouble(),
                image.height.toDouble(),
              ),
              line.characterRect(i, positions).shift(Offset(x, y)),
              Paint()..filterQuality = FilterQuality.medium,
            );
          }
        } else if (char.isLink && char.isSuperscript) {
          final start = i;
          while (i + 1 < line.chars.length &&
              line.chars[i + 1].isSuperscript &&
              line.chars[i + 1].linkTarget == char.linkTarget) {
            i++;
          }
          final chars = line.chars.sublist(start, i + 1);
          _drawSuperscriptLinkRunAt(
            canvas,
            SuperscriptLinkRun(
              chars: chars,
              startX: 0,
              width: chars.fold(0.0, (sum, c) => sum + c.width),
            ),
            x + positions[start],
            charY,
            char.headingFontSize == null
                ? config.fontSize
                : char.headingFontSize! / .72,
          );
        } else {
          _drawTextCharRun(
            canvas,
            [char],
            x + positions[i],
            charY,
            char.headingFontSize ?? config.fontSize,
          );
        }
      }
      return;
    }

    final shouldJustify =
        line.alignment == TextLineAlignment.justify ||
        (line.alignment == TextLineAlignment.left &&
            !line.isEpubStyled &&
            config.enableJustify);
    if (!line.isParagraphEnd && shouldJustify && lineWidth < contentWidth) {
      _drawJustifiedLine(canvas, line, x, y, contentWidth);
    } else {
      _drawLineText(canvas, line, x, y, config.fontSize, false);
    }
  }

  void _drawLineText(
    Canvas canvas,
    TextLine line,
    double x,
    double y,
    double fontSize,
    bool isTitle,
  ) {
    if (line.chars.isEmpty) return;

    final spans = <TextSpan>[];
    var runStart = 0;
    while (runStart < line.chars.length) {
      final style = line.chars[runStart];
      var runEnd = runStart + 1;
      while (runEnd < line.chars.length &&
          line.chars[runEnd].isBold == style.isBold &&
          line.chars[runEnd].isItalic == style.isItalic &&
          line.chars[runEnd].isLink == style.isLink &&
          line.chars[runEnd].isSuperscript == style.isSuperscript) {
        runEnd++;
      }
      final runChars = line.chars.sublist(runStart, runEnd);
      final runText = runChars.map((c) => c.char).join();
      spans.add(
        TextSpan(
          text: runText,
          style: TextStyle(
            fontSize: style.isSuperscript ? fontSize * 0.72 : fontSize,
            color: style.isSuperscript
                ? Colors.transparent
                : style.isLink
                ? const Color(0xFFFF6B22)
                : config.effectiveTextColor,
            fontFamily: config.fontFamily.isNotEmpty ? config.fontFamily : null,
            letterSpacing: config.letterSpacing,
            fontWeight: (style.isBold || config.fontBold)
                ? FontWeight.bold
                : FontWeight.normal,
            fontStyle: (style.isItalic || config.fontItalic)
                ? FontStyle.italic
                : FontStyle.normal,
            decoration: style.isLink && !style.isSuperscript
                ? TextDecoration.underline
                : null,
          ),
        ),
      );
      runStart = runEnd;
    }

    final tp = TextPainter(
      text: TextSpan(children: spans),
      textDirection: TextDirection.ltr,
    )..layout();

    if (selectionColor != null && page.lines.isNotEmpty) {
      final lineIndex = page.lines.indexOf(line);
      if (lineIndex >= 0 && _isLineInSelection(lineIndex)) {
        final (selStart, selEnd) = _getSelectionForLine(lineIndex);
        if (selStart < selEnd && selEnd <= line.charCount) {
          final sel = TextSelection(
            baseOffset: line.utf16OffsetForChar(selStart),
            extentOffset: line.utf16OffsetForChar(selEnd),
          );
          final boxes = tp.getBoxesForSelection(sel);
          for (final box in boxes) {
            canvas.drawRect(
              Rect.fromLTWH(
                x + box.left,
                y + box.top,
                box.right - box.left,
                box.bottom - box.top,
              ),
              Paint()..color = selectionColor!,
            );
          }
        }
      }
    }

    if (!isTitle && searchKeyword != null && searchKeyword!.isNotEmpty) {
      final lineText = line.lineText;
      final lowerLine = lineText.toLowerCase();
      final lowerKey = searchKeyword!.toLowerCase();

      if (searchHitStartOffset != null && searchHitEndOffset != null) {
        final hit = _searchRangeForLine(line)!;
        if (!hit.isCollapsed) {
          final sel = TextSelection(
            baseOffset: hit.start,
            extentOffset: hit.end,
          );
          final boxes = tp.getBoxesForSelection(sel);
          for (final box in boxes) {
            canvas.drawRect(
              Rect.fromLTWH(
                x + box.left,
                y + box.top,
                box.right - box.left,
                box.bottom - box.top,
              ),
              Paint()..color = Colors.orange.withValues(alpha: 0.6),
            );
          }
        }
      } else {
        var searchStart = 0;
        while (true) {
          final idx = lowerLine.indexOf(lowerKey, searchStart);
          if (idx == -1) break;
          final sel = TextSelection(
            baseOffset: idx,
            extentOffset: idx + searchKeyword!.length,
          );
          final boxes = tp.getBoxesForSelection(sel);
          for (final box in boxes) {
            canvas.drawRect(
              Rect.fromLTWH(
                x + box.left,
                y + box.top,
                box.right - box.left,
                box.bottom - box.top,
              ),
              Paint()..color = Colors.orange.withValues(alpha: 0.4),
            );
          }
          searchStart = idx + searchKeyword!.length;
        }
      }
    }

    if (line.chars.any((char) => char.isLink && char.isSuperscript)) {
      // 注号占用的布局宽度可能大于 TextPainter 对隐藏上标字符的原始宽度。
      // 直接 paint 整行会让后续正文仍然绘制在原位置，导致注号和正文重叠。
      // 这里按布局后的 TextChar 宽度分段绘制，确保视觉位置与命中区域一致。
      _drawPositionedLineText(canvas, line, x, y, fontSize);
    } else {
      tp.paint(canvas, Offset(x, y));
    }
  }

  /// Search supplies chapter-relative UTF-16 offsets. Intersect
  /// them with each final line, including when a long word spans pages.
  TextRange? _searchRangeForLine(TextLine line) {
    if (searchHitStartOffset == null || searchHitEndOffset == null) return null;
    final indent = line.titleLevel == 0
        ? _syntheticIndentLength(line.lineText)
        : 0;
    final start = (searchHitStartOffset! - line.startOffset + indent).clamp(
      indent,
      line.lineText.length,
    );
    final end = (searchHitEndOffset! - line.startOffset + indent).clamp(
      start,
      line.lineText.length,
    );
    return TextRange(start: start, end: end);
  }

  void _drawPositionedLineText(
    Canvas canvas,
    TextLine line,
    double x,
    double y,
    double fontSize,
  ) {
    var currentX = x;
    var index = 0;
    while (index < line.chars.length) {
      final char = line.chars[index];
      if (char.isLink && char.isSuperscript) {
        final target = char.linkTarget;
        final runStart = index;
        while (index < line.chars.length &&
            line.chars[index].isLink &&
            line.chars[index].isSuperscript &&
            line.chars[index].linkTarget == target) {
          index++;
        }
        final runChars = line.chars.sublist(runStart, index);
        final runWidth = runChars.fold<double>(
          0,
          (sum, item) => sum + item.width,
        );
        _drawSuperscriptLinkRunAt(
          canvas,
          SuperscriptLinkRun(chars: runChars, startX: 0, width: runWidth),
          currentX,
          y,
          fontSize,
        );
        currentX += runWidth;
        continue;
      }

      final styleSuperscript = char.isSuperscript;
      var runEnd = index + 1;
      while (runEnd < line.chars.length) {
        final next = line.chars[runEnd];
        if (next.isLink && next.isSuperscript) break;
        if (next.isBold != char.isBold ||
            next.isItalic != char.isItalic ||
            next.isLink != char.isLink ||
            next.isSuperscript != styleSuperscript) {
          break;
        }
        runEnd++;
      }
      final runChars = line.chars.sublist(index, runEnd);
      currentX += _drawTextCharRun(canvas, runChars, currentX, y, fontSize);
      index = runEnd;
    }
  }

  double _drawTextCharRun(
    Canvas canvas,
    List<TextChar> chars,
    double x,
    double y,
    double fontSize,
  ) {
    if (chars.isEmpty) return 0;
    final style = chars.first;
    final textPainter = TextPainter(
      text: TextSpan(
        text: chars.map((item) => item.char).join(),
        style: TextStyle(
          fontSize:
              style.headingFontSize ??
              style.bodyFontSize ??
              (style.isSuperscript ? fontSize * 0.72 : fontSize),
          color: style.isLink
              ? const Color(0xFFFF6B22)
              : config.effectiveTextColor,
          fontFamily: config.fontFamily.isNotEmpty ? config.fontFamily : null,
          letterSpacing: config.letterSpacing,
          fontWeight: style.headingWeight != null
              ? FontWeight.values[style.headingWeight! ~/ 100 - 1]
              : style.epubEmphasis != null
              ? FontWeight.values[style.epubEmphasis!.effectiveWeight(
                          enabled: true,
                          forceBold: config.fontBold,
                        ) ~/
                        100 -
                    1]
              : (style.isBold || config.fontBold)
              ? FontWeight.bold
              : FontWeight.normal,
          fontStyle: style.headingFontSize != null
              ? FontStyle.normal
              : (style.epubEmphasis?.effectiveItalic(
                      enabled: true,
                      forceItalic: config.fontItalic,
                    ) ??
                    (style.isItalic || config.fontItalic))
              ? FontStyle.italic
              : FontStyle.normal,
          decoration: style.isLink ? TextDecoration.underline : null,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, Offset(x, y));
    textPainter.dispose();
    return chars.fold<double>(0, (sum, item) => sum + item.width);
  }

  void _drawSuperscriptLinkRunAt(
    Canvas canvas,
    SuperscriptLinkRun run,
    double startX,
    double y,
    double fontSize,
  ) {
    final char = run.chars.first;
    if (char.epubEmphasis != null) {
      final glyphWidth = run.chars.fold<double>(
        0,
        (v, c) => v + (c.glyphWidth ?? c.width),
      );
      final glyphHeight = run.chars
          .map((c) => c.height)
          .reduce((a, b) => a > b ? a : b);
      final markerWidth =
          run.width - superscriptLinkLeadingGap - superscriptLinkTrailingGap;
      final markerHeight = glyphHeight + 2;
      final drawY = y;
      final center = Offset(
        startX + superscriptLinkLeadingGap + markerWidth / 2,
        drawY + glyphHeight / 2,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center,
            width: markerWidth,
            height: markerHeight,
          ),
          Radius.circular(markerHeight / 2),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xFFFF6B22),
      );
      var x = center.dx - glyphWidth / 2;
      for (final c in run.chars) {
        _drawTextCharRun(canvas, [c], x, drawY, fontSize);
        x += c.glyphWidth ?? c.width;
      }
      return;
    }
    final charFontSize = fontSize * 0.72;
    final drawY = y - fontSize * 0.12;
    final textPainter = TextPainter(
      text: TextSpan(
        text: run.text,
        style: TextStyle(
          fontSize: charFontSize,
          color: const Color(0xFFFF6B22),
          fontFamily: config.fontFamily.isNotEmpty ? config.fontFamily : null,
          letterSpacing: config.letterSpacing,
          fontWeight: (char.isBold || config.fontBold)
              ? FontWeight.bold
              : FontWeight.normal,
          fontStyle: (char.isItalic || config.fontItalic)
              ? FontStyle.italic
              : FontStyle.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final markerHeight = textPainter.height + 2 > charFontSize + 1
        ? textPainter.height + 2
        : charFontSize + 1;
    final markerWidth = textPainter.width + 4 > markerHeight
        ? textPainter.width + 4
        : markerHeight;
    final center = Offset(
      startX + superscriptLinkLeadingGap + markerWidth / 2,
      drawY + textPainter.height / 2,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center,
          width: markerWidth,
          height: markerHeight,
        ),
        Radius.circular(markerHeight / 2),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFFFF6B22),
    );
    textPainter.paint(
      canvas,
      Offset(
        center.dx - textPainter.width / 2,
        center.dy - textPainter.height / 2,
      ),
    );
  }

  int _syntheticIndentLength(String text) {
    var count = 0;
    while (count < text.length && text[count] == '\u3000') {
      count++;
    }
    return count >= 2 ? 2 : 0;
  }

  bool _isLineInSelection(int lineIndex) {
    if (selectionStartLine == null || selectionEndLine == null) return false;
    final s = selectionStartLine!;
    final e = selectionEndLine!;
    return (s <= lineIndex && lineIndex <= e) ||
        (e <= lineIndex && lineIndex <= s);
  }

  (int, int) _getSelectionForLine(int lineIndex) {
    if (selectionStartLine == null || selectionEndLine == null) return (0, 0);
    final sLine = selectionStartLine!;
    final eLine = selectionEndLine!;
    final sChar = selectionStartChar ?? 0;
    final eChar = selectionEndChar ?? 0;

    if (sLine == eLine) {
      return sChar < eChar ? (sChar, eChar) : (eChar, sChar);
    }
    if (lineIndex == sLine) {
      return sLine < eLine
          ? (sChar, page.lines[lineIndex].charCount)
          : (0, sChar);
    }
    if (lineIndex == eLine) {
      return sLine < eLine
          ? (0, eChar)
          : (eChar, page.lines[lineIndex].charCount);
    }
    return (0, page.lines[lineIndex].charCount);
  }

  void _drawJustifiedLine(
    Canvas canvas,
    TextLine line,
    double x,
    double y,
    double contentWidth,
  ) {
    final spaceCount = line.chars.where((c) => c.isSpace).length;
    if (spaceCount == 0) {
      if (line.chars.any((char) => char.isLink && char.isSuperscript)) {
        _drawPositionedLineText(canvas, line, x, y, config.fontSize);
      } else {
        _drawLineText(canvas, line, x, y, config.fontSize, false);
      }
      return;
    }

    final positions = line.characterLefts(contentWidth, justify: true);
    final lineIndex = page.lines.indexOf(line);
    final selection = _getSelectionForLine(lineIndex);
    final hit = searchKeyword?.isNotEmpty == true
        ? _searchRangeForLine(line)
        : null;
    final hitStart = hit == null ? 0 : line.charIndexForUtf16(hit.start);
    final hitEnd = hit == null
        ? 0
        : line.charIndexForUtf16(hit.end, roundUp: true);
    for (var i = 0; i < line.chars.length; i++) {
      final selected =
          selectionColor != null &&
          _isLineInSelection(lineIndex) &&
          i >= selection.$1 &&
          i < selection.$2;
      if (selected || hit != null && i >= hitStart && i < hitEnd) {
        canvas.drawRect(
          line.characterRect(i, positions).shift(Offset(x, y)),
          Paint()
            ..color = selected
                ? selectionColor!
                : Colors.orange.withValues(alpha: .6),
        );
      }
    }
    if (line.chars.any((char) => char.isLink && char.isSuperscript)) {
      _drawPositionedJustifiedLine(canvas, line, x, y, contentWidth);
      return;
    }

    for (var i = 0; i < line.chars.length; i++) {
      final char = line.chars[i];
      if (!char.isSpace) {
        _drawSingleChar(
          canvas,
          char.char,
          x + positions[i],
          y,
          config.fontSize,
          isBold: char.isBold,
          isItalic: char.isItalic,
        );
      }
    }
  }

  void _drawPositionedJustifiedLine(
    Canvas canvas,
    TextLine line,
    double x,
    double y,
    double contentWidth,
  ) {
    final spaceCount = line.chars.where((c) => c.isSpace).length;
    final extraSpacePerWord = spaceCount == 0
        ? 0.0
        : (contentWidth - line.lineWidth) / spaceCount;
    var currentX = x;
    var index = 0;
    while (index < line.chars.length) {
      final char = line.chars[index];
      if (char.isLink && char.isSuperscript) {
        final start = index;
        final target = char.linkTarget;
        while (index < line.chars.length &&
            line.chars[index].isLink &&
            line.chars[index].isSuperscript &&
            line.chars[index].linkTarget == target) {
          index++;
        }
        final runChars = line.chars.sublist(start, index);
        final runWidth = runChars.fold<double>(
          0,
          (sum, item) => sum + item.width,
        );
        _drawSuperscriptLinkRunAt(
          canvas,
          SuperscriptLinkRun(chars: runChars, startX: 0, width: runWidth),
          currentX,
          y,
          config.fontSize,
        );
        currentX += runWidth;
        continue;
      }
      if (char.isSpace) {
        currentX += char.width + extraSpacePerWord;
        index++;
      } else {
        final runStart = index;
        var runEnd = index + 1;
        while (runEnd < line.chars.length) {
          final next = line.chars[runEnd];
          if (next.isSpace || next.isLink && next.isSuperscript) break;
          if (next.isBold != char.isBold ||
              next.isItalic != char.isItalic ||
              next.isLink != char.isLink ||
              next.isSuperscript != char.isSuperscript) {
            break;
          }
          runEnd++;
        }
        final runChars = line.chars.sublist(runStart, runEnd);
        currentX += _drawTextCharRun(
          canvas,
          runChars,
          currentX,
          y,
          config.fontSize,
        );
        index = runEnd;
      }
    }
  }

  void _drawSingleChar(
    Canvas canvas,
    String char,
    double x,
    double y,
    double fontSize, {
    bool isBold = false,
    bool isItalic = false,
    Color? color,
    TextDecoration? decoration,
  }) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: char,
        style: TextStyle(
          fontSize: fontSize,
          color: color ?? config.effectiveTextColor,
          fontFamily: config.fontFamily.isNotEmpty ? config.fontFamily : null,
          letterSpacing: config.letterSpacing,
          fontWeight: (isBold || config.fontBold)
              ? FontWeight.bold
              : FontWeight.normal,
          fontStyle: (isItalic || config.fontItalic)
              ? FontStyle.italic
              : FontStyle.normal,
          decoration: decoration,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, Offset(x, y));
  }

  @override
  bool shouldRepaint(covariant TextPagePainter oldDelegate) {
    return oldDelegate.page != page ||
        oldDelegate.config != config ||
        oldDelegate.currentLineIndex != currentLineIndex ||
        oldDelegate.selectionStartLine != selectionStartLine ||
        oldDelegate.selectionStartChar != selectionStartChar ||
        oldDelegate.selectionEndLine != selectionEndLine ||
        oldDelegate.selectionEndChar != selectionEndChar ||
        oldDelegate.selectionColor != selectionColor ||
        oldDelegate.backgroundImage != backgroundImage ||
        oldDelegate.searchKeyword != searchKeyword ||
        oldDelegate.searchHitStartOffset != searchHitStartOffset ||
        oldDelegate.searchHitEndOffset != searchHitEndOffset ||
        oldDelegate.searchHighlightVersion != searchHighlightVersion ||
        oldDelegate.epubLinkHighlight != epubLinkHighlight ||
        oldDelegate.pageStartOffset != pageStartOffset ||
        oldDelegate.drawBackground != drawBackground ||
        oldDelegate.drawContent != drawContent;
  }
}
