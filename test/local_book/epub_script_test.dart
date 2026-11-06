import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_document_context.dart';
import 'package:legado_windows/model/local_book/epub_style_resolver.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';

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
  test(
    'script defaults, nested sizes, non-inherited alignment and sibling recovery',
    () {
      final r = resolve(
        '<p><sup id="up">U<span id="child">C</span><sub id="nested">D</sub><span id="reset" style="vertical-align:baseline;font-size:1em">R</span></sup><span id="after">A</span></p>',
      );
      expect(at(r, 'up').script!.fontSize.resolve(20), 15);
      expect(at(r, 'up').script!.shift.resolve(20), 7);
      expect(at(r, 'child').script!.fontSize.resolve(20), 15);
      expect(at(r, 'child').script!.shift.resolve(20), 7);
      expect(at(r, 'nested').script!.fontSize.resolve(20), 11.25);
      expect(at(r, 'nested').script!.shift.resolve(20), closeTo(4, 1e-8));
      expect(at(r, 'reset').script!.fontSize.resolve(20), 15);
      expect(at(r, 'reset').script!.shift.resolve(20), 7);
      expect(at(r, 'after').script, isNull);
    },
  );
  test('explicit font size and inherited parent size avoid double scaling', () {
    final r = resolve(
      '<span style="font-size:.75em"><sup id="ai" style="font-size:1em">2</sup></span><sup id="s" style="font-size:inherit">s</sup><span id="css" style="vertical-align:super">c</span><sub id="normal" style="vertical-align:baseline;font-size:initial">n</sub>',
    );
    expect(at(r, 'ai').script!.fontSize.resolve(20), 15);
    expect(at(r, 's').script!.fontSize.resolve(20), 20);
    expect(at(r, 'css').script!.fontSize.resolve(20), 20);
    expect(at(r, 'normal').script!.fontSize.resolve(20), 20);
    expect(at(r, 'normal').script!.shift.resolve(20), 0);
  });
  test(
    'finite signed lengths use their correct unit reference and reject unsupported values',
    () {
      for (final pair in [
        ('+1em', 10.0),
        ('-1em', -10.0),
        ('1rem', 30.0),
        ('-1rem', -30.0),
        ('2px', 2.0),
        ('-3pt', -4.0),
      ]) {
        final r = resolve(
          '<span id="x" style="font-size:10px;vertical-align:${pair.$1}">x</span>',
          'html{font-size:30px}',
        );
        expect(at(r, 'x').script!.shift.resolve(20), pair.$2);
      }
      for (final value in [
        '20%',
        'middle',
        'calc(1em + 2px)',
        '1vh',
        '2',
        'NaNpx',
      ]) {
        final r = resolve(
          '<span id="x" style="vertical-align:$value">x</span>',
        );
        expect(at(r, 'x').script, isNull, reason: value);
        expect(r.diagnostics, isNotEmpty, reason: value);
      }
    },
  );
  test(
    'explicit alignment inheritance uses computed length, and blocks start a new baseline',
    () {
      final r = resolve(
        '<span style="font-size:10px;vertical-align:1em"><span id="x" style="font-size:20px;vertical-align:inherit">x</span><span id="plain">p</span><span id="block" style="display:block;vertical-align:super">b</span></span>',
      );
      expect(at(r, 'x').script!.shift.resolve(19), 20);
      expect(at(r, 'plain').script!.shift.resolve(19), 10);
      expect(at(r, 'block').script!.shift.resolve(19), 0);
    },
  );
  test(
    'cascade, resets, emphasis and block boundaries retain only the scoped script',
    () {
      final r = resolve(
        '<div style="font-weight:800;font-style:italic"><sup id="up"><span id="normal" style="font-weight:normal;font-style:normal">N</span><b id="restore">B</b><span id="block" style="display:block">block</span></sup><span id="after">after</span></div><h2><sup id="heading">H</sup></h2>',
        '#up{font-size:80%;vertical-align:-2px!important}',
      );
      expect(at(r, 'up').script!.shift.px, -2);
      expect(at(r, 'normal').emphasis.weight, 400);
      expect(at(r, 'normal').emphasis.italic, isFalse);
      expect(at(r, 'restore').emphasis.weight, 700);
      expect(at(r, 'restore').emphasis.italic, isTrue);
      expect(at(r, 'block').script!.shift.resolve(20), 0);
      expect(at(r, 'block').script!.fontSize.resolve(20), 16);
      expect(at(r, 'after').script, isNull);
      expect(at(r, 'heading').script, isNull);
      expect(at(r, 'heading').headingTypography.fontSize.resolve(20), 30);
    },
  );
  test(
    'script marker roundtrip leaves visible text and search offsets intact',
    () {
      const style = EpubScript(
        fontSize: EpubHeadingLength(em: .75),
        shift: EpubBaselineShift(em: -.2),
      );
      final raw = EpubParagraphMarker.encode(
        'left',
        'CO${EpubScriptMarker.encode(style, EpubEmphasisMarker.encode(const EpubEmphasis(weight: 800, italic: true), '2'))} next',
      );
      final segments = parseStyledContent(raw);
      expect(
        segments.singleWhere((s) => s.script != null).emphasis!.weight,
        800,
      );
      expect(EpubContentMarker.stripForDisplay(raw), 'CO2 next');
      expect(
        EpubScriptMarker.tryParseOpen('[[LEGADO_EPUB_SCRIPT|bad]]x', 0),
        isNull,
      );
      for (final enabled in [true, false]) {
        final pages = PageProvider(
          config: ReadConfig(
            fontSize: 20,
            enableIndent: false,
            enableTextStyles: enabled,
          ),
          pageWidth: 240,
          pageHeight: 240,
        ).paginate(content: raw, chapterIndex: 0);
        final line = pages.single.lines.single;
        expect(line.lineText, 'CO2 next');
        expect(line.chars[2].bodyFontSize, enabled ? 15 : null);
        expect(line.chars[2].baselineShift, enabled ? -4 : 0);
        expect(
          displayTextForSearch(
            raw,
          ).substring(line.startOffset, line.startOffset + line.charCount),
          line.lineText,
        );
      }
    },
  );
  test(
    'real converter preserves two link orders, mixed links, anchors, breaks and recovery',
    () async {
      final root = Platform.environment['EPUB_SCRIPT_VALIDATION_ROOT']!;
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
            '<package><metadata><title>Scripts</title></metadata><manifest><item id="a" href="a.xhtml" media-type="application/xhtml+xml"/></manifest><spine><itemref idref="a"/></spine></package>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'O/a.xhtml',
            '<html><body><h2>Heading</h2><p>plain<sup><b><i>UP</i></b><sub>D</sub><br/>U</sup>after</p><p><sup><a href="#target">12</a></sup><a href="#target"><sup>34</sup></a><a href="#target">x<sup id="exp">2</sup>y</a><sub><a href="#target">S</a></sub></p><a href="#target"><div style="vertical-align:super">BLOCK</div><p>next</p></a><p id="target">Destination</p></body></html>',
          ),
        );
      final file = File('$root/inputs/script-synthetic.epub');
      await file.writeAsBytes(ZipEncoder().encode(archive));
      final parsed = await EpubParser().parse(file);
      final segments = parseStyledContent(parsed.fullContent);
      expect(
        segments.where((s) => s.isSuperscript).map((s) => s.text).join(),
        '1234',
      );
      expect(
        segments.where((s) => s.isSuperscript).every((s) => s.script == null),
        isTrue,
      );
      final exponent = segments.singleWhere((s) => s.text == '2');
      expect(exponent.script, isNotNull);
      expect(exponent.isSuperscript, isFalse);
      expect(exponent.linkTarget, 'O/a.xhtml#target');
      expect(
        segments.singleWhere((s) => s.text == 'UP').emphasis!.italic,
        isTrue,
      );
      final pages = PageProvider(
        config: const ReadConfig(fontSize: 20, enableIndent: false),
        pageWidth: 180,
        pageHeight: 150,
      ).paginate(content: parsed.fullContent, chapterIndex: 0);
      final chars = pages
          .expand((p) => p.lines)
          .expand((l) => l.chars)
          .toList();
      expect(
        chars.where((c) => c.isSuperscript).map((c) => c.char).join(),
        '1234',
      );
      expect(
        chars.singleWhere((c) => c.char == 'S').baselineShift,
        lessThan(0),
      );
      // The line following br has no block marker of its own.
      expect(
        chars
            .where((c) => c.char == 'U')
            .every((c) => c.bodyFontSize == 15 && c.baselineShift == 7),
        isTrue,
      );
      expect(
        pages.any((p) => p.anchorLineForTarget('O/a.xhtml#exp') != null),
        isTrue,
      );
      expect(
        pages.any((p) => p.anchorLineForTarget('O/a.xhtml#target') != null),
        isTrue,
      );
      final linked = chars.where((c) => c.isLink).map((c) => c.char).join();
      expect(linked, '1234x2ySBLOCKnext');
    },
    skip: Platform.environment['EPUB_SCRIPT_VALIDATION_ROOT'] == null,
  );
}
