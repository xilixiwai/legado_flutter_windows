import 'dart:convert';
import 'epub_heading.dart';
import 'epub_list.dart';
export 'epub_list.dart';

/// Finite paragraph lengths, resolved to reader em / px / containing width.
/// Unlike heading lengths, text-indent may be negative.
class EpubParagraphLength {
  final double em, px, percent;
  const EpubParagraphLength({this.em = 0, this.px = 0, this.percent = 0});
  double resolve(double font, double width) => em * font + px + percent * width;
  bool get isZero => em == 0 && px == 0 && percent == 0;
  EpubParagraphLength operator +(EpubParagraphLength other) =>
      EpubParagraphLength(
        em: em + other.em,
        px: px + other.px,
        percent: percent + other.percent,
      );

  /// Convert percentages once against the parent's remaining width. The
  /// resulting expression is relative to the page content box, not its child.
  EpubParagraphLength within(
    EpubParagraphLength left,
    EpubParagraphLength right,
  ) => EpubParagraphLength(
    em: em - percent * (left.em + right.em),
    px: px - percent * (left.px + right.px),
    percent: percent * (1 - left.percent - right.percent),
  );
  List<double> toJson() => [em, px, percent];
  factory EpubParagraphLength.fromJson(dynamic value) {
    final v = (value as List).cast<num>();
    if (v.length != 3 || v.any((n) => !n.isFinite)) {
      throw const FormatException('Invalid paragraph length');
    }
    return EpubParagraphLength(
      em: v[0].toDouble(),
      px: v[1].toDouble(),
      percent: v[2].toDouble(),
    );
  }
  factory EpubParagraphLength.fromHeading(EpubHeadingLength value) =>
      EpubParagraphLength(em: value.em, px: value.px, percent: value.percent);
  static EpubParagraphLength? parse(
    String value, {
    EpubHeadingLength font = const EpubHeadingLength(em: 1),
    EpubHeadingLength rootFont = const EpubHeadingLength(em: 1),
  }) {
    final m = RegExp(
      r'^([+-]?)(\d*\.?\d+)(em|rem|px|pt|%)?$',
    ).firstMatch(value);
    if (m == null) return null;
    final parsed = EpubHeadingLength.parse(
      '${m[2]}${m[3] ?? ''}',
      font: font,
      rootFont: rootFont,
      percentageOfWidth: true,
    );
    if (parsed == null) return null;
    return EpubParagraphLength.fromHeading(parsed.scaled(m[1] == '-' ? -1 : 1));
  }
}

/// Paragraph geometry and finite list decoration; no inline typography.
class EpubParagraphStyle {
  bool get isEmpty =>
      left.isZero &&
      right.isZero &&
      indent == null &&
      lineHeight == null &&
      before.isEmpty &&
      after.isEmpty &&
      first &&
      listItem == null;
  final EpubParagraphLength left, right;
  final EpubParagraphLength? indent, lineHeight;
  final List<EpubParagraphLength> before, after;
  final bool first;
  final EpubListItem? listItem;
  const EpubParagraphStyle({
    this.left = const EpubParagraphLength(),
    this.right = const EpubParagraphLength(),
    this.indent,
    this.lineHeight,
    this.before = const [],
    this.after = const [],
    this.first = true,
    this.listItem,
  });
  EpubParagraphStyle withMargins({
    EpubParagraphLength? top,
    EpubParagraphLength? bottom,
  }) => EpubParagraphStyle(
    left: left,
    right: right,
    indent: indent,
    lineHeight: lineHeight,
    first: first,
    listItem: listItem,
    before: [...before, ?top],
    after: [...after, ?bottom],
  );
  String encode() => Uri.encodeComponent(
    jsonEncode({
      if (!left.isZero) 'l': left.toJson(),
      if (!right.isZero) 'r': right.toJson(),
      if (indent != null) 'i': indent!.toJson(),
      if (lineHeight != null) 'h': lineHeight!.toJson(),
      if (before.isNotEmpty) 't': before.map((v) => v.toJson()).toList(),
      if (after.isNotEmpty) 'b': after.map((v) => v.toJson()).toList(),
      if (!first) 'f': false,
      if (listItem != null) 'li': listItem!.toJson(),
    }),
  );
  static EpubParagraphStyle? decode(String value) {
    try {
      final m = jsonDecode(Uri.decodeComponent(value)) as Map<String, dynamic>;
      EpubParagraphLength? length(String key) =>
          m[key] == null ? null : EpubParagraphLength.fromJson(m[key]);
      List<EpubParagraphLength> margins(String key) =>
          (m[key] as List? ?? []).map(EpubParagraphLength.fromJson).toList();
      return EpubParagraphStyle(
        left: length('l') ?? const EpubParagraphLength(),
        right: length('r') ?? const EpubParagraphLength(),
        indent: length('i'),
        lineHeight: length('h'),
        before: margins('t'),
        after: margins('b'),
        first: m['f'] != false,
        listItem: m['li'] == null ? null : EpubListItem.fromJson(m['li']),
      );
    } catch (_) {
      return null;
    }
  }
}
