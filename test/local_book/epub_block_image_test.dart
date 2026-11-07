import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/model/local_book/epub_document_context.dart';
import 'package:legado_windows/model/local_book/epub_style_resolver.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';

EpubStyleResolver resolveImage(String body, [String css = '']) =>
    EpubStyleResolver(
      EpubDocumentContext(
        'a.xhtml',
        '<html><head><style>$css</style></head><body>$body</body></html>',
      ),
      Archive(),
    );
const imageConfig = ReadConfig(
  fontSize: 20,
  pagePaddingHorizontal: 20,
  pagePaddingVertical: 20,
  enableIndent: false,
  paragraphSpacing: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'inline image slot preserves text, sizing, line breaks and page boundaries',
    () {
      final image = EpubImageMarker.encodeInline(
        const EpubImageMarker(
          path: 'private-path',
          width: 74,
          height: 61,
          style: EpubImageStyle(width: EpubHeadingLength(px: 17)),
        ),
      );
      for (final text in ['$image 甲乙丙', '甲乙$image 丙丁', '甲乙丙 $image']) {
        for (final width in [80.0, 120.0, 400.0]) {
          final raw = EpubParagraphMarker.encode('left', text);
          final pages = PageProvider(
            config: imageConfig,
            pageWidth: width,
            pageHeight: 120,
          ).paginate(content: '$raw\n$raw\n$raw', chapterIndex: 0);
          final chars = pages
              .expand((p) => p.lines)
              .expand((l) => l.chars)
              .toList();
          final objects = chars.where((c) => c.inlineImage != null).toList();
          expect(objects, hasLength(3));
          for (final c in objects) {
            expect(c.width, 17);
            expect(c.height, closeTo(17 * 61 / 74, 1e-10));
            expect(c.bodyBaseline, c.height);
          }
          for (final page in pages) {
            expect(
              page.lines.fold<double>(
                0,
                (sum, l) => sum + l.lineHeight + l.topSpacing,
              ),
              lessThanOrEqualTo(80),
            );
            expect(
              page.pageText,
              isNot(contains(EpubImageMarker.objectCharacter)),
            );
            for (final l in page.lines) {
              expect(l.isImage, isFalse);
              expect(l.lineWidth, lessThanOrEqualTo(width - 40));
              final positions = l.characterLefts(width - 40);
              for (var i = 0; i < l.chars.length; i++) {
                expect(
                  l.characterRect(i, positions).top,
                  greaterThanOrEqualTo(0),
                );
                expect(
                  l.characterRect(i, positions).bottom,
                  lessThanOrEqualTo(l.lineHeight),
                );
              }
            }
          }
          expect(
            EpubContentMarker.stripForDisplay(raw),
            text.replaceAll(image, ''),
          );
          expect(displayTextForSearch(raw), isNot(contains('private-path')));
          expect(
            displayTextForSearch(raw),
            isNot(contains(EpubImageMarker.objectCharacter)),
          );
        }
      }
      final raw = EpubParagraphMarker.encode('left', 'A$image');
      final pages = PageProvider(
        config: imageConfig,
        pageWidth: 70,
        pageHeight: 90,
      ).paginate(content: raw, chapterIndex: 0);
      expect(pages, hasLength(2));
      expect(pages.first.lines.single.plainText, 'A');
      expect(pages.last.lines.single.chars.single.inlineImage, isNotNull);
      expect(pages.last.lines.single.chars.single.width, 17);
      expect(EpubImageMarker.extract(raw).single.path, 'private-path');
      final disabled = PageProvider(
        config: imageConfig.copyWith(enableTextStyles: false),
        pageWidth: 400,
        pageHeight: 200,
      ).paginate(content: raw, chapterIndex: 0);
      expect(disabled.single.lines.single.chars.last.inlineImage, isNotNull);
      expect(disabled.single.pageText, 'A');
    },
  );

  test('inline image ascent, page move and anchor use the same object slot', () {
    final marker = EpubImageMarker.encodeInline(
      const EpubImageMarker(path: 'tall', width: 20, height: 60),
    );
    final raw = EpubParagraphMarker.encode(
      'left',
      '甲乙${EpubAnchorMarker.encode('picture', documentPath: 'a.xhtml')}${EpubLinkMarker.encodeOpen('a.xhtml#target')}$marker${EpubLinkMarker.close}丙',
    );
    final pages = PageProvider(
      config: imageConfig,
      pageWidth: 80,
      pageHeight: 120,
    ).paginate(content: raw, chapterIndex: 0);
    expect(pages.length, 2);
    expect(pages.first.anchorLineForTarget('a.xhtml#picture'), isNull);
    expect(pages.last.anchorLineForTarget('a.xhtml#picture'), 0);
    final line = pages.last.lines.single,
        image = pages.last.lines.single.chars.first;
    expect(image.inlineImage, isNotNull);
    expect(image.height, 60);
    expect(image.linkTarget, 'a.xhtml#target');
    expect(line.lineHeight, greaterThanOrEqualTo(60));
    expect(line.lineHeight, lessThanOrEqualTo(80));
    final rect = line.characterRect(0, line.characterLefts(40));
    expect(rect.top, 0);
    expect(rect.height, 60);
    expect(pages.last.pageText, '丙');
  });
  test(
    'DOM flow promotes only inline body bitmaps and retains notes and block boundaries',
    () async {
      final root = Platform.environment['EPUB_INLINE_IMAGE_VALIDATION_ROOT']!;
      expect(Directory.current.path.startsWith(root), isTrue);
      final bytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAYAAAD0In+KAAAADUlEQVR42mNk+M/wHwAF/gL+Jb4XWQAAAABJRU5ErkJggg==',
      );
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
            '<package><metadata><title>Inline</title></metadata><manifest><item id="a" href="a.xhtml" media-type="application/xhtml+xml"/></manifest><spine><itemref idref="a"/></spine></package>',
          ),
        )
        ..addFile(ArchiveFile('O/x.png', bytes.length, bytes));
      for (final unsupported in [
        '',
        'img{float:right}',
        'img{vertical-align:middle}',
      ]) {
        archive.addFile(
          ArchiveFile.string(
            'O/a.xhtml',
            '''<html><head><style>$unsupported</style></head><body>
<p>BEFORE<a href="#target"><img id="inline" src="x.png"/></a>AFTER</p>
<p>
<img src="x.png"/>
<em>START</em></p><p><span>END
<img src="x.png"/></span></p>
<p><span style="display:block">BLOCK</span><img src="x.png"/></p>
<p><img src="x.png"/><span style="display:block">BLOCK</span></p>
<p>BEFORE<img src="x.png" style="display:block"/>AFTER</p>
<p>BEFORE<img src="x.png" style="margin-left:1px"/>AFTER</p>
<h2>HEADING<img src="x.png"/></h2><p>BEFORE<br/><img src="x.png"/></p>
<p id="target">TARGET<a href="#note"><sup><img src="x.png"/></sup></a></p>
<p>MISSING<img src="missing.png"/>AFTER</p><p id="note">NOTE</p></body></html>''',
          ),
        );
        final file = File(
          '$root/inputs/inline-flow-${unsupported.length}.epub',
        );
        await file.writeAsBytes(ZipEncoder().encode(archive));
        final parsed = await EpubParser().parse(file);
        final segments = parseStyledContent(parsed.fullContent);
        final objects = segments.where((s) => s.inlineImage != null).toList();
        expect(objects.length, unsupported.isEmpty ? 3 : 0);
        if (unsupported.isEmpty) {
          expect(objects.first.linkTarget, 'O/a.xhtml#target');
        }
        expect(
          segments.any(
            (s) => s.isSuperscript && s.linkTarget == 'O/a.xhtml#note',
          ),
          isTrue,
        );
        expect(
          EpubContentMarker.stripForDisplay(parsed.fullContent),
          contains('MISSINGAFTER'),
        );
        final pages = PageProvider(
          config: imageConfig,
          pageWidth: 400,
          pageHeight: 200,
        ).paginate(content: parsed.fullContent, chapterIndex: 0);
        expect(
          pages.any((p) => p.anchorLineForTarget('O/a.xhtml#inline') != null),
          isTrue,
        );
        expect(
          pages.expand((p) => p.lines).where((l) => l.isImage).length,
          unsupported.isEmpty ? 6 : 9,
        );
      }
    },
    skip: Platform.environment['EPUB_INLINE_IMAGE_VALIDATION_ROOT'] == null,
  );
  test(
    'image dimensions cascade with computed em/rem and explicit inherit/reset',
    () {
      final r = resolveImage(
        '<div style="font-size:1.5em;width:80px"><img id="i" width="999" style="width:inherit;height:2em;max-width:50%;max-height:3rem"/><img id="reset" width="999" style="width:auto;height:initial"/></div>',
        'html{font-size:1.2em}img{width:32px}',
      );
      final s = r
          .computedStyleFor(r.context.document.getElementById('i')!)
          .image;
      expect(s.width!.resolve(20, 200), 80);
      expect(s.height!.resolve(20), closeTo(72, 1e-8));
      expect(s.maxWidth!.resolve(20, 200), 100);
      expect(s.maxHeight!.resolve(20), closeTo(72, 1e-8));
      final reset = r
          .computedStyleFor(r.context.document.getElementById('reset')!)
          .image;
      expect(reset.width, isNull);
      expect(reset.height, isNull);
      final css = resolveImage(
        '<img id="i" width="185" height="160" style="width:24pt;height:auto"/>',
      );
      final computed = css
          .computedStyleFor(css.context.document.getElementById('i')!)
          .image;
      expect(computed.width!.resolve(20), 32);
      expect(computed.height, isNull);
    },
  );
  test(
    'unsupported sizes are diagnosed, percentages only resolve against width',
    () {
      for (final declaration in [
        'height:50%',
        'max-height:80%',
        'width:calc(100% - 2px)',
        'width:2vw',
        'height:-2px',
      ]) {
        final r = resolveImage('<img id="i" style="$declaration"/>');
        expect(
          r
              .computedStyleFor(r.context.document.getElementById('i')!)
              .image
              .isEmpty,
          isTrue,
        );
        expect(
          r.diagnostics.any((d) => d.contains('unsupported-image-size')),
          isTrue,
        );
      }
    },
  );
  test(
    'finite fit preserves ratio, both-axis bounds, max constraints and no enlargement',
    () {
      for (final (style, width) in [
        (const EpubImageStyle(width: EpubHeadingLength(px: 32)), 32.0),
        (const EpubImageStyle(height: EpubHeadingLength(em: 2)), 50.0),
        (
          const EpubImageStyle(
            width: EpubHeadingLength(px: 400),
            height: EpubHeadingLength(px: 40),
          ),
          50.0,
        ),
        (const EpubImageStyle(maxWidth: EpubHeadingLength(percent: .25)), 75.0),
        (const EpubImageStyle(maxHeight: EpubHeadingLength(px: 16)), 20.0),
        (const EpubImageStyle(width: EpubHeadingLength(px: 900)), 200.0),
        (const EpubImageStyle(width: EpubHeadingLength()), 0.0),
      ]) {
        final s = style.fit(
          intrinsicWidth: 200,
          intrinsicHeight: 160,
          fontSize: 20,
          availableWidth: 300,
        );
        expect(s.width, closeTo(width, 1e-8));
        expect(s.height, closeTo(width * .8, 1e-8));
      }
      final small = const EpubImageStyle().fit(
        intrinsicWidth: 15,
        intrinsicHeight: 9,
        fontSize: 20,
        availableWidth: 300,
      );
      expect(small, (width: 15.0, height: 9.0));
    },
  );
  test(
    'legacy and constrained image cache round trips reject malformed data',
    () {
      final old = EpubImageMarker.encode(path: 'x', width: 185, height: 160);
      expect(EpubImageMarker.tryParse(old)!.style.isEmpty, isTrue);
      final marker = EpubImageMarker.encode(
        path: 'x',
        width: 185,
        height: 160,
        style: const EpubImageStyle(width: EpubHeadingLength(px: 32)),
      );
      expect(EpubImageMarker.tryParse(marker)!.style.width!.px, 32);
      expect(
        EpubImageMarker.tryParse('[[LEGADO_EPUB_IMAGE|x|2|1|s:bad]]'),
        isNull,
      );
    },
  );
  test(
    'nested region, author spacing, long slices cover exactly once and fit pages',
    () {
      final marker = EpubParagraphMarker.encode(
        'right',
        EpubImageMarker.encode(
          path: 'long',
          width: 400,
          height: 3000,
          style: const EpubImageStyle(width: EpubHeadingLength(percent: .5)),
        ),
        paragraph: const EpubParagraphStyle(
          left: EpubParagraphLength(em: 2),
          right: EpubParagraphLength(em: 1),
          before: [EpubParagraphLength(em: 1)],
          after: [EpubParagraphLength(em: 2)],
        ),
      );
      final pages = PageProvider(
        config: imageConfig,
        pageWidth: 400,
        pageHeight: 240,
      ).paginate(content: 'caption\n$marker\nafter', chapterIndex: 0);
      final slices = pages
          .expand((p) => p.lines)
          .where((l) => l.isImage)
          .toList();
      expect(slices.length, greaterThan(2));
      var end = 0.0;
      var height = 0.0;
      for (final l in slices) {
        expect(l.imageWidth, 150);
        expect(l.leftInset, 40);
        expect(l.layoutWidth, 300);
        expect(l.leftInPage(400, 20), 210);
        expect(l.imageSourceTop, closeTo(end, 1e-10));
        end += l.imageSourceHeight;
        height += l.imageHeight;
        expect(l.imageSourceHeight, greaterThan(0));
      }
      expect(end, closeTo(1, 1e-10));
      expect(height, 1125);
      expect(slices.first.topSpacing, 20);
      expect(slices.skip(1).every((l) => l.topSpacing == 0), isTrue);
      expect(pages.last.lines.last.topSpacing, 40);
      for (final p in pages) {
        expect(
          p.lines.fold<double>(0, (v, l) => v + l.topSpacing + l.lineHeight),
          lessThanOrEqualTo(200),
        );
      }
    },
  );
  test(
    'tiny image and tiny last slice are retained; small image fits page remainder',
    () {
      final raw = EpubImageMarker.encode(path: 'small', width: 2, height: 1);
      final pages = PageProvider(
        config: imageConfig,
        pageWidth: 400,
        pageHeight: 140,
      ).paginate(content: 'a\nb\n$raw', chapterIndex: 0);
      expect(pages.length, 1);
      expect(pages.first.lines.last.imageHeight, 1);
      final tiny = EpubImageMarker.encode(
        path: 'tiny',
        width: 100,
        height: 100,
        style: const EpubImageStyle(width: EpubHeadingLength(px: .005)),
      );
      final line = PageProvider(
        config: imageConfig,
        pageWidth: 400,
        pageHeight: 140,
      ).paginate(content: tiny, chapterIndex: 0).single.lines.single;
      expect(line.imageSourceHeight, 1);
      expect(line.imageHeight, .005);
    },
  );
  test(
    'block converter caches dimensions, container margins, image anchors and links; notes remain bubbles',
    () async {
      final root = Platform.environment['EPUB_IMAGE_VALIDATION_ROOT']!;
      expect(Directory.current.path.startsWith(root), isTrue);
      final bytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAYAAAD0In+KAAAADUlEQVR42mNk+M/wHwAF/gL+Jb4XWQAAAABJRU5ErkJggg==',
      );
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
            '<package><metadata><title>Images</title></metadata><manifest><item id="a" href="a.xhtml" media-type="application/xhtml+xml"/><item id="i" href="x.png" media-type="image/png"/></manifest><spine><itemref idref="a"/></spine></package>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'O/a.xhtml',
            '<html><body><div style="margin:1em 2em;text-align:right"><a href="#target"><img id="picture" src="x.png" style="width:1px;height:auto;margin:0.5em 0"/></a></div><p id="target">TARGET<a href="#note"><sup><img src="x.png"/></sup></a></p><p id="note">NOTE</p>'
                '<div style="margin:0 1em"><h2 style="margin:0"><img id="heading-picture" src="x.png" style="width:1px;margin:4px 3px 6px"/></h2><p>AFTER HEADING</p></div></body></html>',
          ),
        )
        ..addFile(ArchiveFile('O/x.png', bytes.length, bytes));
      final file = File('$root/inputs/block-image-synthetic.epub');
      await file.writeAsBytes(ZipEncoder().encode(archive));
      final parsed = await EpubParser().parse(file);
      final images = EpubImageMarker.extract(parsed.fullContent);
      expect(images, hasLength(2));
      expect(images.every((i) => i.style.width!.px == 1), isTrue);
      final pages = PageProvider(
        config: imageConfig,
        pageWidth: 400,
        pageHeight: 300,
      ).paginate(content: parsed.fullContent, chapterIndex: 0);
      final lines = pages.expand((p) => p.lines).toList();
      final line = lines.singleWhere(
        (l) => l.isImage && l.imageLinkTarget != null,
      );
      expect(line.imageWidth, 1);
      expect(line.imageHeight, .5);
      expect(line.leftInset, 40);
      expect(line.topSpacing, 20);
      expect(line.imageLinkTarget, 'O/a.xhtml#target');
      final headingImage = lines.singleWhere(
        (l) => l.isImage && l.imageLinkTarget == null,
      );
      expect(headingImage.leftInset, 23);
      expect(headingImage.layoutWidth, 314);
      expect(headingImage.topSpacing, 4);
      expect(
        lines.firstWhere((l) => l.lineText.startsWith('AFTER')).topSpacing,
        6,
      );
      final headingBlock = parsed.fullContent
          .split('\n')
          .map(EpubParagraphMarker.tryParse)
          .singleWhere((b) => b?.heading != null);
      expect(headingBlock!.heading!.level, 2);
      expect(headingBlock.paragraph!.left.resolve(20, 360), 23);
      expect(
        pages.any((p) => p.anchorLineForTarget('O/a.xhtml#picture') != null),
        isTrue,
      );
      expect(
        pages
            .expand((p) => p.lines)
            .expand((l) => l.chars)
            .any((c) => c.isSuperscript && c.linkTarget == 'O/a.xhtml#note'),
        isTrue,
      );
    },
    skip: Platform.environment['EPUB_IMAGE_VALIDATION_ROOT'] == null,
  );
}
