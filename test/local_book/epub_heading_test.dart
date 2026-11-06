import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/model/local_book/epub_document_context.dart';
import 'package:legado_windows/model/local_book/epub_style_resolver.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';
import 'package:legado_windows/model/text_search_service.dart';

EpubStyleResolver resolver(String body, String css) => EpubStyleResolver(
  EpubDocumentContext(
    'O/a.xhtml',
    '<html><head><style>$css</style></head><body>$body</body></html>',
  ),
  Archive(),
);
EpubComputedStyle style(EpubStyleResolver r, String id) =>
    r.computedStyleFor(r.context.document.getElementById(id)!);

const type = EpubHeadingTypography(
  fontSize: EpubHeadingLength(em: 2),
  weight: 800,
);
const small = EpubHeadingTypography(
  fontSize: EpubHeadingLength(em: 1),
  weight: 400,
);
const heading = EpubHeading(
  level: 2,
  attributes: {'id': 'title', 'class': 'chapter'},
  document: 'O/a.xhtml',
  typography: type,
  marginTop: EpubHeadingLength(percent: .1),
  marginBottom: EpubHeadingLength(em: 1),
);
String marked(String text, {String align = 'right', EpubHeading h = heading}) =>
    EpubParagraphMarker.encode(align, text, heading: h);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('unmarked TXT/body title preparation keeps the existing behavior', () {
    final pages = PageProvider(
      config: const ReadConfig(),
      pageWidth: 400,
      pageHeight: 400,
    ).paginate(content: 'Same', chapterIndex: 0, chapterTitle: 'Same');
    expect(pages.single.lines.where((l) => l.isTitle), hasLength(1));
    expect(pages.single.lines.where((l) => !l.isTitle), hasLength(1));
  });
  test('image-only original heading prevents duplicate TOC title', () {
    final image = EpubImageMarker.encode(
      path: 'isolated.png',
      width: 20,
      height: 10,
    );
    expect(EpubParagraphMarker.hasLeadingTitle(marked(image), 'TOC'), isTrue);
  });
  test('body link literals retain their existing non-heading behavior', () {
    final raw =
        '${EpubLinkMarker.encodeOpen('a.xhtml#target')}**literal**${EpubLinkMarker.close}';
    final segments = parseStyledContent(raw);
    expect(segments.single.text, '**literal**');
    expect(segments.single.isBold, isFalse);
    expect(segments.single.headingTypography, isNull);
  });
  test(
    'h1-h6 retain distinct defaults without inferring titles from body text',
    () {
      final r = resolver(
        '${[for (var i = 1; i <= 6; i++) '<h$i id="h$i">Title</h$i>'].join()}<p id="p">Chapter</p>',
        '',
      );
      expect(
        [
          for (var i = 1; i <= 6; i++)
            style(r, 'h$i').headingTypography.fontSize.resolve(10),
        ],
        [
          for (final n in [20, 15, 11.7, 10, 8.3, 6.7]) closeTo(n, 1e-8),
        ],
      );
      expect(style(r, 'p').headingTypography.weight, 400);
    },
  );

  test(
    'heading child sizes, numeric weights and inherited line-height compute independently',
    () {
      final r = resolver(
        '<div><h1 id="h"><span id="s">Small</span><a id="a">Link</a></h1></div>',
        'body{font-size:120%}h1{font-size:1.6em;font-weight:800;line-height:1.5em}'
            '#s{font-size:85%;font-weight:400}#a{font-size:inherit;font-weight:inherit}',
      );
      expect(
        style(r, 'h').headingTypography.fontSize.resolve(20),
        closeTo(38.4, 1e-8),
      );
      expect(
        style(r, 's').headingTypography.fontSize.resolve(20),
        closeTo(32.64, 1e-8),
      );
      expect(style(r, 's').headingTypography.height(20), closeTo(57.6, 1e-8));
      expect(style(r, 's').headingTypography.weight, 400);
      expect(style(r, 'a').headingTypography.weight, 800);
    },
  );

  test(
    'heading cascade, shorthand margins and relative units use source order and importance',
    () {
      final r = resolver(
        '<h2 id="h" style="font-size:12pt;margin-top:1px"><span id="s">small</span></h2>',
        'html{font-size:125%}#h{font-size:2rem!important;margin:30% 0 .5em;'
            'margin-bottom:3px!important;font-weight:900;font-weight:bogus}#s{line-height:2;font-size:.5em}',
      );
      final h = style(r, 'h');
      expect(h.headingTypography.fontSize.resolve(20), 50);
      expect(h.headingMarginTop.resolve(20, 400), 1);
      expect(h.headingMarginBottom.resolve(20, 400), 3);
      expect(style(r, 's').headingTypography.height(20), 50);
      expect(h.headingTypography.weight, 900);
      final r2 = resolver(
        '<h1 id="h">t</h1>',
        'h1{margin:30% 0 .67em;font-size:2em}',
      );
      expect(style(r2, 'h').headingMarginTop.resolve(20, 400), 120);
      expect(
        style(r2, 'h').headingMarginBottom.resolve(20, 400),
        closeTo(26.8, 1e-8),
      );
    },
  );

  test(
    'heading visibility inherits display:none and attributes survive marker roundtrip',
    () {
      final r = resolver(
        '<div class="hide"><h1 id="h">hidden</h1></div>',
        '.hide{display:none}',
      );
      expect(style(r, 'h').isHidden, isTrue);
      final text = marked(EpubHeadingRunMarker.encode(small, 'original'));
      final decoded = EpubParagraphMarker.tryParse(text)!;
      expect(decoded.heading!.attributes, heading.attributes);
      expect(decoded.heading!.level, 2);
      expect(EpubContentMarker.stripForDisplay(text), 'original');
      expect(
        EpubParagraphMarker.hasLeadingTitle(text, 'Different TOC label'),
        isTrue,
      );
      expect(
        EpubParagraphMarker.hasLeadingTitle('body\n$text', 'TOC'),
        isFalse,
      );
    },
  );

  test(
    'heading spans survive links across blocks and the style preference switch',
    () {
      final content =
          '${EpubLinkMarker.encodeOpen('O/b.xhtml#target')}'
          '${marked(EpubHeadingRunMarker.encode(small, 'small') + EpubHeadingRunMarker.encode(type, 'BIG'))}'
          '\n${EpubParagraphMarker.encode('left', 'body')}${EpubLinkMarker.close}';
      final pages = PageProvider(
        config: const ReadConfig(
          fontSize: 20,
          enableTextStyles: false,
          fontBold: true,
          enableIndent: false,
        ),
        pageWidth: 500,
        pageHeight: 500,
      ).paginate(content: content, chapterIndex: 0);
      final lines = pages.expand((p) => p.lines).toList();
      final title = lines.first;
      expect(title.titleLevel, 2);
      expect(
        title.chars
            .take(5)
            .every((c) => c.headingFontSize == 20 && c.headingWeight == 400),
        isTrue,
      );
      expect(
        title.chars
            .skip(5)
            .every((c) => c.headingFontSize == 40 && c.headingWeight == 800),
        isTrue,
      );
      expect(
        lines
            .expand((l) => l.chars)
            .where((c) => !c.isSpace)
            .every((c) => c.linkTarget == 'O/b.xhtml#target'),
        isTrue,
      );
      expect(lines.last.titleLevel, 0);
      expect(lines.last.chars.every((c) => c.headingFontSize == null), isTrue);
    },
  );

  test(
    'forced heading breaks, child anchors, search offsets and adjacent body share coordinates',
    () {
      final raw =
          '${marked('${EpubHeadingRunMarker.encode(small, 'one')}\u2028'
          '${EpubAnchorMarker.encode('second', documentPath: 'O/a.xhtml')}'
          '${EpubHeadingRunMarker.encode(type, 'two')}')}'
          '\n${EpubParagraphMarker.encode('left', 'body')}';
      final provider = PageProvider(
        config: const ReadConfig(fontSize: 20),
        pageWidth: 400,
        pageHeight: 400,
      );
      final pages = provider.paginate(
        content: raw,
        chapterIndex: 0,
        chapterTitle: 'TOC title',
      );
      final lines = pages.expand((p) => p.lines).toList();
      expect(lines.map((l) => l.lineText.trim()), ['one', 'two', 'body']);
      expect(lines.map((l) => l.titleLevel), [2, 2, 0]);
      expect(lines[0].topSpacing, (400 - 40) * .1);
      expect(lines[1].topSpacing, 0);
      expect(lines[2].topSpacing, greaterThanOrEqualTo(20));
      expect(pages.single.anchorLineForTarget('O/a.xhtml#second'), 1);
      final search = displayTextForSearch(raw);
      expect(search, isNot(contains('chapter')));
      expect(search, isNot(contains('level')));
      final hits = TextSearchService.searchInSingleChapter(
        content: search,
        chapterTitle: 'TOC',
        chapterIndex: 0,
        keyword: 'two',
      );
      expect(hits.single.startOffset, lines[1].startOffset);
      expect(
        displayTextForSearch(
          raw,
        ).substring(lines[1].startOffset, lines[1].startOffset + 3),
        'two',
      );
      expect(
        lines[1].leftInPage(400, 20),
        closeTo(380 - lines[1].lineWidth, 1e-6),
      );
    },
  );
}
