import 'package:legado_windows/model/local_book/txt_parser.dart';

// Expected coordinates come from source code units, never the production
// decoder or scanner. All headings are separated by more than 300 raw bytes.
class Utf16StreamFixture {
  final TextEncodingType encoding;
  final bool bom;
  final List<String> parts;
  final List<String> titles;

  const Utf16StreamFixture(this.encoding, this.bom, this.parts, this.titles);

  factory Utf16StreamFixture.bodyBoundary({
    required TextEncodingType encoding,
    required bool bom,
    required String newline,
    List<int> pairByteStarts = const [65534],
    String boundaryText = '𠀀',
  }) {
    final parts = <String>[];
    final titles = <String>[];
    var consumed = bom ? 2 : 0;
    for (var i = 0; i <= pairByteStarts.length; i++) {
      final title = '第${i + 1}章 落点$i';
      titles.add(title);
      // U+010A/U+0A00 contain a 0A byte without being an aligned LF.
      final prefix = '$title$newline章内唯一标记$i😀。Ċ਀$newline';
      final String part;
      if (i < pairByteStarts.length) {
        final padding = (pairByteStarts[i] - consumed) ~/ 2 - prefix.length;
        assert(padding > 300);
        part = '$prefix${'甲' * padding}$boundaryText$newline';
      } else {
        part = '$prefix${'乙' * 180}$newline';
      }
      parts.add(part);
      consumed += part.length * 2;
    }
    return Utf16StreamFixture(encoding, bom, parts, titles);
  }

  factory Utf16StreamFixture.titleBoundary({
    required TextEncodingType encoding,
    required bool bom,
    required String newline,
  }) {
    const firstTitle = '第1章 起点';
    const secondTitle = '第2章 星𠀀光';
    final firstPrefix = '$firstTitle$newline';
    final firstUnits = (65534 - (bom ? 2 : 0)) ~/ 2 - secondTitle.indexOf('𠀀');
    final firstPart =
        '$firstPrefix${'甲' * (firstUnits - firstPrefix.length - newline.length)}$newline';
    return Utf16StreamFixture(
      encoding,
      bom,
      [firstPart, '$secondTitle$newline${'乙' * 180}$newline'],
      [firstTitle, secondTitle],
    );
  }

  String get text => parts.join();

  List<int> get starts {
    var start = 0;
    final result = <int>[];
    for (var i = 0; i < parts.length; i++) {
      result.add(start);
      start += parts[i].length * 2 + (i == 0 && bom ? 2 : 0);
    }
    return result;
  }

  List<int> get bytes => [
    if (bom)
      ...(encoding == TextEncodingType.utf16le ? [0xff, 0xfe] : [0xfe, 0xff]),
    for (final unit in text.codeUnits)
      ...(encoding == TextEncodingType.utf16le
          ? [unit & 255, unit >> 8]
          : [unit >> 8, unit & 255]),
  ];
}
