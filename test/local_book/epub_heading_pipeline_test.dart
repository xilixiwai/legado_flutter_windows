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
import 'package:legado_windows/ui/reader/page_entities/text_char.dart';
import 'package:legado_windows/ui/reader/page_entities/text_line.dart';
import 'package:legado_windows/ui/reader/painter/text_page_painter.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';
import 'package:legado_windows/utils/path_utils.dart';

String compact(String value) =>
    EpubContentMarker.stripForDisplay(value).replaceAll(RegExp(r'\s+'), '');

String scriptComparisonText(String value) => value
    .replaceAll(
      RegExp(r'\[\[LEGADO_EPUB_SCRIPT\|[^\]]+\]\]|\[\[/LEGADO_EPUB_SCRIPT\]\]'),
      '',
    )
    .replaceAllMapped(
      RegExp(r'(\[\[LEGADO_EPUB_LINK\|[^|]+\|)[01](\]\])'),
      (m) => '${m[1]}0${m[2]}',
    );

// An isolated book URL changes the extracted asset directory, never its image
// identity. Keep the basename and dimensions while comparing cache contents.
String stableImagePaths(String value) => value
    .replaceAllMapped(
      RegExp(r'(\[\[LEGADO_EPUB_IMAGE\|[^|\]]+\|\d+\|\d+)\|s:[^\]]+\]\]'),
      (m) => '${m[1]}]]',
    )
    .replaceAllMapped(
      RegExp(r'\[\[LEGADO_EPUB_IMAGE\|([^|]+)\|'),
      (m) =>
          '[[LEGADO_EPUB_IMAGE|${Uri.encodeComponent(p.windows.basename(Uri.decodeComponent(m[1]!)))}|',
    );

// Page offsets count the parsed segment stream (not raw XHTML/cache markers).
// Normalize only asset paths, retaining all layout metadata and body offsets.
List<int> normalizedListPageOffsets(String raw, Iterable<int> offsets) {
  final stream = parseStyledContent(raw)
      .map((s) => s.text)
      .join()
      .replaceAll(RegExp(r'\[\[LEGADO_EPUB_ANCHOR\|[^\]]+\]\]'), '');
  return offsets.map((offset) {
    return stream
        .substring(0, offset)
        .replaceAllMapped(
          RegExp(r'\[\[LEGADO_EPUB_IMAGE\|([^|]+)\|'),
          (m) =>
              '[[LEGADO_EPUB_IMAGE|${Uri.encodeComponent(p.windows.basename(Uri.decodeComponent(m[1]!)))}|',
        )
        .length;
  }).toList();
}

// The only permitted D4 conversion: merge the exact two previously split
// sentences, retaining both outer margins and every other cached character.
String expectedInlineCache(String old) {
  final lines = old.split('\n');
  for (var i = 1; i + 1 < lines.length; i++) {
    final image = EpubImageMarker.tryParse(lines[i]);
    if (image == null ||
        !{
          'image_016.jpg',
          'image_125.jpg',
        }.contains(p.windows.basename(image.path))) {
      continue;
    }
    final before = EpubParagraphMarker.tryParse(lines[i - 1])!;
    final after = EpubParagraphMarker.tryParse(lines[i + 1])!;
    expect(before.text, endsWith('按钮'));
    expect(after.text, startsWith('，等待文心一言生成内容。'));
    expect(image.style.width!.px, 17);
    lines[i - 1] = EpubParagraphMarker.encode(
      before.alignment,
      '${before.text}${EpubImageMarker.encodeInline(image)}${after.text}',
      paragraph: before.paragraph!.withMargins(
        bottom: after.paragraph!.after.single,
      ),
    );
    lines.removeRange(i, i + 2);
  }
  return lines.join('\n');
}

