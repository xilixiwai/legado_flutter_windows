import 'dart:ui' show Rect;
import 'text_char.dart';
import '../../../model/local_book/epub_list.dart';

/// Measured generated decoration; excluded from chars, offsets and selection.
class TextListMarker {
  final String text;
  final double width, height, baseline, fontSize, leftInset;
  const TextListMarker(
    this.text,
    this.width,
    this.height,
    this.baseline,
    this.fontSize, [
    this.leftInset = 0,
  ]);
}

enum TextLineAlignment { left, center, right, justify }

class TextLine {
  final EpubListItem? listItem;
  final TextListMarker? listMarker;
  final List<TextChar> chars;
  final double lineHeight;
  final double lineWidth;
  final double top;
  final int startOffset;
  final bool isTitle;
  final bool isParagraphEnd;
  final bool isImage;
  final String? imagePath;
  final double imageWidth;
  final double imageHeight;
  final String? imageLinkTarget;

  /// Image source crop expressed as fractions of the decoded image.
  ///
  /// Long EPUB images may span multiple reader pages. Keeping the crop in
  /// normalized coordinates also works when the decoder downsizes a source
  /// image before painting it.
  final double imageSourceTop;
  final double imageSourceHeight;
  final double topSpacing;
  final TextLineAlignment alignment;
  final bool isEpubStyled;
  final int titleLevel;
  final double headingBaseline;
  final double? bodyBaseline;
  final double leftInset;
  final double? layoutWidth;
  bool get usesCharacterGeometry => titleLevel > 0 || bodyBaseline != null;

  const TextLine({
    required this.chars,
    this.listItem,
    this.listMarker,
    this.lineHeight = 0,
    this.lineWidth = 0,
    this.top = 0,
    this.startOffset = 0,
    this.isTitle = false,
    this.isParagraphEnd = false,
    this.isImage = false,
    this.imagePath,
    this.imageWidth = 0,
    this.imageHeight = 0,
    this.imageLinkTarget,
    this.imageSourceTop = 0,
    this.imageSourceHeight = 1,
    this.topSpacing = 0,
    this.alignment = TextLineAlignment.left,
    this.isEpubStyled = false,
    this.titleLevel = 0,
    this.headingBaseline = 0,
    this.bodyBaseline,
    this.leftInset = 0,
    this.layoutWidth,
  });

  String get lineText => chars.map((c) => c.char).join();

  /// Layout indices include image slots; copy/speech omit them after slicing.
  String plainTextRange([int start = 0, int? end]) {
    start = start.clamp(0, chars.length);
    return chars
        .sublist(start, (end ?? chars.length).clamp(start, chars.length))
        .where((c) => c.inlineImage == null)
        .map((c) => c.char)
        .join();
  }

  String get plainText => plainTextRange();

  int get charCount => chars.length;

  /// Selection uses measured character indices; chapter/search offsets remain
  /// UTF-16 code units. A supplementary scalar occupies one char and two units.
  int utf16OffsetForChar(int index) => chars
      .take(index.clamp(0, chars.length))
      .fold(0, (offset, char) => offset + char.char.length);

  int charIndexForUtf16(int offset, {bool roundUp = false}) {
    var units = 0;
    for (var i = 0; i < chars.length; i++) {
      if (offset <= units) return i;
      units += chars[i].char.length;
      if (offset < units) return roundUp ? i + 1 : i;
    }
    return chars.length;
  }

  bool get isEmpty => chars.isEmpty;

  Rect imageRect(double pageWidth, double padding, double y) =>
      Rect.fromLTWH(leftInPage(pageWidth, padding), y, imageWidth, imageHeight);

  Rect? listMarkerRect(double pageWidth, double padding, double y) {
    final marker = listMarker;
    if (marker == null) return null;
    final baseline =
        bodyBaseline ?? (titleLevel > 0 ? headingBaseline : marker.baseline);
    return Rect.fromLTWH(
      padding + marker.leftInset - marker.fontSize * .5 - marker.width,
      y + baseline - marker.baseline,
      marker.width,
      marker.height,
    );
  }

