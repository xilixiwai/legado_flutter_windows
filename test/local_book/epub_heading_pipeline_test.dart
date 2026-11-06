import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:path/path.dart' as p;
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/model/local_book/epub_document_context.dart';
import 'package:legado_windows/model/local_book/epub_style_resolver.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/page_entities/text_page.dart';
import 'package:legado_windows/ui/reader/painter/text_page_painter.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';
import 'package:legado_windows/utils/path_utils.dart';

String compact(String value) =>
    EpubContentMarker.stripForDisplay(value).replaceAll(RegExp(r'\s+'), '');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final root = Platform.environment['EPUB_HEADING_VALIDATION_ROOT'];
  final samplesPath = Platform.environment['EPUB_HEADING_SAMPLES_JSON'];
  late AppDatabase db;
  late LocalBookReaderService reader;
  void inside(String path) => expect(
    p.isWithin(p.canonicalize(root!), p.canonicalize(path)),
    isTrue,
    reason: 'All EPUB output must remain isolated: $path',
  );
  setUp(() async {
    if (root == null) return;
    inside(Directory.current.path);
    PathUtils.init();
    PathUtils.usePrivateStorage(false);
    inside(PathUtils.dataDir);
    inside(PathUtils.logDir);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    reader = LocalBookReaderService(db);
    await (FontLoader('epub-stage1-test')..addFont(
          File(
            r'C:\Windows\Fonts\msyh.ttc',
          ).readAsBytes().then(ByteData.sublistView),
        ))
        .load();
  });
  tearDown(() async {
    if (root != null) await db.close();
  });
  const config = ReadConfig(
    fontFamily: 'epub-stage1-test',
    fontSize: 19,
    lineHeight: 1.6,
  );
  Future<List<int>> paint(TextPage page) async {
    final images = <String, ui.Image>{};
    for (final line in page.lines.where((l) => l.isImage)) {
      inside(line.imagePath!);
      final codec = await ui.instantiateImageCodec(
        await File(line.imagePath!).readAsBytes(),
      );
      images[line.imagePath!] = (await codec.getNextFrame()).image;
      codec.dispose();
    }
    final recorder = ui.PictureRecorder();
    TextPagePainter(
      page: page,
      config: config,
      inlineImages: images,
    ).paint(ui.Canvas(recorder), const ui.Size(650, 650));
    final picture = recorder.endRecording();
    final image = await picture.toImage(650, 650);
    final bytes = (await image.toByteData(
      format: ui.ImageByteFormat.png,
    ))!.buffer.asUint8List();
    image.dispose();
    picture.dispose();
    for (final image in images.values) {
      image.dispose();
    }
    return bytes;
  }

  Future<void> safeParse(File file) async {
    inside(file.path);
    final url = 'local://${file.path}';
    for (final path in [
      PathUtils.getEpubCachePath(url),
      PathUtils.getEpubCacheMetaPath(url),
      PathUtils.getEpubAssetDir(url),
    ]) {
      inside(path);
    }
    for (final entry
        in ZipDecoder().decodeBytes(await file.readAsBytes()).files) {
      final path = p.posix.normalize(entry.name.replaceAll('\\', '/'));
      expect(
        path.startsWith('../') ||
            p.posix.isAbsolute(path) ||
            path.contains(':'),
        isFalse,
      );
    }
  }

  test(
    'original headings survive TOC slicing, nested links, breaks and hidden-heading fallback',
    () async {
      final file = File(p.join(root!, 'synthetic', 'headings.epub'));
      await file.parent.create(recursive: true);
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
            '<package><metadata><title>Headings</title></metadata><manifest><item id="a" href="a.xhtml" media-type="application/xhtml+xml"/><item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/></manifest><spine toc="toc"><itemref idref="a"/></spine></package>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'O/toc.ncx',
            '<ncx><navMap><navPoint><navLabel><text>TOC first</text></navLabel><content src="a.xhtml#start"/></navPoint><navPoint><navLabel><text>TOC hidden</text></navLabel><content src="a.xhtml#next"/></navPoint></navMap></ncx>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'O/a.xhtml',
            '<html><head><style>h1{font-size:2em;font-weight:800;text-align:right;margin:10% 0 1em}.small{font-size:.5em;font-weight:400}.hidden{display:none}</style></head><body>'
                '<h1 class="original"><span id="start" class="small">Chapter</span><br/><a href="#target" id="child">Original</a></h1>'
                '<p>Body</p><h3><br/>Edges<br/></h3><a href="#target"><h2>Linked heading</h2><p>Linked body</p></a>'
                '<div id="next"><h1 class="hidden">Invisible</h1><p id="target">Destination</p></div></body></html>',
          ),
        );
      await file.writeAsBytes(ZipEncoder().encode(archive));
      await safeParse(file);
      final result = await EpubParser().parse(file);
      final first = result.fullContent.substring(
        result.chapters.first.startIndex,
        result.chapters.first.endIndex,
      );
      expect(first, isNot(contains('TOC first')));
      expect(
        EpubContentMarker.stripForDisplay(first),
        contains('Chapter\u2028Original'),
      );
      expect(result.fullContent, isNot(contains('Invisible')));
      expect(result.fullContent, contains('TOC hidden'));
      final pages = PageProvider(
        config: config,
        pageWidth: 650,
        pageHeight: 650,
      ).paginate(content: first, chapterIndex: 0, chapterTitle: 'TOC first');
      final lines = pages.expand((p) => p.lines).toList();
      expect(lines.where((l) => l.titleLevel == 1).map((l) => l.lineText), [
        'Chapter',
        'Original',
      ]);
      expect(lines.first.chars.first.headingFontSize, 19);
      expect(lines.where((l) => l.titleLevel == 3).map((l) => l.lineText), [
        '',
        'Edges',
        '',
      ]);
      expect(lines[1].chars.first.headingWeight, 800);
      expect(
        lines[1].chars.every((c) => c.linkTarget == 'O/a.xhtml#target'),
        isTrue,
      );
      expect(pages.first.anchorLineForTarget('O/a.xhtml#child'), 1);
      expect(await paint(pages.first), isNotEmpty);
    },
    skip: root == null
        ? 'Requires isolated EPUB_HEADING_VALIDATION_ROOT'
        : false,
  );

  if (root == null || samplesPath == null) return;
  final samples = jsonDecode(File(samplesPath).readAsStringSync()) as List;
  for (var number = 0; number < samples.length; number++) {
    final index = number;
    test(
      'real headings $index: XHTML/CSS to Service, pages, Painter, anchors and source deltas',
      () async {
        final sample = samples[index] as Map;
        final file = File(sample['copy']);
        await safeParse(file);
        expect(
          sha256.convert(await file.readAsBytes()).toString(),
          sample['sha256'],
        );
        final baseline =
            jsonDecode(await File(sample['baseline']).readAsString()) as Map;
        final before = await File(sample['before']).readAsString();
        final result = await EpubParser().parse(file);
        final chapters = result.chapters
            .map(
              (c) => ChapterInfo(
                title: c.title,
                startByte: c.startIndex,
                endByte: c.endIndex,
                isVolume: c.isVolume,
                level: c.level,
                parentId: c.parentId,
              ),
            )
            .toList();
        final oldChapters = baseline['chapterData'] as List;
        expect(
          chapters.map((c) => c.title),
          oldChapters.map((c) => c['title']),
        );
        await reader.saveChaptersToDb(result.book.bookUrl, chapters);
        final stored = await reader.getChaptersFromDb(result.book);
        expect(
          stored.map((c) => [c.title, c.startByte, c.endByte]),
          chapters.map((c) => [c.title, c.startByte, c.endByte]),
        );
        final output = File(p.join(root, 'evidence', 'headings-$index.json'));
        final evidence = <String, Object?>{
          'book': index,
          'sourceSha256': sample['sha256'],
          'oldLength': before.length,
          'newLength': result.fullContent.length,
        };
        await File(
          p.join(root, 'evidence', 'headings-$index-after.txt'),
        ).writeAsString(result.fullContent);
        final allPages = <List<TextPage>>[];
        final chapterData = <Map<String, Object?>>[];
        final headingBlocks =
            <({EpubHeading heading, String text, String alignment})>[];
        var painted = 0;
        var images = 0;
        for (var i = 0; i < stored.length; i++) {
          final c = stored[i];
          final old = oldChapters[i];
          final raw = await reader.readChapterContent(result.book, c);
          expect(raw, result.fullContent.substring(c.startByte, c.endByte));
          final oldRaw = before.substring(old['start'], old['end']);
          final oldText = compact(oldRaw),
              newText = compact(raw),
              title = compact(c.title);
          // The only permitted visible-text delta is suppression of the injected
          // TOC title. Original headings formerly replaced by that title restore
          // the identical words, including explicit breaks and source anchors.
          final delta = oldText == newText
              ? 'same-visible-words'
              : oldText.startsWith(title) &&
                    oldText.substring(title.length) == newText
              ? 'removed-synthetic-toc-title'
              : 'UNEXPLAINED';
          if (delta == 'UNEXPLAINED') {
            evidence.addAll({
              'stoppedChapter': i,
              'title': c.title,
              'oldVisible': oldText,
              'newVisible': newText,
            });
            await output.writeAsString(jsonEncode(evidence));
          }
          expect(
            delta,
            isNot('UNEXPLAINED'),
            reason:
                'Stop on unexplained content difference: book $index chapter $i',
          );
          for (final line in raw.split('\n')) {
            final block = EpubParagraphMarker.tryParse(line);
            if (block?.heading != null) {
              headingBlocks.add((
                heading: block!.heading!,
                text: block.text,
                alignment: block.alignment,
              ));
            }
          }
          // Mirror the production ReadPage removal of an unstyled synthetic title.
          final readerContent = raw.trimLeft().startsWith(c.title)
              ? raw.trimLeft().substring(c.title.length).trimLeft()
              : raw;
          final pages =
              PageProvider(
                config: config,
                pageWidth: 650,
                pageHeight: 650,
              ).paginate(
                content: readerContent,
                chapterIndex: i,
                chapterTitle: c.title,
              );
          expect(pages, isNotEmpty);
          allPages.add(pages);
          final search = displayTextForSearch(readerContent);
          for (final page in pages) {
            var height = 0.0;
            for (final line in page.lines) {
              height += line.topSpacing + line.lineHeight;
              if (line.isImage) images++;
              if (line.titleLevel > 0 &&
                  !line.isImage &&
                  line.chars.isNotEmpty) {
                expect(
                  search.substring(
                    line.startOffset,
                    line.startOffset + line.lineText.length,
                  ),
                  line.lineText,
                );
                expect(
                  line.chars.every(
                    (c) => c.headingFontSize != null && c.headingWeight != null,
                  ),
                  isTrue,
                );
                expect(
                  line.chars.every(
                    (c) =>
                        line.headingBaseline >= c.headingBaseline &&
                        line.lineHeight >=
                            line.headingBaseline +
                                c.height -
                                c.headingBaseline -
                                1e-6,
                  ),
                  isTrue,
                );
              }
            }
            expect(
              height,
              lessThanOrEqualTo(650 - config.pagePaddingVertical * 2 + 1e-6),
            );
            if (page.lines.any((l) => l.titleLevel > 0 || l.isImage)) {
              final png = await paint(page);
              expect(png, isNotEmpty);
              painted++;
              if (page.lines.any((l) => l.titleLevel > 0) && i < 8) {
                await File(
                  p.join(
                    root,
                    'evidence',
                    'heading-$index-$i-${page.pageIndex}.png',
                  ),
                ).writeAsBytes(png);
              }
            }
          }
          chapterData.add({
            'title': c.title,
            'start': c.startByte,
            'end': c.endByte,
            'oldStart': old['start'],
            'oldEnd': old['end'],
            'visibleDelta': delta,
            'pageStartOffsets': pages.map((p) => p.startOffset).toList(),
            'oldPageStartOffsets': old['productionPageStartOffsets'],
          });
        }
        final archive = ZipDecoder().decodeBytes(await file.readAsBytes());
        final sourceHeadings = <Map<String, Object?>>[];
        for (final entry in archive.files.where(
          (e) =>
              e.isFile &&
              (e.name.endsWith('.xhtml') || e.name.endsWith('.html')),
        )) {
          final context = EpubDocumentContext(
            entry.name,
            utf8.decode(entry.readBytes()!),
          );
          final resolver = EpubStyleResolver(context, archive);
          for (final h in context.document.querySelectorAll(
            'h1,h2,h3,h4,h5,h6',
          )) {
            final style = resolver.computedStyleFor(h);
            if (style.isHidden ||
                h.text.trim().isEmpty && h.querySelector('img,image') == null) {
              continue;
            }
            final sourceText = compact(h.text);
            final matches = headingBlocks
                .where(
                  (b) =>
                      b.heading.document == entry.name &&
                      b.heading.level == int.parse(h.localName!.substring(1)) &&
                      b.heading.attributes.toString() ==
                          h.attributes
                              .map((k, v) => MapEntry(k.toString(), v))
                              .toString() &&
                      sourceText.contains(compact(b.text)),
                )
                .toList();
            expect(
              matches,
              isNotEmpty,
              reason: 'Original heading must survive: ${entry.name} ${h.text}',
            );
            final renderedText = matches
                .map((m) => compact(m.text))
                .where((t) => t.isNotEmpty)
                .toList();
            expect(
              renderedText.any((t) => t == sourceText) ||
                  renderedText.join().contains(sourceText),
              isTrue,
              reason:
                  'All original heading children survive: ${entry.name} ${h.text}',
            );
            final textNodes = <dom.Text>[];
            void collect(dom.Node node) {
              if (node is dom.Element &&
                  resolver.computedStyleFor(node).isHidden) {
                return;
              }
              if (node is dom.Text && node.text.trim().isNotEmpty) {
                textNodes.add(node);
              }
              for (final child in node.nodes) {
                collect(child);
              }
            }

            collect(h);
            for (final node in textNodes) {
              final expected = resolver
                  .computedStyleFor(node.parent!)
                  .headingTypography;
              final runs = matches
                  .expand((m) => parseStyledContent(m.text))
                  .where((s) => compact(s.text).contains(compact(node.text)));
              expect(
                runs.any(
                  (r) =>
                      r.headingTypography?.toJson().toString() ==
                      expected.toJson().toString(),
                ),
                isTrue,
                reason:
                    'Child computed typography reaches marker: ${entry.name} ${node.text}',
              );
            }
            sourceHeadings.add({
              'document': entry.name,
              'tag': h.localName,
              'attributes': h.attributes.map(
                (k, v) => MapEntry(k.toString(), v),
              ),
              'text': h.text,
              'typography': style.headingTypography.toJson(),
              'marginTop': style.headingMarginTop.toJson(),
              'marginBottom': style.headingMarginBottom.toJson(),
              'alignment': style.markerAlignment,
              'textNodesChecked': textNodes.length,
            });
          }
        }
        var linked = 0;
        var displaySpans = 0;
        var displayAnchors = 0;
        if (index == 3) {
          const classes = {
            'calibre5': 'center',
            'calibre8': 'center',
            'calibre15': 'center',
            'calibre18': 'center',
            'calibre34': 'center',
            'calibre94': 'center',
            'calibre14': 'right',
          };
          final actual = <String, int>{};
          for (final raw in result.fullContent.split('\n')) {
            final block = EpubParagraphMarker.tryParse(raw);
            if (block == null) continue;
            final key = '${block.alignment}|${compact(block.text)}';
            actual.update(key, (n) => n + 1, ifAbsent: () => 1);
          }
          final expected = <String, int>{};
          for (final entry in archive.files.where(
            (e) => e.name.endsWith('.xhtml'),
          )) {
            final doc = EpubDocumentContext(
              entry.name,
              utf8.decode(entry.readBytes()!),
            );
            for (final span in doc.document.querySelectorAll('span')) {
              final matches = span.classes.where(classes.containsKey).toList();
              if (matches.isEmpty) continue;
              final alignment = classes[matches.single]!;
              final key = '$alignment|${compact(span.text)}';
              expected.update(key, (n) => n + 1, ifAbsent: () => 1);
              displaySpans++;
              if (span.id.isNotEmpty) {
                final target = '${entry.name}#${span.id}';
                final chapter = await reader.findEpubAnchorChapter(
                  result.book,
                  stored,
                  EpubAnchorMarker.encode(span.id, documentPath: entry.name),
                );
                expect(chapter, isNotNull, reason: target);
                final page = allPages[chapter!].firstWhere(
                  (p) => p.anchorLineForTarget(target) != null,
                );
                expect(
                  page.lines[page.anchorLineForTarget(target)!].alignment.name,
                  alignment,
                );
                displayAnchors++;
              }
            }
          }
          for (final entry in expected.entries) {
            expect(actual[entry.key], entry.value, reason: entry.key);
          }
          expect(displaySpans, 250);
          expect(displayAnchors, 14);
        }
        if (index == 0) {
          final links =
              jsonDecode(await File(sample['links']).readAsString()) as Map;
          for (final link in links['internalLinks'] as List) {
            final target = "${link['alternate']}#${link['fragment']}";
            final chapter = await reader.findEpubAnchorChapter(
              result.book,
              stored,
              EpubAnchorMarker.encode(
                link['fragment'],
                documentPath: link['alternate'],
              ),
            );
            expect(chapter, isNotNull, reason: target);
            final pages = allPages[chapter!]
                .where((p) => p.anchorLineForTarget(target) != null)
                .toList();
            expect(pages, isNotEmpty, reason: target);
            expect(
              pages
                  .first
                  .lines[pages.first.anchorLineForTarget(target)!]
                  .lineText,
              isNotEmpty,
            );
            linked++;
          }
          expect(linked, 197);
        }
        evidence.addAll({
          'chapterData': chapterData,
          'sourceHeadings': sourceHeadings,
          'headingBlocks': headingBlocks.length,
          'paintedPages': painted,
          'imageLines': images,
          'linksPassed': linked,
          'displaySpansPassed': displaySpans,
          'displayAnchorsPassed': displayAnchors,
        });
        expect(sourceHeadings.length, [78, 96, 182, 162][index]);
        await output.writeAsString(jsonEncode(evidence));
        expect(
          sha256.convert(await file.readAsBytes()).toString(),
          sample['sha256'],
        );
      },
      timeout: const Timeout(Duration(minutes: 5)),
    );
  }
}
