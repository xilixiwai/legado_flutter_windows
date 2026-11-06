import 'dart:convert';

/// Signed baseline displacement; positive values raise the glyph. Unlike the
/// heading length, percentages and unitless nonzero values are not accepted.
class EpubBaselineShift {
  final double em;
  final double px;
  const EpubBaselineShift({this.em = 0, this.px = 0});
  double resolve(double base) => em * base + px;
  EpubBaselineShift operator +(EpubBaselineShift other) =>
      EpubBaselineShift(em: em + other.em, px: px + other.px);
  static EpubBaselineShift fromLength(
    EpubHeadingLength length,
    double factor,
  ) => EpubBaselineShift(em: length.em * factor, px: length.px * factor);
  static EpubBaselineShift? parse(
    String value,
    EpubHeadingLength font,
    EpubHeadingLength root,
  ) {
    final m = RegExp(r'^([+-]?\d*\.?\d+)(em|rem|px|pt)$').firstMatch(value);
    if (m == null) return null;
    final n = double.parse(m[1]!);
    if (!n.isFinite) return null;
    return switch (m[2]) {
      'em' => fromLength(font, n),
      'rem' => fromLength(root, n),
      'pt' => EpubBaselineShift(px: n * 4 / 3),
      _ => EpubBaselineShift(px: n),
    };
  }
}

/// Only ordinary EPUB script runs carry local size and cumulative displacement.
/// Emphasis, links and footnote identity remain in their existing channels.
class EpubScript {
  final EpubHeadingLength fontSize;
  final EpubBaselineShift shift;
  const EpubScript({required this.fontSize, required this.shift});
}

class EpubScriptMarker {
  static const prefix = '[[LEGADO_EPUB_SCRIPT|';
  static const close = '[[/LEGADO_EPUB_SCRIPT]]';
  static String encode(EpubScript style, String text) {
    final m = RegExp(r'^(\s*)([\s\S]*?)(\s*)$').firstMatch(text)!;
    if (m[2]!.isEmpty) return text;
    final data = base64Url.encode(
      utf8.encode(
        jsonEncode([style.fontSize.toJson(), style.shift.em, style.shift.px]),
      ),
    );
    return '${m[1]}$prefix$data]]${m[2]}$close${m[3]}';
  }

