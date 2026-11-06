import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/model/local_book/epub_document_context.dart';
import 'package:legado_windows/model/local_book/epub_style_resolver.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';

const auto = ReadConfig(
  fontSize: 20,
  pagePaddingHorizontal: 20,
  pagePaddingVertical: 20,
  indentSource: ParagraphStyleSource.automatic,
  lineHeightSource: ParagraphStyleSource.automatic,
  paragraphSpacingSource: ParagraphStyleSource.automatic,
);
EpubStyleResolver resolve(String body, [String css = '']) => EpubStyleResolver(
  EpubDocumentContext(
    'a.xhtml',
    '<html><head><style>$css</style></head><body>$body</body></html>',
  ),
  Archive(),
);
EpubComputedStyle at(EpubStyleResolver r, String id) =>
    r.computedStyleFor(r.context.document.getElementById(id)!);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('signed indent units, reset, inheritance and independent margins', () {
    final r = resolve(
      '<div id="parent" style="text-indent:-1.3em;margin:1em 2em 3em 1.3em;line-height:1.4em;font-size:1.15em"><p id="child">x</p><p id="reset" style="text-indent:initial;line-height:normal">y</p></div>',
    );
    final parent = at(r, 'parent'), child = at(r, 'child');
    expect(child.textIndent!.resolve(20, 300), closeTo(-29.9, 1e-8));
    expect(parent.marginLeft.resolve(20, 300), closeTo(29.9, 1e-8));
    expect(parent.marginRight.resolve(20, 300), 46);
    expect(child.marginLeft.isZero, isTrue);
    expect(
      child.headingTypography.lineHeight!.resolve(20),
      closeTo(32.2, 1e-8),
    );
    expect(child.hasAuthorLineHeight, isTrue);
    expect(at(r, 'reset').textIndent!.isZero, isTrue);
    expect(at(r, 'reset').headingTypography.lineHeight, isNull);
    for (final (unit, n) in [
      ('2em', 40.0),
      ('-1rem', -30.0),
      ('-3pt', -4.0),
      ('+3px', 3.0),
      ('10%', 30.0),
    ]) {
      final x = resolve(
        '<p id="x" style="text-indent:$unit;font-size:20px">x</p>',
        'html{font-size:30px}',
      );
      expect(at(x, 'x').textIndent!.resolve(20, 300), closeTo(n, 1e-8));
    }
    expect(
      at(
        resolve('<p id="x" style="text-indent:calc(2em + 1px)">x</p>'),
        'x',
      ).textIndent,
      isNull,
    );
  });
  test(
    'numeric line height re-evaluates child size; length inherits its computed value',
    () {
      for (final (height, expected) in [
        ('1.4', 56.0),
        ('1.4em', 28.0),
        ('140%', 28.0),
      ]) {
        final r = resolve(
          '<div style="line-height:$height"><p id="x" style="font-size:2em">x</p></div>',
        );
        expect(
          at(r, 'x').headingTypography.height(20),
          closeTo(expected, 1e-8),
        );
      }
    },
  );
  test('legacy markers, malformed metadata and finite signed round trips', () {
    expect(
      EpubParagraphMarker.tryParse('[[LEGADO_EPUB_BLOCK|right]]x')!.paragraph,
      isNull,
    );
    const s = EpubParagraphStyle(
      indent: EpubParagraphLength(em: -1.3),
      left: EpubParagraphLength(em: 1.3),
    );
    final text = EpubParagraphMarker.encode('left', 'visible', paragraph: s);
    expect(EpubContentMarker.stripForDisplay(text), 'visible');
    expect(EpubParagraphMarker.tryParse(text)!.paragraph!.indent!.em, -1.3);
    expect(EpubParagraphStyle.decode('bad'), isNull);
    expect(
      EpubParagraphStyle.decode('%7B%22i%22%3A%5B1e999%2C0%2C0%5D%7D'),
      isNull,
    );
  });
  test(
    'hanging indent uses geometry once and page spacing participates in pagination',
    () {
      final raw = List.generate(
        4,
        (i) => EpubParagraphMarker.encode(
          'left',
          '甲乙丙丁戊己庚辛' * 8,
          paragraph: const EpubParagraphStyle(
            left: EpubParagraphLength(em: 1.3),
            right: EpubParagraphLength(em: 1),
            indent: EpubParagraphLength(em: -1.3),
            lineHeight: EpubParagraphLength(em: 1.4),
            before: [EpubParagraphLength(em: 1)],
            after: [EpubParagraphLength(em: 1.5)],
          ),
        ),
      ).join('\n');
      final pages = PageProvider(
        config: auto,
        pageWidth: 300,
        pageHeight: 200,
      ).paginate(content: raw, chapterIndex: 0);
      final lines = pages.expand((p) => p.lines).toList();
      expect(lines.first.leftInset, closeTo(0, 1e-8));
      expect(lines[1].leftInset, 26);
      expect(lines.first.layoutWidth, 240);
      expect(lines[1].layoutWidth, 214);
      expect(lines.first.lineText.startsWith('　'), isFalse);
      expect(lines.first.topSpacing, 20);
      expect(lines.where((l) => l.topSpacing == 30).length, 3);
      final search = displayTextForSearch(raw);
      for (final page in pages) {
        expect(
          page.lines.fold<double>(0, (h, l) => h + l.topSpacing + l.lineHeight),
          lessThanOrEqualTo(160),
        );
        for (final l in page.lines) {
          expect(
            search.substring(l.startOffset, l.startOffset + l.charCount),
            l.lineText,
          );
          expect(l.lineHeight, greaterThanOrEqualTo(28));
        }
      }
    },
  );
  test(
    'auto fallback ignores saved custom values; user and unknown retain old values',
    () {
      final raw = EpubParagraphMarker.encode(
        'left',
        '文字文字',
        paragraph: const EpubParagraphStyle(),
      );
      final custom = auto.copyWith(
        enableIndent: false,
        lineHeight: 2.9,
        paragraphSpacing: 1.9,
      );
      final automatic = PageProvider(
        config: custom,
        pageWidth: 400,
        pageHeight: 300,
      ).paginate(content: raw, chapterIndex: 0).first.lines.first;
      expect(automatic.leftInset, 40);
      expect(automatic.lineHeight, 36);
      for (final source in [
        ParagraphStyleSource.user,
        ParagraphStyleSource.legacyUnknown,
      ]) {
        final line = PageProvider(
          config: custom.copyWith(
            indentSource: source,
            lineHeightSource: source,
            paragraphSpacingSource: source,
          ),
          pageWidth: 400,
          pageHeight: 300,
        ).paginate(content: raw, chapterIndex: 0).first.lines.first;
        expect(line.leftInset, 0);
        expect(line.lineHeight, 58);
      }
    },
  );
  test(
    'converter preserves nested regions, first/last margins, br and links',
    () async {
      final root = Platform.environment['EPUB_PARAGRAPH_VALIDATION_ROOT']!;
      expect(Directory.current.path.startsWith(root), isTrue);
      final archive = Archive()
        ..addFile(
          ArchiveFile.string(
            'META-INF/container.xml',
            '<container><rootfiles><rootfile full-path="O/book.opf"/></rootfiles></container>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'O/book.opf',
            '<package><metadata><title>Paragraphs</title></metadata><manifest><item id="a" href="a.xhtml" media-type="application/xhtml+xml"/></manifest><spine><itemref idref="a"/></spine></package>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'O/a.xhtml',
            '<html><body><h2>Heading</h2><div id="container" style="margin:2em 10%;text-indent:-1em;line-height:1.4"><div style="margin-left:10%"><p id="target" style="margin:1em 0">FIRST<br/>CONTINUED</p><p>SECOND</p><a id="empty"></a></div></div><p>AFTER</p><a href="#target"><div>LINK1</div><p>LINK2</p></a></body></html>',
          ),
        );
      final file = File('$root/inputs/paragraph-synthetic.epub');
      await file.writeAsBytes(ZipEncoder().encode(archive));
      final parsed = await EpubParser().parse(file);
      final blocks = parsed.fullContent
          .split('\n')
          .map(EpubParagraphMarker.tryParse)
          .whereType<
            ({
              String alignment,
              String text,
              EpubHeading? heading,
              EpubParagraphStyle? paragraph,
            })
          >()
          .toList();
      final first = blocks
          .firstWhere(
            (b) => EpubContentMarker.stripForDisplay(b.text).contains('FIRST'),
          )
          .paragraph!;
      final continued = blocks
          .firstWhere((b) => b.text == 'CONTINUED')
          .paragraph!;
      final second = blocks.firstWhere((b) => b.text == 'SECOND').paragraph!;
      final after =
          blocks.firstWhere((b) => b.text == 'AFTER').paragraph ??
          const EpubParagraphStyle();
      expect(first.left.resolve(20, 300), closeTo(54, 1e-8));
      expect(first.right.resolve(20, 300), 30);
      expect(first.before.map((v) => v.resolve(20, 300)), [20, 40]);
      expect(continued.first, isFalse);
      expect(continued.before, isEmpty);
      expect(continued.after.map((v) => v.resolve(20, 300)), [20]);
      expect(second.after.map((v) => v.resolve(20, 300)), [40]);
      expect(after.left.isZero, isTrue);
      final pages = PageProvider(
        config: auto,
        pageWidth: 340,
        pageHeight: 300,
      ).paginate(content: parsed.fullContent, chapterIndex: 0);
      expect(
        pages.any((p) => p.anchorLineForTarget('O/a.xhtml#target') != null),
        isTrue,
      );
      expect(
        pages
            .expand((p) => p.lines)
            .expand((l) => l.chars)
            .where((c) => c.isLink)
            .map((c) => c.char)
            .join(),
        'LINK1LINK2',
      );
    },
    skip: Platform.environment['EPUB_PARAGRAPH_VALIDATION_ROOT'] == null,
  );
}
