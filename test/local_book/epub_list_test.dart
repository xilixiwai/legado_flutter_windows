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

const listConfig = ReadConfig(
  fontSize: 20,
  paragraphSpacing: 0,
  pagePaddingHorizontal: 20,
  pagePaddingVertical: 20,
  indentSource: ParagraphStyleSource.automatic,
);

Future<String> parseList(
  String body, {
  String? toc,
  String name = 'lists',
}) async {
  final root = Platform.environment['EPUB_LIST_VALIDATION_ROOT']!;
  expect(Directory.current.path.startsWith(root), isTrue);
  final a = Archive()
    ..addFile(
      ArchiveFile.string(
        'META-INF/container.xml',
        '<container><rootfiles><rootfile full-path="O/book.opf"/></rootfiles></container>',
      ),
    )
    ..addFile(
      ArchiveFile.string(
        'O/book.opf',
        '<package><metadata><title>Lists</title></metadata><manifest><item id="a" href="a.xhtml" media-type="application/xhtml+xml"/><item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/><item id="i" href="x.png" media-type="image/png"/></manifest><spine toc="toc"><itemref idref="a"/></spine></package>',
      ),
    )
    ..addFile(
      ArchiveFile.string('O/a.xhtml', '<html><body>$body</body></html>'),
    )
    ..addFile(
      ArchiveFile.bytes(
        'O/x.png',
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAYAAAD0In+KAAAADUlEQVR42mNk+M/wHwAF/gL+Jb4XWQAAAABJRU5ErkJggg==',
        ),
      ),
    );
  if (toc != null) a.addFile(ArchiveFile.string('O/toc.ncx', toc));
  final f = File('$root/inputs/$name.epub');
  await f.writeAsBytes(ZipEncoder().encode(a));
  return (await EpubParser().parse(f)).fullContent;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final isolated = Platform.environment['EPUB_LIST_VALIDATION_ROOT'] != null;
  test(
    'finite list styles inherit, reset, cascade and preserve explicit none',
    () {
      final doc = EpubDocumentContext(
        'a.xhtml',
        '<html><head><style>ol{list-style:upper-roman outside}.none{list-style-type:none!important}</style></head><body><ol class="none" style="list-style-type:decimal"><li id="none">A<ul><li id="circle">B</li></ul></li></ol><ol><li id="roman">C<span id="normal" style="list-style-type:initial">D</span></li></ol></body></html>',
      );
      final r = EpubStyleResolver(doc, Archive());
      expect(
        r.computedStyleFor(doc.document.getElementById('none')!).listStyleType,
        'none',
      );
      expect(
        r
            .computedStyleFor(doc.document.getElementById('circle')!)
            .listStyleType,
        'circle',
      );
      expect(
        r.computedStyleFor(doc.document.getElementById('roman')!).listStyleType,
        'upper-roman',
      );
      expect(
        r
            .computedStyleFor(doc.document.getElementById('normal')!)
            .listStyleType,
        'disc',
      );
    },
  );
  test(
    'basic marker formats and conservative handwritten-label suppression',
    () {
      for (final (type, n, label) in [
        ('decimal', -2, '-2.'),
        ('decimal-leading-zero', 3, '03.'),
        ('upper-alpha', 27, 'AA.'),
        ('lower-roman', 14, 'xiv.'),
        ('upper-roman', 4000, '4000.'),
        ('disc', 1, '•'),
        ('circle', 1, '◦'),
        ('square', 1, '▪'),
        ('none', 1, ''),
      ]) {
        final item = EpubListItem(
          id: 'x',
          groups: ['g'],
          type: type,
          ordinal: n,
        );
        expect(item.label, label);
        expect(EpubListItem.fromJson(item.toJson()).label, label);
      }
      for (final text in [
        '1. 手写',
        '1、手写',
        '[2] 内容',
        '（三）内容',
        'II. Content',
        '• 内容',
      ]) {
        expect(EpubListItem.hasWrittenLabel(text), isTrue, reason: text);
      }
      for (final text in ['2026年', '3.14 是数值', 'A string', '一段文字']) {
        expect(EpubListItem.hasWrittenLabel(text), isFalse, reason: text);
      }
    },
  );
  test(
    'nested counters, start/value, manual and none retain first paragraph only',
    () async {
      final raw = await parseList(
        '<ol start="3"><li id="a"><p>A</p><p>More</p><ul><li>Nested</li></ul><p>After child</p></li><li value="9">B<br/>Break</li><li>C</li></ol><ol><li>1. Handwritten</li><li>2026年</li></ol><ol style="list-style-type:none"><li>None</li></ol>',
      );
      final blocks = raw
          .split('\n')
          .map(EpubParagraphMarker.tryParse)
          .where((b) => b?.paragraph?.listItem != null)
          .toList();
      final first = blocks.where((b) => b!.paragraph!.listItem!.first).toList();
      expect(first.map((b) => b!.paragraph!.listItem!.label), [
        '3.',
        '◦',
        '9.',
        '10.',
        '',
        '2.',
        '',
      ]);
      expect(blocks.first!.paragraph!.listItem!.depth, 1);
      expect(first[1]!.paragraph!.listItem!.depth, 2);
      expect(
        blocks.where(
          (b) =>
              b!.paragraph!.listItem!.id ==
              first.first!.paragraph!.listItem!.id,
        ),
        hasLength(3),
      );
      expect(
        EpubContentMarker.stripForDisplay(raw),
        contains('1. Handwritten'),
      );
      final pages = PageProvider(
        config: listConfig,
        pageWidth: 230,
        pageHeight: 170,
      ).paginate(content: raw, chapterIndex: 0);
      final lines = pages.expand((p) => p.lines).toList();
      expect(
        lines.where((l) => l.listMarker != null).map((l) => l.listMarker!.text),
        ['3.', '◦', '9.', '10.', '2.'],
      );
      expect(
        lines
            .where((l) => l.listItem?.depth == 2)
            .every((l) => l.leftInset >= 80),
        isTrue,
      );
      expect(lines.map((l) => l.lineText).join(), isNot(contains('3.')));
      expect(displayTextForSearch(raw), isNot(contains('lower-alpha')));
    },
    skip: !isolated,
  );
  test(
    'long numbered item crosses pages without repeating, shared gutter fits long numbers',
    () async {
      final raw = await parseList(
        '<ol start="100000"><li>${'甲乙丙丁' * 150}<p>SECOND PARAGRAPH</p></li><li><a href="#end"><b>LINK</b><sup>2</sup></a></li></ol><p id="end">END</p>',
        name: 'long-list',
      );
      final pages = PageProvider(
        config: listConfig,
        pageWidth: 260,
        pageHeight: 160,
      ).paginate(content: raw, chapterIndex: 0);
      expect(pages.length, greaterThan(4));
      final lines = pages.expand((p) => p.lines).toList();
      expect(
        lines.where((l) => l.listMarker != null).map((l) => l.listMarker!.text),
        ['100000.', '100001.'],
      );
      final firstLine = lines.firstWhere((l) => l.listItem != null);
      final item = firstLine.listItem!.id;
      final itemLines = lines.where((l) => l.listItem?.id == item).toList();
      expect(itemLines.map((l) => l.leftInset).toSet(), hasLength(1));
      final rect = firstLine.listMarkerRect(260, 20, 20)!;
      expect(rect.left, greaterThanOrEqualTo(20));
      expect(rect.right, lessThan(firstLine.leftInPage(260, 20)));
      expect(
        pages.any((p) => p.anchorLineForTarget('O/a.xhtml#end') != null),
        isTrue,
      );
      expect(
        lines.expand((l) => l.chars).where((c) => c.linkTarget != null),
        isNotEmpty,
      );
    },
    skip: !isolated,
  );
  test(
    'first image gets a single marker and shares list width; notes remain bubbles',
    () async {
      final raw = await parseList(
        '<ul><li><img src="x.png"/><p>Text<a href="#note"><sup><img src="x.png"/></sup></a></p></li></ul><p id="note">NOTE</p>',
        name: 'image-list',
      );
      final lines = PageProvider(
        config: listConfig,
        pageWidth: 300,
        pageHeight: 160,
      ).paginate(content: raw, chapterIndex: 0).expand((p) => p.lines).toList();
      final image = lines.singleWhere((l) => l.isImage);
      expect(image.listMarker!.text, '•');
      expect(image.imageWidth, 2);
      expect(image.leftInset, 40);
      expect(image.lineHeight, greaterThanOrEqualTo(image.listMarker!.height));
      expect(lines.where((l) => l.listMarker != null), hasLength(1));
      expect(
        lines.expand((l) => l.chars).any((c) => c.isSuperscript && c.isLink),
        isTrue,
      );
    },
    skip: !isolated,
  );
  test(
    'TOC ranges use original list ordinal and do not repeat a continued item',
    () async {
      final raw = await parseList(
        '<ol start="5"><li id="one">FIRST</li><li id="two"><p>SECOND <span id="continued">CONTINUED</span></p></li></ol>',
        name: 'list-toc',
        toc:
            '<ncx><navMap><navPoint><navLabel><text>One</text></navLabel><content src="a.xhtml#one"/></navPoint><navPoint><navLabel><text>Two</text></navLabel><content src="a.xhtml#two"/></navPoint><navPoint><navLabel><text>Three</text></navLabel><content src="a.xhtml#continued"/></navPoint></navMap></ncx>',
      );
      final items = raw
          .split('\n')
          .map(EpubParagraphMarker.tryParse)
          .map((b) => b?.paragraph?.listItem)
          .whereType<EpubListItem>()
          .toList();
      expect(items.map((i) => i.ordinal), [5, 6, 6]);
      expect(items.map((i) => i.first), [true, true, false]);
    },
    skip: !isolated,
  );
}