  static ({EpubScript style, int length})? tryParseOpen(
    String text,
    int offset,
  ) {
    if (!text.startsWith(prefix, offset)) return null;
    final end = text.indexOf(']]', offset + prefix.length);
    if (end < 0) return null;
    try {
      final data =
          jsonDecode(
                utf8.decode(
                  base64Url.decode(text.substring(offset + prefix.length, end)),
                ),
              )
              as List;
      if (data.length != 3) return null;
      final em = (data[1] as num).toDouble();
      final px = (data[2] as num).toDouble();
      if (!em.isFinite || !px.isFinite) return null;
      return (
        style: EpubScript(
          fontSize: EpubHeadingLength.fromJson(data[0]),
          shift: EpubBaselineShift(em: em, px: px),
        ),
        length: end + 2 - offset,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Finite author emphasis, independent of heading sizes and spacing. Null means
/// no author value; 400/false represent an explicit or inherited CSS normal.
class EpubEmphasis {
  final int? weight;
  final bool? italic;
  const EpubEmphasis({this.weight, this.italic});
  bool get isEmpty => weight == null && italic == null;

  int effectiveWeight({required bool enabled, required bool forceBold}) {
    final value = enabled ? weight ?? 400 : 400;
    return forceBold && value < 700 ? 700 : value;
  }

  bool effectiveItalic({required bool enabled, required bool forceItalic}) =>
      forceItalic || enabled && (italic ?? false);
}

/// Leaf text runs use computed values, never an opening/closing style stack.
/// Keep edge whitespace outside markers so the converter's existing whitespace
/// normalization produces exactly the same visible character sequence.
class EpubEmphasisMarker {
  static const prefix = '[[LEGADO_EPUB_EM|';
  static const close = '[[/LEGADO_EPUB_EM]]';
  static String encode(EpubEmphasis style, String text) {
    if (style.isEmpty) return text;
    final match = RegExp(r'^(\s*)([\s\S]*?)(\s*)$').firstMatch(text)!;
    if (match[2]!.isEmpty) return text;
    final italic = style.italic == null
        ? ''
        : style.italic!
        ? '1'
        : '0';
    return '${match[1]}$prefix${style.weight ?? ''}|$italic]]${match[2]}$close${match[3]}';
  }

  static ({EpubEmphasis style, int length})? tryParseOpen(
    String text,
    int offset,
  ) {
    if (!text.startsWith(prefix, offset)) return null;
    final end = text.indexOf(']]', offset + prefix.length);
    if (end < 0) return null;
    final values = text.substring(offset + prefix.length, end).split('|');
    if (values.length != 2 || !const {'', '0', '1'}.contains(values[1])) {
      return null;
    }
    final weight = values[0].isEmpty ? null : int.tryParse(values[0]);
    if (values[0].isNotEmpty &&
        (weight == null || weight < 100 || weight > 900 || weight % 100 != 0)) {
      return null;
    }
    return (
      style: EpubEmphasis(
        weight: weight,
        italic: values[1].isEmpty ? null : values[1] == '1',
      ),
      length: end + 2 - offset,
    );
  }
}

/// Nonnegative heading/script lengths. em is already resolved against the
/// document ancestors and refers to the reader's base size; percent is a
/// fraction of the containing width (vertical CSS margins use that width).
class EpubHeadingLength {
  final double em;
  final double px;
  final double percent;
  const EpubHeadingLength({this.em = 0, this.px = 0, this.percent = 0});

  double resolve(double fontSize, [double width = 0]) =>
      em * fontSize + px + percent * width;

  EpubHeadingLength scaled(double factor) => EpubHeadingLength(
    em: em * factor,
    px: px * factor,
    percent: percent * factor,
  );

  List<double> toJson() => [em, px, percent];
  factory EpubHeadingLength.fromJson(dynamic value) {
    final parts = (value as List).cast<num>();
    if (parts.length != 3 || parts.any((v) => !v.isFinite || v < 0)) {
      throw const FormatException('Invalid heading length');
    }
    return EpubHeadingLength(
      em: parts[0].toDouble(),
      px: parts[1].toDouble(),
      percent: parts[2].toDouble(),
    );
  }

  static EpubHeadingLength? parse(
    String value, {
    required EpubHeadingLength font,
    EpubHeadingLength rootFont = const EpubHeadingLength(em: 1),
    bool percentageOfWidth = false,
  }) {
    final match = RegExp(r'^(\d*\.?\d+)(em|rem|px|pt|%)?$').firstMatch(value);
    if (match == null) return null;
    final number = double.parse(match[1]!);
    if (!number.isFinite) return null;
    return switch (match[2]) {
      'em' => font.scaled(number),
      'rem' => rootFont.scaled(number),
      'px' => EpubHeadingLength(px: number),
      'pt' => EpubHeadingLength(px: number * 4 / 3),
      '%' =>
        percentageOfWidth
            ? EpubHeadingLength(percent: number / 100)
            : font.scaled(number / 100),
      _ => number == 0 ? const EpubHeadingLength() : null,
    };
  }
}

/// The same computed typography travels from XHTML into measurement and paint.
/// It is never attached to ordinary body runs.
class EpubHeadingTypography {
  final EpubHeadingLength fontSize;
  final int weight;
  // A number inherits as a multiplier; a length inherits as a computed length.
  final double lineHeightFactor;
  final EpubHeadingLength? lineHeight;
  const EpubHeadingTypography({
    this.fontSize = const EpubHeadingLength(em: 1),
    this.weight = 400,
    this.lineHeightFactor = 1.2,
    this.lineHeight,
  });
  double height(double base) =>
      lineHeight?.resolve(base) ?? fontSize.resolve(base) * lineHeightFactor;
  Map<String, Object?> toJson() => {
    's': fontSize.toJson(),
    'w': weight,
    'lh': lineHeight?.toJson(),
    'lf': lineHeightFactor,
  };
  factory EpubHeadingTypography.fromJson(Map<String, dynamic> map) {
    final weight = map['w'] as int;
    final factor = (map['lf'] as num).toDouble();
    if (weight < 100 ||
        weight > 900 ||
        weight % 100 != 0 ||
        !factor.isFinite ||
        factor < 0) {
      throw const FormatException('Invalid heading typography');
    }
    return EpubHeadingTypography(
      fontSize: EpubHeadingLength.fromJson(map['s']),
      weight: weight,
      lineHeightFactor: factor,
      lineHeight: map['lh'] == null
          ? null
          : EpubHeadingLength.fromJson(map['lh']),
    );
  }
}

class EpubHeading {
  final int level;
  final Map<String, String> attributes;
  final String document;
  final EpubHeadingTypography typography;
  final EpubHeadingTypography? blockTypography;
  final EpubHeadingLength marginTop;
  final EpubHeadingLength marginBottom;
  final bool first;
  final bool last;
  const EpubHeading({
    required this.level,
    required this.attributes,
    required this.document,
    required this.typography,
    required this.marginTop,
    required this.marginBottom,
    this.first = true,
    this.last = true,
    this.blockTypography,
  });
  EpubHeading fragment({required bool first, required bool last}) =>
      EpubHeading(
        level: level,
        attributes: attributes,
        document: document,
        typography: typography,
        marginTop: marginTop,
        marginBottom: marginBottom,
        first: first,
        last: last,
        blockTypography: blockTypography,
      );
  EpubHeading forChildBlock(EpubHeadingTypography style) => EpubHeading(
    level: level,
    attributes: attributes,
    document: document,
    typography: typography,
    marginTop: marginTop,
    marginBottom: marginBottom,
    first: first,
    last: last,
    blockTypography: style,
  );
  String encode() => Uri.encodeComponent(
    jsonEncode({
      'v': 1,
      'level': level,
      'attrs': attributes,
      'doc': document,
      'type': typography.toJson(),
      'mt': marginTop.toJson(),
      'mb': marginBottom.toJson(),
      'first': first,
      'last': last,
      if (blockTypography != null) 'bt': blockTypography!.toJson(),
    }),
  );
  static EpubHeading? decode(String value) {
    try {
      final map =
          jsonDecode(Uri.decodeComponent(value)) as Map<String, dynamic>;
      final level = map['level'] as int;
      if (map['v'] != 1 || level < 1 || level > 6) return null;
      return EpubHeading(
        level: level,
        attributes: (map['attrs'] as Map).cast<String, String>(),
        document: map['doc'] as String,
        typography: EpubHeadingTypography.fromJson(
          map['type'] as Map<String, dynamic>,
        ),
        marginTop: EpubHeadingLength.fromJson(map['mt']),
        marginBottom: EpubHeadingLength.fromJson(map['mb']),
        first: map['first'] as bool,
        last: map['last'] as bool,
        blockTypography: map['bt'] == null
            ? null
            : EpubHeadingTypography.fromJson(map['bt'] as Map<String, dynamic>),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Only the converter emits these runs, and only inside h1-h6. Link markers
/// remain independent, including links that cross heading/block boundaries.
class EpubHeadingRunMarker {
  static const prefix = '[[LEGADO_EPUB_HEADING_RUN|';
  static const close = '[[/LEGADO_EPUB_HEADING_RUN]]';
  static String encode(EpubHeadingTypography style, String text) =>
      '$prefix${Uri.encodeComponent(jsonEncode(style.toJson()))}]]$text$close';
  static ({EpubHeadingTypography style, int length})? tryParseOpen(
    String text,
    int offset,
  ) {
    if (!text.startsWith(prefix, offset)) return null;
    final end = text.indexOf(']]', offset + prefix.length);
    if (end < 0) return null;
    try {
      final map =
          jsonDecode(
                Uri.decodeComponent(
                  text.substring(offset + prefix.length, end),
                ),
              )
              as Map<String, dynamic>;
      return (
        style: EpubHeadingTypography.fromJson(map),
        length: end + 2 - offset,
      );
    } catch (_) {
      return null;
    }
  }
}
