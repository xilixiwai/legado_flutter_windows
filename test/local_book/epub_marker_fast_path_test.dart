import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';

void main() {
  test('普通跨度与原逐UTF16实现一致，包含全部标记、嵌套、破损和未知串', () {
    final tokens = <String>[
      '',
      '普通正文𠮷😀',
      '\n',
      '\r\n',
      '\uD800',
      '\uDC00',
      '[',
      '[[',
      '[[[',
      '[[unknown]]',
      '[[LEGADO_EPUB_EM|broken]]',
      '[[LEGADO_EPUB_ANCHOR|%broken]]',
      '[[/LEGADO_EPUB_SCRIPT]]',
      EpubAnchorMarker.encode('注', documentPath: 'a.xhtml'),
      EpubLinkMarker.encodeOpen('a.xhtml#x'),
      EpubLinkMarker.close,
      EpubEmphasisMarker.encode(const EpubEmphasis(weight: 700), '粗体𠮷'),
      EpubScriptMarker.encode(
        const EpubScript(
          fontSize: EpubHeadingLength(em: .75),
          shift: EpubBaselineShift(em: .3),
        ),
        '上标',
      ),
      EpubHeadingRunMarker.encode(const EpubHeadingTypography(), '标题'),
      EpubImageMarker.encodeInline(
        const EpubImageMarker(path: 'a/b.png', width: 20, height: 10),
      ),
      EpubParagraphMarker.encode('center', '段落'),
    ];
    final random = Random(103199);
    for (var i = 0; i < 2500; i++) {
      final text = List.generate(
        1 + random.nextInt(50),
        (_) => tokens[random.nextInt(tokens.length)],
      ).join();
      expect(
        EpubContentMarker.stripForDisplay(text),
        text.split('\n').map(_legacyStripLine).join('\n'),
        reason: 'fixed seed case $i',
      );
    }
    final longText = '正文𠮷😀a' * 200000;
    expect(EpubContentMarker.stripForDisplay(longText), longText);
  });
}

// Frozen 1.0.103 implementation, intentionally independent of the fast path.
String _legacyStripLine(String line) {
  final block = EpubParagraphMarker.tryParse(line);
  final text = block?.text ?? line;
  final result = StringBuffer();
  var index = 0;

  while (index < text.length) {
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
    if (text.startsWith('[[LEGADO_EPUB_ANCHOR|', index)) {
      final markerLength = EpubAnchorMarker.prefixLength(text.substring(index));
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
