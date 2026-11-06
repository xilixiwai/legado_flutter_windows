import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/model/local_book/epub_document_context.dart';
import 'package:legado_windows/model/local_book/epub_style_resolver.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';

EpubStyleResolver resolve(String body, [String css = '']) => EpubStyleResolver(
  EpubDocumentContext(
    'a.xhtml',
    '<html><head><style>$css</style></head><body>$body</body></html>',
  ),
  Archive(),
);
EpubEmphasis style(EpubStyleResolver r, String id) =>
    r.computedStyleFor(r.context.document.getElementById(id)!).emphasis;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'semantic emphasis, combined nesting, explicit normal and sibling recovery',
    () {
      final r = resolve(
        '<p id="plain">p<b id="b">b<i id="bi">bi<span id="reset" style="font-weight:normal;font-style:normal">reset<em id="em">em</em></span><span id="restore">bi</span></i></b><strong id="strong">s</strong><span id="after">plain</span></p>',
      );
      expect(style(r, 'plain').isEmpty, isTrue);
      expect(style(r, 'b').weight, 700);
      expect(style(r, 'bi').italic, isTrue);
      expect(style(r, 'bi').weight, 700);
      expect(style(r, 'reset').weight, 400);
      expect(style(r, 'reset').italic, isFalse);
      expect(style(r, 'em').weight, 400);
      expect(style(r, 'em').italic, isTrue);
      expect(style(r, 'restore').weight, 700);
      expect(style(r, 'restore').italic, isTrue);
      expect(style(r, 'strong').weight, 700);
      expect(style(r, 'after').isEmpty, isTrue);
    },
  );
  test(
    'CSS numeric weights, cascade and inherited resets override semantic defaults',
    () {
      for (var weight = 100; weight <= 900; weight += 100) {
        final r = resolve(
          '<b id="x" style="font-weight:normal"><i id="i">x</i><span id="u" style="font-weight:unset">u</span><span id="n" style="font-weight:initial;font-style:initial">n</span></b>',
          '#x{font-weight:$weight!important;font-style:oblique}i{font-style:normal}',
        );
        expect(style(r, 'x').weight, weight);
        expect(style(r, 'x').italic, isTrue);
        expect(style(r, 'i').weight, weight);
        expect(style(r, 'i').italic, isFalse);
        expect(style(r, 'u').weight, weight);
        expect(style(r, 'n').weight, 400);
        expect(style(r, 'n').italic, isFalse);
      }
      final r = resolve(
        '<div style="font-weight:300;font-style:italic"><p id="b" style="font-weight:bolder">b</p><p id="l" style="font-weight:lighter">l</p></div>',
      );
      expect(style(r, 'b').weight, 400);
      expect(style(r, 'l').weight, 100);
      expect(style(r, 'l').italic, isTrue);
    },
  );
  test('finite marker roundtrip preserves whitespace and literal markup', () {
    const em = EpubEmphasis(weight: 800, italic: true);
    final raw = EpubEmphasisMarker.encode(em, '  <b>literal</b> * text \n ');
    expect(
      EpubContentMarker.stripForDisplay(raw),
      '  <b>literal</b> * text \n ',
    );
    final runs = parseStyledContent(raw);
    expect(runs.map((s) => s.text).join(), '  <b>literal</b> * text \n ');
    expect(runs.where((s) => s.emphasis != null).single.emphasis!.weight, 800);
    expect(
      EpubEmphasisMarker.tryParseOpen('[[LEGADO_EPUB_EM|950|1]]x', 0),
      isNull,
    );
  });
  test(
    'body emphasis survives links, paragraphs, wraps, anchors and search offsets',
    () {
      final raw =
          '${EpubLinkMarker.encodeOpen('a.xhtml#target')}${EpubParagraphMarker.encode('justify', EpubEmphasisMarker.encode(const EpubEmphasis(weight: 800, italic: true), 'alpha beta gamma delta epsilon zeta'))}\n${EpubParagraphMarker.encode('left', EpubEmphasisMarker.encode(const EpubEmphasis(weight: 400, italic: false), 'reset'))}${EpubLinkMarker.close}\n${EpubParagraphMarker.encode('left', 'after')}';
      final pages = PageProvider(
        config: const ReadConfig(fontSize: 20, enableIndent: false),
        pageWidth: 200,
        pageHeight: 250,
      ).paginate(content: raw, chapterIndex: 0);
      final chars = pages
          .expand((p) => p.lines)
          .expand((l) => l.chars)
          .toList();
      expect(
        chars
            .take(5)
            .every(
              (c) =>
                  c.epubEmphasis?.weight == 800 &&
                  c.epubEmphasis?.italic == true,
            ),
        isTrue,
      );
      expect(
        chars.where((c) => c.linkTarget != null).map((c) => c.char).join(),
        'alpha beta gamma delta epsilon zetareset',
      );
      expect(
        chars.skip(chars.length - 5).every((c) => c.epubEmphasis!.isEmpty),
        isTrue,
      );
      final search = displayTextForSearch(raw);
      for (final l in pages.expand((p) => p.lines)) {
        expect(
          search.substring(l.startOffset, l.startOffset + l.lineText.length),
          l.lineText,
        );
      }
      expect(pages.expand((p) => p.lines).length, greaterThan(3));
    },
  );
  test(
    'user global switches retain precedence and disabled styles retain text',
    () {
      for (final enabled in [false, true]) {
        for (final bold in [false, true]) {
          for (final italic in [false, true]) {
            final raw = EpubParagraphMarker.encode(
              'left',
              EpubEmphasisMarker.encode(
                    const EpubEmphasis(weight: 800, italic: true),
                    'A',
                  ) +
                  EpubEmphasisMarker.encode(
                    const EpubEmphasis(weight: 400, italic: false),
                    'B',
                  ),
            );
            final config = ReadConfig(
              fontSize: 20,
              enableIndent: false,
              enableTextStyles: enabled,
              fontBold: bold,
              fontItalic: italic,
            );
            final chars = PageProvider(
              config: config,
              pageWidth: 200,
              pageHeight: 200,
            ).paginate(content: raw, chapterIndex: 0).single.lines.single.chars;
            expect(chars.map((c) => c.char).join(), 'AB');
            expect(
              chars[0].epubEmphasis!.effectiveWeight(
                enabled: true,
                forceBold: bold,
              ),
              enabled
                  ? 800
                  : bold
                  ? 700
                  : 400,
            );
            expect(
              chars[1].epubEmphasis!.effectiveWeight(
                enabled: true,
                forceBold: bold,
              ),
              bold ? 700 : 400,
            );
            expect(
              chars[0].epubEmphasis!.effectiveItalic(
                enabled: true,
                forceItalic: italic,
              ),
              enabled || italic,
            );
            expect(
              chars[1].epubEmphasis!.effectiveItalic(
                enabled: true,
                forceItalic: italic,
              ),
              italic,
            );
          }
        }
      }
    },
  );
}