String canonicalImagePaths(String raw) => raw.replaceAllMapped(
  RegExp(r'(\[\[LEGADO_EPUB_(?:INLINE_)?IMAGE\|)([^|]+)\|'),
  (m) =>
      '${m[1]}${Uri.encodeComponent(p.windows.basename(Uri.decodeComponent(m[2]!)))}|',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final checkInline =
      Platform.environment['EPUB_INLINE_IMAGE_VALIDATION_ROOT'] != null;
  final checkLists = Platform.environment['EPUB_LIST_VALIDATION_ROOT'] != null;
  final checkImages =
      Platform.environment['EPUB_IMAGE_VALIDATION_ROOT'] != null;
  final root = Platform.environment['EPUB_HEADING_VALIDATION_ROOT'];
  final samplesPath = Platform.environment['EPUB_HEADING_SAMPLES_JSON'];
  final checkEmphasis =
      Platform.environment['EPUB_EMPHASIS_VALIDATION_ROOT'] != null &&
      Platform.environment['EPUB_PARAGRAPH_VALIDATION_ROOT'] == null;
  final checkScripts =
      Platform.environment['EPUB_SCRIPT_VALIDATION_ROOT'] != null &&
      Platform.environment['EPUB_PARAGRAPH_VALIDATION_ROOT'] == null;
  final checkParagraphs =
      Platform.environment['EPUB_PARAGRAPH_VALIDATION_ROOT'] != null;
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
  final config = ReadConfig(
    fontFamily: 'epub-stage1-test',
    fontSize: 19,
    lineHeight: 1.6,
    indentSource: checkParagraphs
        ? ParagraphStyleSource.automatic
        : ParagraphStyleSource.legacyUnknown,
    lineHeightSource: checkParagraphs
        ? ParagraphStyleSource.automatic
        : ParagraphStyleSource.legacyUnknown,
    paragraphSpacingSource: checkParagraphs
        ? ParagraphStyleSource.automatic
        : ParagraphStyleSource.legacyUnknown,
  );
  Future<List<int>> paint(TextPage page) async {
    final images = <String, ui.Image>{};
    final paths = {
      for (final l in page.lines)
        if (l.isImage) l.imagePath!,
      for (final l in page.lines)
        for (final c in l.chars)
          if (c.inlineImage != null) c.inlineImage!.path,
    };
    for (final path in paths) {
      inside(path);
      final codec = await ui.instantiateImageCodec(
        await File(path).readAsBytes(),
      );
      images[path] = (await codec.getNextFrame()).image;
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
                '<div style="font-weight:800;font-style:italic"><a href="#target"><p id="body">AA<strong>BB<span style="font-weight:normal;font-style:normal">CC</span>DD</strong><br/>EE</p><p>FF</p></a></div>'
                '<p>GG<img src="dot.png"/>HH<sup><a href="#target"><b>12</b></a></sup></p>'
                '<div id="next"><h1 class="hidden">Invisible</h1><p id="target">Destination</p></div></body></html>',
          ),
        )
        ..addFile(
          ArchiveFile.bytes(
            'O/dot.png',
            base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aC1EAAAAASUVORK5CYII=',
            ),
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
      final segments = parseStyledContent(first);
      for (final expected in [
        ('AA', 800, true),
        ('BB', 700, true),
        ('CC', 400, false),
        ('DD', 700, true),
        ('EE', 800, true),
        ('FF', 800, true),
      ]) {
        final run = segments.singleWhere((s) => s.text == expected.$1);
        expect(run.emphasis!.weight, expected.$2);
        expect(run.emphasis!.italic, expected.$3);
        expect(run.linkTarget, 'O/a.xhtml#target');
      }
      expect(
        segments
            .where((s) => s.text.contains('GG') || s.text.contains('HH'))
            .every((s) => s.emphasis == null),
        isTrue,
      );
      expect(lines.where((l) => l.isImage), isEmpty);
      expect(
        lines.expand((l) => l.chars).where((c) => c.inlineImage != null),
        hasLength(1),
      );
      expect(
        lines
            .singleWhere((l) => l.chars.any((c) => c.inlineImage != null))
            .plainText,
        contains('GGHH'),
      );
      expect(
        pages.any((p) => p.anchorLineForTarget('O/a.xhtml#body') != null),
        isTrue,
      );
      final footnote = lines
          .expand((l) => l.chars)
          .where((c) => c.isSuperscript)
          .toList();
      expect(footnote.map((c) => c.char).join(), '12');
      expect(
        footnote.every(
          (c) =>
              c.epubEmphasis?.weight == 700 &&
              c.linkTarget == 'O/a.xhtml#target',
        ),
        isTrue,
      );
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
        if (checkInline) {
          expect(
            canonicalImagePaths(result.fullContent),
            canonicalImagePaths(expectedInlineCache(before)),
            reason:
                'Only the two approved sentence merges and isolated asset paths may change',
          );
          expect(
            RegExp(
              RegExp.escape(EpubImageMarker.inlinePrefix),
            ).allMatches(result.fullContent).length,
            index == 3 ? 2 : 0,
          );
        }
        if (checkScripts) {
          expect(
            stableImagePaths(scriptComparisonText(result.fullContent)),
            stableImagePaths(scriptComparisonText(before)),
            reason:
                'Only script markers, inverse-link footnote flags and isolated asset paths may change',
          );
        } else if (checkEmphasis) {
          expect(
            result.fullContent.replaceAll(
              RegExp(
                r'\[\[LEGADO_EPUB_EM\|(?:[1-9]00)?\|[01]?\]\]|\[\[/LEGADO_EPUB_EM\]\]',
              ),
              '',
            ),
            before,
            reason:
                'Only emphasis markers may alter the original cache; stop on any other difference',
          );
        }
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
          if (checkScripts)
            'scriptMarkerCharacters':
                result.fullContent.length -
                result.fullContent
                    .replaceAll(
                      RegExp(
                        r'\[\[LEGADO_EPUB_SCRIPT\|[^\]]+\]\]|\[\[/LEGADO_EPUB_SCRIPT\]\]',
                      ),
                      '',
                    )
                    .length,
          if (checkScripts)
            'assetPathLengthDelta':
                result.fullContent.length -
                stableImagePaths(result.fullContent).length -
                before.length +
                stableImagePaths(before).length,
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
        var emphasisPainted = 0;
        var emphasisChars = 0;
        var maxHeadingMetricDelta = 0.0;
        final bodyChars = <TextChar>[];
        for (var i = 0; i < stored.length; i++) {
          final c = stored[i];
          final old = oldChapters[i];
          final raw = await reader.readChapterContent(result.book, c);
          expect(raw, result.fullContent.substring(c.startByte, c.endByte));
          final oldRaw = before.substring(old['start'], old['end']);
          final comparisonOldRaw = checkInline
              ? expectedInlineCache(oldRaw)
              : oldRaw;
          final oldText = compact(
                checkScripts || checkParagraphs
                    ? stableImagePaths(comparisonOldRaw)
                    : comparisonOldRaw,
              ),
              newText = compact(
                checkScripts || checkParagraphs ? stableImagePaths(raw) : raw,
              ),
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
          if (checkScripts || checkParagraphs) {
            expect(delta, 'same-visible-words');
            expect(
              EpubContentMarker.stripForDisplay(stableImagePaths(raw)),
              EpubContentMarker.stripForDisplay(
                stableImagePaths(comparisonOldRaw),
              ),
              reason:
                  'Visible characters and whitespace must remain byte-for-byte identical',
            );
          }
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
          if (checkImages &&
              (!checkLists ||
                  !pages.any((p) => p.lines.any((l) => l.listItem != null)))) {
            final oldReaderContent =
                comparisonOldRaw.trimLeft().startsWith(c.title)
                ? comparisonOldRaw
                      .trimLeft()
                      .substring(c.title.length)
                      .trimLeft()
                : comparisonOldRaw;
            final oldPages =
                PageProvider(
                  config: config,
                  pageWidth: 650,
                  pageHeight: 650,
                ).paginate(
                  content: oldReaderContent,
                  chapterIndex: i,
                  chapterTitle: c.title,
                );
            List<Object?> textGeometry(List<TextPage> pages) => [
              for (final line
                  in pages.expand((p) => p.lines).where((l) => !l.isImage))
                [
                  line.lineText,
                  line.lineHeight,
                  line.lineWidth,
                  line.leftInset,
                  line.layoutWidth,
                  line.alignment.name,
                  line.titleLevel,
                  for (final char in line.chars)
                    [
                      char.char,
                      char.width,
                      char.height,
                      char.linkTarget,
                      char.isSuperscript,
                      char.headingFontSize,
                      char.headingWeight,
                      char.bodyFontSize,
                      char.baselineShift,
                    ],
                ],
            ];
            expect(
              textGeometry(pages),
              textGeometry(oldPages),
              reason: 'D2 must not change A/B/C/D1 text geometry',
            );
          }
          if (checkEmphasis) {
            final headings = pages
                .expand((p) => p.lines)
                .where((l) => l.titleLevel > 0)
                .map(
                  (l) => {
                    'text': l.lineText,
                    'level': l.titleLevel,
                    'alignment': l.alignment.name,
                    'height': l.lineHeight,
                    'spacing': l.topSpacing,
                    'chars': l.chars
                        .map(
                          (c) => [
                            c.headingFontSize,
                            c.headingWeight,
                            c.width,
                            c.height,
                          ],
                        )
                        .toList(),
                  },
                )
                .toList();
            final oldHeadings = old['headingLines'] as List;
            expect(headings.length, oldHeadings.length);
            void matchMetric(List current, List previous, int n) {
              final difference = ((current[n] as num) - (previous[n] as num))
                  .abs()
                  .toDouble();
              if (difference > maxHeadingMetricDelta) {
                maxHeadingMetricDelta = difference;
              }
              expect(difference, lessThan(.001));
              current[n] = previous[n];
            }

            for (var h = 0; h < headings.length; h++) {
              final chars = headings[h]['chars'] as List;
              final oldChars = oldHeadings[h]['chars'] as List;
              expect(chars.length, oldChars.length);
              for (var n = 0; n < chars.length; n++) {
                // Skia's glyph cache may round the same fractional font size
                // differently when body glyphs prime it. Keep all other fields exact.
                matchMetric(chars[n], oldChars[n], 2);
                matchMetric(chars[n], oldChars[n], 3);
              }
              final heights = [headings[h]['height']];
              matchMetric(heights, [oldHeadings[h]['height']], 0);
              headings[h]['height'] = heights.single!;
            }
            expect(
              headings,
              oldHeadings,
              reason: 'Stage A typography and line breaks stay identical',
            );
          }
          allPages.add(pages);
          final search = displayTextForSearch(readerContent);
          for (final page in pages) {
            var height = 0.0;
            for (final line in page.lines) {
              height += line.topSpacing + line.lineHeight;
              if (line.isImage) images++;
              if ((checkEmphasis || checkParagraphs) &&
                  !line.isImage &&
                  !line.isTitle) {
                bodyChars.addAll(line.chars);
                emphasisChars += line.chars
                    .where((c) => c.epubEmphasis?.isEmpty == false)
                    .length;
                final text = line.lineText.startsWith('　　')
                    ? line.lineText.substring(2)
                    : line.lineText;
                expect(
                  search.substring(
                    line.startOffset,
                    line.startOffset + text.length,
                  ),
                  text.replaceAll(EpubImageMarker.objectCharacter, '\u2060'),
                );
                if (checkScripts || checkParagraphs) {
                  if (line.chars.any(
                    (c) => c.bodyFontSize != null || c.isSuperscript,
                  )) {
                    expect(
                      line.bodyBaseline,
                      isNotNull,
                      reason:
                          'Scripts/footnotes after br also require shared character geometry',
                    );
                  }
                  final positions = line.characterLefts(
                    650 - config.pagePaddingHorizontal * 2,
                  );
                  for (var n = 0; n < line.chars.length; n++) {
                    final rect = line.characterRect(n, positions);
                    expect(rect.top, greaterThanOrEqualTo(-1e-6));
                    expect(
                      rect.bottom,
                      lessThanOrEqualTo(line.lineHeight + 1e-6),
                    );
                  }
                }
              }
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
            final hasEmphasis =
                (checkEmphasis || checkParagraphs) &&
                page.lines.any(
                  (l) =>
                      l.titleLevel == 0 &&
                      l.chars.any((c) => c.epubEmphasis?.isEmpty == false),
                );
            final hasScript =
                (checkScripts || checkParagraphs) &&
                page.lines.any(
                  (l) => l.chars.any((c) => c.bodyFontSize != null),
                );
            if (page.lines.any((l) => l.titleLevel > 0 || l.isImage) ||
                hasEmphasis ||
                hasScript) {
              final png = await paint(page);
              expect(png, isNotEmpty);
              painted++;
              if (hasEmphasis) {
                if (emphasisPainted < 3) {
                  await File(
                    p.join(
                      root,
                      'evidence',
                      'emphasis-$index-$emphasisPainted.png',
                    ),
                  ).writeAsBytes(png);
                }
                emphasisPainted++;
              }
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
            'oldPageStartOffsets': checkParagraphs
                ? old['pageStartOffsets']
                : old['productionPageStartOffsets'],
            if (checkLists) ...{
              'normalizedPageStartOffsets': normalizedListPageOffsets(
                readerContent,
                pages.map((p) => p.startOffset),
              ),
              'normalizedOldPageStartOffsets': normalizedListPageOffsets(
                oldRaw.trimLeft().startsWith(c.title)
                    ? oldRaw.trimLeft().substring(c.title.length).trimLeft()
                    : oldRaw,
                (old['pageStartOffsets'] as List).cast<int>(),
              ),
            },
            if (checkParagraphs)
              'legacyPageStartOffsets':
                  PageProvider(
                        config: config.copyWith(
                          indentSource: ParagraphStyleSource.legacyUnknown,
                          lineHeightSource: ParagraphStyleSource.legacyUnknown,
                          paragraphSpacingSource:
                              ParagraphStyleSource.legacyUnknown,
                        ),
                        pageWidth: 650,
                        pageHeight: 650,
                      )
                      .paginate(
                        content: readerContent,
                        chapterIndex: i,
                        chapterTitle: c.title,
                      )
                      .map((p) => p.startOffset)
                      .toList(),
            if (checkEmphasis &&
                jsonEncode(pages.map((p) => p.startOffset).toList()) !=
                    jsonEncode(old['productionPageStartOffsets']))
              'withoutAuthorEmphasisPageStartOffsets':
                  PageProvider(config: config, pageWidth: 650, pageHeight: 650)
                      .paginate(
                        content: oldRaw.trimLeft().startsWith(c.title)
                            ? oldRaw
                                  .trimLeft()
                                  .substring(c.title.length)
                                  .trimLeft()
                            : oldRaw,
                        chapterIndex: i,
                        chapterTitle: c.title,
                      )
                      .map((p) => p.startOffset)
                      .toList(),
          });
        }
        final archive = ZipDecoder().decodeBytes(await file.readAsBytes());

        final listSamples = <Map<String, Object?>>[];
        var listsPassed = 0;
        if (checkLists) {
          final blocks = result.fullContent
              .split('\n')
              .map(EpubParagraphMarker.tryParse)
              .where((b) => b?.paragraph?.listItem != null)
              .toList();
          final drawn = <String, List<Map<String, Object?>>>{};
          for (final page in allPages.expand((p) => p)) {
            var y = config.pagePaddingVertical;
            for (final line in page.lines) {
              y += line.topSpacing;
              final item = line.listItem;
              if (item != null) {
                final marker = line.listMarkerRect(
                  650,
                  config.pagePaddingHorizontal,
                  y,
                );
                if (marker != null) {
                  expect(
                    marker.left,
                    greaterThanOrEqualTo(config.pagePaddingHorizontal - 1e-6),
                  );
                  expect(
                    marker.bottom,
                    lessThanOrEqualTo(y + line.lineHeight + 1e-6),
                  );
                  expect(marker.top, greaterThanOrEqualTo(y - 1e-6));
                  expect(
                    marker.right,
                    lessThanOrEqualTo(
                      line.leftInPage(650, config.pagePaddingHorizontal),
                    ),
                  );
                }
                (drawn[item.id] ??= []).add({
                  'chapter': page.chapterIndex,
                  'page': page.pageIndex,
                  'offset': line.startOffset,
                  'text': line.lineText,
                  'depth': item.depth,
                  'leftInset': line.leftInset,
                  'availableWidth': line.layoutWidth,
                  'top': y,
                  'height': line.lineHeight,
                  'label': line.listMarker?.text,
                  if (marker != null)
                    'markerRect': [
                      marker.left,
                      marker.top,
                      marker.width,
                      marker.height,
                    ],
                });
              }
              y += line.lineHeight;
            }
          }
          for (final entry in archive.files.where(
            (e) => e.name.endsWith('.html') || e.name.endsWith('.xhtml'),
          )) {
            final doc = EpubDocumentContext(
              entry.name,
              utf8.decode(entry.readBytes()!),
            );
            final resolver = EpubStyleResolver(doc, archive);
            final nodes = doc.document.querySelectorAll('li');
            final lists = doc.document.querySelectorAll('ul, ol');
            listsPassed += lists.length;
            for (var n = 0; n < nodes.length; n++) {
              final node = nodes[n], parent = node.parent!;
              if (parent.localName != 'ul' && parent.localName != 'ol') {
                continue;
              }
              final id = '${entry.name}#li$n';
              final itemBlocks = blocks
                  .where((b) => b!.paragraph!.listItem!.id == id)
                  .toList();
              expect(itemBlocks, isNotEmpty, reason: id);
              final first = itemBlocks
                  .where((b) => b!.paragraph!.listItem!.first)
                  .toList();
              expect(first, hasLength(1), reason: id);
              final item = first.single!.paragraph!.listItem!;
              var ordinal = int.tryParse(parent.attributes['start'] ?? '') ?? 1;
              for (final sibling in parent.children.where(
                (e) => e.localName == 'li',
              )) {
                if (parent.localName == 'ol') {
                  ordinal =
                      int.tryParse(sibling.attributes['value'] ?? '') ??
                      ordinal;
                }
                if (identical(sibling, node)) break;
                ordinal++;
              }
              expect(item.ordinal, ordinal, reason: id);
              expect(item.type, resolver.computedStyleFor(node).listStyleType);
              final lines = drawn[id]!;
              final marked = lines.where((l) => l['label'] != null).toList();
              expect(marked, hasLength(item.label.isEmpty ? 0 : 1), reason: id);
              if (item.label.isNotEmpty) {
                expect(marked.single['label'], item.label);
              }
              if (index == 1) expect(item.label, '•');
              if (index == 2) expect(item.label, '$ordinal.');
              if (index == 3) expect(item.type, 'none');
              listSamples.add({
                'document': entry.name,
                'sourceItem': n,
                'xhtml': node.outerHtml,
                'listAttributes': parent.attributes.map(
                  (k, v) => MapEntry(k.toString(), v),
                ),
                'computedType': item.type,
                'cache': item.toJson(),
                'paragraphs': itemBlocks.length,
                'geometry': lines,
              });
            }
          }
          expect(listsPassed, [18, 5, 13, 1][index]);
          expect(listSamples, hasLength([65, 24, 94, 1][index]));
          expect(
            blocks.where((b) => b!.paragraph!.listItem!.first),
            hasLength(listSamples.length),
          );
          if (index == 0) {
            expect(
              listSamples
                  .map((s) => (s['cache'] as Map)['g'] as List)
                  .map((g) => g.length)
                  .toSet(),
              {1, 2, 3},
            );
          }
          final page = allPages
              .expand((p) => p)
              .firstWhere((p) => p.lines.any((l) => l.listItem != null));
          await File(
            p.join(root, 'evidence', 'list-$index.png'),
          ).writeAsBytes(await paint(page));
        }

        final inlineSamples = <Map<String, Object?>>[];
        if (checkInline) {
          for (final pages in allPages) {
            for (final page in pages) {
              var y = config.pagePaddingVertical;
              for (final line in page.lines) {
                y += line.topSpacing;
                for (var n = 0; n < line.chars.length; n++) {
                  final char = line.chars[n], image = char.inlineImage;
                  if (image == null) continue;
                  final name = p.windows.basename(image.path);
                  expect(index, 3);
                  expect({'image_016.jpg', 'image_125.jpg'}, contains(name));
                  expect(char.width, 17);
                  expect(char.height, closeTo(17 * 61 / 74, 1e-9));
                  expect(n, greaterThan(0));
                  expect(n, lessThan(line.chars.length - 1));
                  expect(line.plainText, contains('发送'));
                  expect(line.plainText, contains('，等待'));
                  final rect = line
                      .characterRect(n, line.characterLefts(610))
                      .shift(
                        ui.Offset(
                          line.leftInPage(650, config.pagePaddingHorizontal),
                          y,
                        ),
                      );
                  expect(
                    rect.bottom,
                    lessThanOrEqualTo(650 - config.pagePaddingVertical),
                  );
                  final source = archive.files.singleWhere(
                    (e) => e.name.endsWith(
                      name == 'image_016.jpg'
                          ? 'Section0001_0003.xhtml'
                          : 'Section0001_0007.xhtml',
                    ),
                  );
                  final context = EpubDocumentContext(
                    source.name,
                    utf8.decode(source.readBytes()!),
                  );
                  final node = context.document
                      .querySelectorAll('img')
                      .singleWhere((e) => e.attributes['src']!.endsWith(name));
                  final css = EpubStyleResolver(
                    context,
                    archive,
                  ).computedStyleFor(node);
                  expect(css.isBlock, isFalse);
                  expect(css.verticalAlign, 'baseline');
                  expect(css.image.width!.px, 17);
                  inlineSamples.add({
                    'source': source.name,
                    'xhtml': node.parent!.outerHtml,
                    'css': css.image.encode(),
                    'chapter': page.chapterIndex,
                    'page': page.pageIndex,
                    'offset': line.startOffset,
                    'width': char.width,
                    'height': char.height,
                    'rect': [rect.left, rect.top, rect.right, rect.bottom],
                    'lineHeight': line.lineHeight,
                    'plainText': line.plainText,
                    'copyText': page.pageText,
                  });
                  await File(
                    p.join(root, 'evidence', 'inline-$name.png'),
                  ).writeAsBytes(await paint(page));
                }
                y += line.lineHeight;
              }
            }
          }
          expect(inlineSamples.length, index == 3 ? 2 : 0);
        }
        final imageSamples = <Map<String, Object?>>[];
        final imageGeometry = <Map<String, Object?>>[];
        if (checkImages) {
          final oldImages = EpubImageMarker.extract(before);
          final newImages = EpubImageMarker.extract(result.fullContent);
          expect(newImages.length, oldImages.length);
          for (var n = 0; n < newImages.length; n++) {
            expect(
              p.windows.basename(newImages[n].path),
              p.windows.basename(oldImages[n].path),
            );
            expect(
              (newImages[n].width, newImages[n].height),
              (oldImages[n].width, oldImages[n].height),
            );
          }
          for (final pages in allPages) {
            final occurrences = <int, List<TextLine>>{};
            for (final page in pages) {
              var y = config.pagePaddingVertical;
              for (final line in page.lines) {
                y += line.topSpacing;
                if (line.isImage) {
                  (occurrences[line.startOffset] ??= []).add(line);
                  final rect = line.imageRect(
                    650,
                    config.pagePaddingHorizontal,
                    y,
                  );
                  expect(
                    rect.top,
                    greaterThanOrEqualTo(config.pagePaddingVertical),
                  );
                  expect(
                    rect.bottom,
                    lessThanOrEqualTo(650 - config.pagePaddingVertical + 1e-6),
                  );
                  expect(rect.left, greaterThanOrEqualTo(-1e-6));
                  expect(rect.right, lessThanOrEqualTo(650 + 1e-6));
                  imageGeometry.add({
                    'chapter': page.chapterIndex,
                    'page': page.pageIndex,
                    'offset': line.startOffset,
                    'path': p.windows.basename(line.imagePath!),
                    'width': line.imageWidth,
                    'height': line.imageHeight,
                    'sourceTop': line.imageSourceTop,
                    'sourceHeight': line.imageSourceHeight,
                    'left': rect.left,
                    'top': rect.top,
                    'availableWidth': line.layoutWidth,
                    'alignment': line.alignment.name,
                    'topSpacing': line.topSpacing,
                    'link': line.imageLinkTarget,
                  });
                }
                y += line.lineHeight;
              }
            }
            for (final slices in occurrences.values) {
              var end = 0.0;
              for (final line in slices) {
                expect(line.imageSourceTop, closeTo(end, 1e-9));
                expect(line.imageSourceHeight, greaterThan(0));
                end += line.imageSourceHeight;
                expect(line.imageWidth, slices.first.imageWidth);
              }
              expect(end, closeTo(1, 1e-9));
              final intrinsic = newImages.firstWhere(
                (m) => m.path == slices.first.imagePath,
              );
              final fullHeight = slices.fold<double>(
                0,
                (v, l) => v + l.imageHeight,
              );
              expect(
                slices.first.imageWidth / fullHeight,
                closeTo(intrinsic.width / intrinsic.height, 1e-8),
              );
              expect(
                slices.first.imageWidth,
                lessThanOrEqualTo(intrinsic.width + 1e-8),
              );
              expect(fullHeight, lessThanOrEqualTo(intrinsic.height + 1e-8));
            }
          }
          for (final entry in archive.files.where(
            (e) => e.name.endsWith('.xhtml') || e.name.endsWith('.html'),
          )) {
            final doc = EpubDocumentContext(
              entry.name,
              utf8.decode(entry.readBytes()!),
            );
            final resolver = EpubStyleResolver(doc, archive);
            for (final node in doc.document.querySelectorAll('img')) {
              final relevant =
                  index == 0 && entry.name.endsWith('part0003.xhtml') ||
                  index == 2 && node.classes.contains('h-pic') ||
                  index == 3 && node.classes.contains('calibre21');
              if (!relevant) continue;
              final src = node.attributes['src']!;
              // A resource may recur in different documents or several times
              // in one chapter. Match the source document and occurrence, not
              // the first geometry that happens to use the same basename.
              final sourceUses = doc.document
                  .querySelectorAll('img')
                  .where((n) => n.attributes['src'] == src)
                  .toList();
              final sourceUse = sourceUses.indexOf(node);
              final chapterMatches = <int>[
                for (var c = 0; c < stored.length; c++)
                  if (result.fullContent
                      .substring(stored[c].startByte, stored[c].endByte)
                      .split('\n')
                      .map(EpubParagraphMarker.tryParse)
                      .any((b) => b?.heading?.document == entry.name))
                    c,
              ];
              expect(chapterMatches, hasLength(1), reason: entry.name);
              final chapter = chapterMatches.single;
              final matches =
                  EpubImageMarker.extract(
                        result.fullContent.substring(
                          stored[chapter].startByte,
                          stored[chapter].endByte,
                        ),
                      )
                      .where(
                        (m) =>
                            p.windows.basename(m.path) == p.posix.basename(src),
                      )
                      .toList();
              if (matches.isEmpty) {
                continue; // e.g. an existing noteref bubble, not a block image
              }
              final computed = resolver.computedStyleFor(node);
              expect(matches, hasLength(sourceUses.length), reason: src);
              final marker = matches[sourceUse];
              if (index == 0 && (marker.width != 150 || marker.height != 94)) {
                continue;
              }
              expect(marker.style.encode(), computed.image.encode());
              final geometries = imageGeometry
                  .where(
                    (g) =>
                        g['chapter'] == chapter &&
                        g['path'] == p.posix.basename(src) &&
                        g['sourceTop'] == 0.0,
                  )
                  .toList();
              expect(geometries, hasLength(sourceUses.length), reason: src);
              final g = geometries[sourceUse];
              final fullHeight =
                  (g['height'] as double) / (g['sourceHeight'] as double);
              if (index == 0) {
                expect(g['alignment'], 'right');
                expect(g['width'], 150);
                expect(fullHeight, 94);
                expect(
                  g['left'],
                  // body.calibre's original 5pt right margin is inside the page padding.
                  closeTo(
                    650 - config.pagePaddingHorizontal - 5 * 4 / 3 - 150,
                    1e-6,
                  ),
                );
              }
              if (index == 3) {
                expect(marker.width, 185);
                expect(marker.height, 160);
                expect(marker.style.width!.px, 32);
                expect(g['width'], 32);
                expect(fullHeight, closeTo(32 * 160 / 185, 1e-6));
              }
              if (index == 2) {
                expect(marker.height, 201);
                expect(
                  fullHeight,
                  closeTo(
                    computed.headingTypography.fontSize.resolve(19) * 2,
                    1e-6,
                  ),
                );
              }
              imageSamples.add({
                'document': entry.name,
                'sourceOccurrence': sourceUse,
                'xhtml': node.outerHtml,
                'parent': node.parent?.outerHtml,
                'intrinsic': [marker.width, marker.height],
                'cachedConstraints': Uri.decodeComponent(marker.style.encode()),
                'computedFontSize': computed.headingTypography.fontSize.resolve(
                  19,
                ),
                'geometry': g,
                'fullHeight': fullHeight,
                'diagnostics': resolver.diagnostics,
              });
              if (imageSamples.length <= 3) {
                final page = allPages[g['chapter'] as int][g['page'] as int];
                await File(
                  p.join(
                    root,
                    'evidence',
                    'image-$index-${imageSamples.length}.png',
                  ),
                ).writeAsBytes(await paint(page));
              }
            }
          }
          if (index != 1) {
            expect(
              imageSamples,
              isNotEmpty,
              reason: 'Required real image sample must be exercised',
            );
          }
        }

        final paragraphSamples = <Map<String, Object?>>[];
        if (checkParagraphs && (index == 1 || index == 2)) {
          final path = index == 1
              ? 'text/part0067.html'
              : 'OEBPS/Text/chapter04.xhtml';
          final entry = archive.findFile(path)!;
          final doc = EpubDocumentContext(
            path,
            utf8.decode(entry.readBytes()!),
          );
          final resolver = EpubStyleResolver(doc, archive);
          final nodes = doc.document.querySelectorAll(
            index == 1 ? 'p.preface-text1' : 'blockquote p',
          );
          expect(nodes, isNotEmpty);
          for (final node in nodes) {
            final phrase = compact(node.text);
            if (phrase.length < 12) continue;
            final prefix = phrase.substring(0, 12);
            final block = result.fullContent
                .split('\n')
                .map(EpubParagraphMarker.tryParse)
                .where(
                  (b) =>
                      b?.paragraph != null &&
                      compact(b!.text).startsWith(prefix),
                )
                .first;
            final style = resolver.computedStyleFor(node);
            final paragraph = block!.paragraph!;
            final page = allPages
                .expand((v) => v)
                .firstWhere(
                  (p) => p.lines.any(
                    (l) => compact(l.lineText).startsWith(prefix),
                  ),
                );
            final line = page.lines.firstWhere(
              (l) => compact(l.lineText).startsWith(prefix),
            );
            expect(paragraph.left.resolve(19, 610), greaterThan(0));
            expect(
              line.leftInset,
              closeTo(
                paragraph.left.resolve(19, 610) +
                    (paragraph.indent?.resolve(19, 610) ?? 38),
                1e-6,
              ),
            );
            if (index == 1) {
              expect(
                paragraph.indent!.resolve(19, 610),
                closeTo(-1.3 * 19, 1e-6),
              );
              // body.calibre contributes its own 5pt inside the user's page padding.
              expect(
                paragraph.left.resolve(19, 610),
                closeTo(1.3 * 19 + 5 * 4 / 3, 1e-6),
              );
            } else {
              expect(paragraph.right.resolve(19, 610), greaterThan(0));
              expect(
                paragraph.lineHeight!.resolve(19, 610),
                closeTo(style.headingTypography.height(19), 1e-6),
              );
              expect(
                line.lineHeight,
                greaterThanOrEqualTo(
                  paragraph.lineHeight!.resolve(19, 610) - 1e-6,
                ),
              );
            }
            paragraphSamples.add({
              'document': path,
              'text': node.text,
              'sourceIndent': style.textIndent?.toJson(),
              'sourceMarginLeft': style.marginLeft.toJson(),
              'sourceLineHeight': style.headingTypography.lineHeight?.toJson(),
              'paragraph': Uri.decodeComponent(paragraph.encode()),
              'left': line.leftInset,
              'width': line.layoutWidth,
              'lineHeight': line.lineHeight,
              'topSpacing': line.topSpacing,
              'page': page.pageIndex,
              'offset': line.startOffset,
            });
            if (paragraphSamples.length <= 2) {
              await File(
                p.join(
                  root,
                  'evidence',
                  'paragraph-$index-${paragraphSamples.length}.png',
                ),
              ).writeAsBytes(await paint(page));
            }
          }
          expect(paragraphSamples, isNotEmpty);
        }
        final scriptSamples = <Map<String, Object?>>[];
        if (checkScripts || checkParagraphs) {
          final examples = [
            [
              (
                'OEBPS/Text/part0010.xhtml',
                'sup.calibre10',
                '42',
                '1.4×242',
                5,
                2,
              ),
            ],
            [('text/part0067.html', 'sub.calibre5', '2', 'CO2', 2, 1)],
            <(String, String, String, String, int, int)>[],
            [
              (
                'EPUB/xhtml/Section0001_0011.xhtml',
                'sup.calibre91',
                '2',
                '180m2',
                4,
                1,
              ),
              (
                'EPUB/xhtml/Section0001_0012.xhtml',
                'sub.calibre96',
                '[',
                '参考文献[1]',
                4,
                3,
              ),
            ],
          ][index];
          expect(
            bodyChars.where((c) => c.bodyFontSize != null).length,
            [11, 2, 0, 4][index],
          );
          final notePattern = RegExp(r'\[\[LEGADO_EPUB_LINK\|[^|]+\|1\]\]');
          final newNotes = notePattern.allMatches(result.fullContent).length;
          final oldNotes = notePattern.allMatches(before).length;
          expect(
            newNotes - oldNotes,
            checkParagraphs ? 0 : [66, 4, 0, 0][index],
          );
          evidence['footnoteFlagsAdded'] = newNotes - oldNotes;
          evidence['scriptCharacters'] = bodyChars
              .where((c) => c.bodyFontSize != null)
              .length;
          for (final ex in examples) {
            final entry = archive.findFile(ex.$1)!;
            final doc = EpubDocumentContext(
              entry.name,
              utf8.decode(entry.readBytes()!),
            );
            final element = doc.document
                .querySelectorAll(ex.$2)
                .firstWhere((e) => e.text == ex.$3);
            final style = EpubStyleResolver(
              doc,
              archive,
            ).computedStyleFor(element).script!;
            TextPage? found;
            List<TextChar>? matched;
            for (final page in allPages.expand((v) => v)) {
              final chars = page.lines
                  .where((l) => !l.isTitle && !l.isImage)
                  .expand((l) => l.chars)
                  .toList();
              final text = chars.map((c) => c.char).join();
              final at = text.indexOf(ex.$4);
              if (at < 0) continue;
              final run = chars.sublist(at + ex.$5, at + ex.$5 + ex.$6);
              if (run.any((c) => c.bodyFontSize == null)) continue;
              for (final c in run) {
                expect(
                  c.bodyFontSize,
                  closeTo(style.fontSize.resolve(config.fontSize), 1e-6),
                );
                expect(
                  c.baselineShift,
                  closeTo(style.shift.resolve(config.fontSize), 1e-6),
                );
                expect(c.isSuperscript, isFalse);
              }
              found = page;
              matched = run;
              break;
            }
            expect(found, isNotNull, reason: ex.$4);
            final png = 'script-$index-${scriptSamples.length}.png';
            await File(
              p.join(root, 'evidence', png),
            ).writeAsBytes(await paint(found!));
            scriptSamples.add({
              'document': ex.$1,
              'selector': ex.$2,
              'text': ex.$4,
              'fontSize': matched!.first.bodyFontSize,
              'shift': matched.first.baselineShift,
              'png': png,
            });
          }
        }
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
        final emphasisSamples = <Map<String, Object?>>[];
        if (checkEmphasis || checkParagraphs) {
          final examples = [
            [
              (
                'OEBPS/Text/part0008.xhtml',
                'i.calibre12',
                'PLoS ONE',
                null,
                true,
              ),
            ],
            [
              (
                'text/part0004.html',
                'p.bodytext-zh',
                '我们想象的边界即世界的边界',
                700,
                null,
              ),
              (
                'text/part0007.html',
                'i.calibre3',
                'Fasciculus Medicinae',
                null,
                true,
              ),
            ],
            [
              (
                'OEBPS/Text/epilogue.xhtml',
                'b',
                '1.企业的资源分布取决于客户和投资者',
                800,
                null,
              ),
              (
                'OEBPS/Text/chapter01.xhtml',
                'span.italic',
                'Data Sources',
                null,
                true,
              ),
            ],
            [
              (
                'EPUB/xhtml/Section0001_0009.xhtml',
                'span.calibre16',
                '职场创新',
                700,
                null,
              ),
            ],
          ][index];
          final bodyText = bodyChars.map((c) => c.char).join();
          for (final example in examples) {
            final entry = archive.findFile(example.$1)!;
            final context = EpubDocumentContext(
              entry.name,
              utf8.decode(entry.readBytes()!),
            );
            final resolver = EpubStyleResolver(context, archive);
            final element = context.document
                .querySelectorAll(example.$2)
                .firstWhere((e) => e.text.contains(example.$3));
            final sourceStyle = resolver.computedStyleFor(element).emphasis;
            if (example.$4 != null) expect(sourceStyle.weight, example.$4);
            if (example.$5 != null) expect(sourceStyle.italic, example.$5);
            var found = false;
            for (
              var at = bodyText.indexOf(example.$3);
              at >= 0;
              at = bodyText.indexOf(example.$3, at + 1)
            ) {
              if (bodyChars
                  .sublist(at, at + example.$3.length)
                  .every(
                    (c) =>
                        c.epubEmphasis?.weight == sourceStyle.weight &&
                        c.epubEmphasis?.italic == sourceStyle.italic,
                  )) {
                found = true;
                break;
              }
            }
            expect(
              found,
              isTrue,
              reason:
                  'Source author style must reach painted body characters: ${example.$3}',
            );
            final samplePage = allPages.expand((p) => p).firstWhere((page) {
              final chars = page.lines
                  .where((l) => !l.isTitle && !l.isImage)
                  .expand((l) => l.chars)
                  .toList();
              final text = chars.map((c) => c.char).join();
              for (
                var at = text.indexOf(example.$3);
                at >= 0;
                at = text.indexOf(example.$3, at + 1)
              ) {
                if (chars
                    .sublist(at, at + example.$3.length)
                    .every(
                      (c) =>
                          c.epubEmphasis?.weight == sourceStyle.weight &&
                          c.epubEmphasis?.italic == sourceStyle.italic,
                    )) {
                  return true;
                }
              }
              return false;
            });
            final samplePng =
                'emphasis-sample-$index-${emphasisSamples.length}.png';
            await File(
              p.join(root, 'evidence', samplePng),
            ).writeAsBytes(await paint(samplePage));
            emphasisSamples.add({
              'document': example.$1,
              'selector': example.$2,
              'text': example.$3,
              'weight': sourceStyle.weight,
              'italic': sourceStyle.italic,
              'png': samplePng,
            });
          }
          expect(emphasisPainted, greaterThan(0));
        }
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
          if (checkLists) 'listsPassed': listsPassed,
          if (checkLists) 'listSamples': listSamples,
          'sourceHeadings': sourceHeadings,
          'headingBlocks': headingBlocks.length,
          'paintedPages': painted,
          'imageLines': images,
          if (checkInline) 'inlineSamples': inlineSamples,
          if (checkImages) 'imageSamples': imageSamples,
          if (checkImages) 'imageGeometry': imageGeometry,
          'emphasisChars': emphasisChars,
          'emphasisPaintedPages': emphasisPainted,
          'emphasisSamples': emphasisSamples,
          'maxHeadingMetricDelta': maxHeadingMetricDelta,
          'linksPassed': linked,
          if (checkParagraphs) 'paragraphSamples': paragraphSamples,
          'displaySpansPassed': displaySpans,
          'displayAnchorsPassed': displayAnchors,
          if (checkScripts) 'scriptSamples': scriptSamples,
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