  double leftInPage(double pageWidth, double padding) {
    if (isTitle && titleLevel == 0) return (pageWidth - lineWidth) / 2;
    final width = layoutWidth ?? pageWidth - padding * 2;
    return padding +
        leftInset +
        switch (alignment) {
          TextLineAlignment.center => (width - lineWidth).clamp(0.0, width) / 2,
          TextLineAlignment.right => (width - lineWidth).clamp(0.0, width),
          _ => 0.0,
        };
  }

  /// Shared by painting, selection and link hit testing. Plain text callers
  /// pass the user's justification setting; EPUB retains author alignment.
  List<double> characterLefts(double availableWidth, {bool justify = false}) {
    availableWidth = layoutWidth ?? availableWidth;
    final spaces = chars.where((c) => c.isSpace).length;
    final extra =
        (justify || alignment == TextLineAlignment.justify) &&
            !isParagraphEnd &&
            spaces > 0 &&
            availableWidth > lineWidth
        ? (availableWidth - lineWidth) / spaces
        : 0.0;
    var x = 0.0;
    return [
      for (final char in chars)
        (() {
          final left = x;
          x += char.width + (char.isSpace ? extra : 0);
          return left;
        })(),
    ];
  }

  /// Include a justified space's expansion in selection and link hit bounds.
  double characterRight(int index, List<double> positions) =>
      index + 1 < positions.length
      ? positions[index + 1]
      : positions[index] + chars[index].width;

  double characterTop(TextChar char) =>
      (bodyBaseline ?? headingBaseline) -
      (char.bodyBaseline ?? char.headingBaseline) -
      char.baselineShift;

  /// Shared final geometry for paint highlights and pointer hit testing.
  Rect characterRect(int index, List<double> positions) {
    final char = chars[index];
    // Retain the footnote's established full-line click target. Its reserved
    // box is shared by selection and hit testing; its bubble ink fits inside.
    final bubble = bodyBaseline != null && char.isSuperscript && char.isLink;
    return Rect.fromLTRB(
      positions[index],
      bubble ? 0 : characterTop(char),
      characterRight(index, positions),
      bubble ? lineHeight : characterTop(char) + char.height,
    );
  }

  TextLine copyWith({
    EpubListItem? listItem,
    TextListMarker? listMarker,
    double? bodyBaseline,
    double? headingBaseline,
    List<TextChar>? chars,
    double? lineHeight,
    double? lineWidth,
    double? top,
    int? startOffset,
    bool? isTitle,
    bool? isParagraphEnd,
    bool? isImage,
    String? imagePath,
    double? imageWidth,
    double? imageHeight,
    double? imageSourceTop,
    double? imageSourceHeight,
    double? topSpacing,
    TextLineAlignment? alignment,
    bool? isEpubStyled,
  }) {
    return TextLine(
      listItem: listItem ?? this.listItem,
      listMarker: listMarker ?? this.listMarker,
      chars: chars ?? this.chars,
      lineHeight: lineHeight ?? this.lineHeight,
      lineWidth: lineWidth ?? this.lineWidth,
      top: top ?? this.top,
      startOffset: startOffset ?? this.startOffset,
      isTitle: isTitle ?? this.isTitle,
      isParagraphEnd: isParagraphEnd ?? this.isParagraphEnd,
      isImage: isImage ?? this.isImage,
      imagePath: imagePath ?? this.imagePath,
      imageWidth: imageWidth ?? this.imageWidth,
      imageHeight: imageHeight ?? this.imageHeight,
      imageLinkTarget: imageLinkTarget,
      imageSourceTop: imageSourceTop ?? this.imageSourceTop,
      imageSourceHeight: imageSourceHeight ?? this.imageSourceHeight,
      topSpacing: topSpacing ?? this.topSpacing,
      alignment: alignment ?? this.alignment,
      isEpubStyled: isEpubStyled ?? this.isEpubStyled,
      titleLevel: titleLevel,
      headingBaseline: headingBaseline ?? this.headingBaseline,
      bodyBaseline: bodyBaseline ?? this.bodyBaseline,
      leftInset: leftInset,
      layoutWidth: layoutWidth,
    );
  }

  @override
  String toString() => 'TextLine(text: $lineText, height: $lineHeight)';
}
