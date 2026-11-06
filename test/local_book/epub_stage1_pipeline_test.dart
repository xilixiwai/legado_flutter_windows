import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html;
import 'package:html_unescape/html_unescape.dart';
import 'package:path/path.dart' as p;
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/page_entities/text_line.dart';
import 'package:legado_windows/ui/reader/page_entities/text_page.dart';
import 'package:legado_windows/ui/reader/painter/text_page_painter.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';
import 'package:legado_windows/utils/path_utils.dart';

// Uses the existing real-book probe's Service/PageProvider/Painter entry points.
// The explicit root is mandatory: a temporary source EPUB alone is NOT isolation.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final root = Platform.environment['EPUB_STAGE1_VALIDATION_ROOT'];
  final samplesPath = Platform.environment['EPUB_STAGE1_SAMPLES_JSON'];
  final enabled = root != null;
  late AppDatabase db;
  late LocalBookReaderService reader;

  void inside(String path) {
    expect(
      p.isWithin(p.canonicalize(root!), p.canonicalize(path)),
      isTrue,
      reason: 'Output must stay inside the isolated validation root: $path',
    );
  }

  void cachePaths(String url) {
    for (final path in [
      PathUtils.getEpubCachePath(url),
      PathUtils.getEpubCacheMetaPath(url),
      PathUtils.getEpubAssetDir(url),
    ]) {
      inside(path);
    }
  }

  Future<void> assetPathsBeforeParse(File file, String url) async {
    final archive = ZipDecoder().decodeBytes(await file.readAsBytes());
    for (final entry in archive.files.where((entry) => entry.isFile)) {
      final name = p.posix.normalize(entry.name.replaceAll('\\', '/'));
      expect(
        name.startsWith('../') ||
            p.posix.isAbsolute(name) ||
            name.contains(':'),
        isFalse,
        reason: 'Unsafe validation archive entry: $name',
      );
      final output = p.joinAll([
        PathUtils.getEpubAssetDir(url),
        ...name.split('/'),
      ]);
      inside(output);
      expect(
        p.isWithin(PathUtils.getEpubAssetDir(url), p.normalize(output)),
        isTrue,
      );
    }
  }

  setUp(() async {
    if (!enabled) return;
    inside(Directory.current.path);
    PathUtils.init();
    PathUtils.usePrivateStorage(false);
    inside(PathUtils.dataDir);
    inside(PathUtils.logDir);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    reader = LocalBookReaderService(db);
    final loader = FontLoader('epub-stage1-test')
      ..addFont(
        File(
          r'C:\Windows\Fonts\msyh.ttc',
        ).readAsBytes().then(ByteData.sublistView),
      );
    await loader.load();
  });
  tearDown(() async {
    if (enabled) await db.close();
  });

  Future<List<int>> paint(TextPage page, ReadConfig config) async {
    final images = <String, ui.Image>{};
    for (final line in page.lines.where((line) => line.isImage)) {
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
    for (final value in images.values) {
      value.dispose();
    }
    return bytes;
  }

  const config = ReadConfig(
    fontFamily: 'epub-stage1-test',
    fontSize: 19,
    lineHeight: 1.6,
  );
  String visible(String content) => content
      .replaceAll(RegExp(r'\[\[LEGADO_EPUB_BLOCK\|[^\]]+\]\]'), '')
      .replaceAll(RegExp(r'\[\[LEGADO_EPUB_ANCHOR\|[^\]]+\]\]'), '')
      .replaceAll(RegExp(r'\[\[LEGADO_EPUB_LINK\|[^\]]+\]\]'), '')
      .replaceAll(EpubLinkMarker.close, '')
      .replaceAll(RegExp(r'\[\[LEGADO_EPUB_IMAGE\|[^\]]+\]\]'), '[IMAGE]');

  String normalizedText(String text) => HtmlUnescape()
      .convert(text)
      .replaceAll(RegExp(r'[ \t\u00a0]+'), ' ')
      .trim();

  test(
    'display block boundaries preserve inline text, links, images and TOC anchors',
    () async {
      final file = File(p.join(root!, 'synthetic', 'display.epub'));
      inside(file.path);
      await file.parent.create(recursive: true);
      final recorder = ui.PictureRecorder();
      ui.Canvas(
        recorder,
      ).drawColor(const ui.Color(0xFF2962FF), ui.BlendMode.src);
      final picture = recorder.endRecording();
      final image = await picture.toImage(16, 16);
      final png = (await image.toByteData(
        format: ui.ImageByteFormat.png,
      ))!.buffer.asUint8List();
      image.dispose();
      picture.dispose();
      final archive = Archive()
        ..addFile(
          ArchiveFile.string(
            'META-INF/container.xml',
            '<container><rootfiles><rootfile full-path="O/content.opf"/></rootfiles></container>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'O/content.opf',
            '<package><metadata><title>块边界</title></metadata><manifest>'
                '<item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/>'
                '<item id="a" href="a.xhtml" media-type="application/xhtml+xml"/>'
                '</manifest><spine toc="toc"><itemref idref="a"/></spine></package>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'O/toc.ncx',
            '<ncx><navMap><navPoint><navLabel><text>甲章</text></navLabel>'
                '<content src="a.xhtml#start"/></navPoint><navPoint>'
                '<navLabel><text>乙章</text></navLabel><content src="a.xhtml#next"/>'
                '</navPoint></navMap></ncx>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'O/a.xhtml',
            '<html><head><style>.center{display:block;text-align:center}'
                '.right{display:block;text-align:right}</style></head><body>'
                '<p id="start" style="text-align:right">甲<span style="text-align:center">乙</span>丙</p>'
                '<p>前<span class="center" id="center">中<span>内</span></span>'
                '后<span class="right" id="right">右</span></p><p>邻段</p>'
                '<a id="blockLink" class="center" href="#target">整块链接</a>尾段'
                '<p><a href="#target">跨前<span class="center" id="linkMid">跨中</span>'
                '跨后</a>链接外</p>'
                '<p><a href="#imageTarget">图片定位</a></p>'
                '<p><span class="right" id="imageTarget"><img src="image.png"/></span></p>'
                '<p><a class="footnote" href="#target"><img src="image.png"/></a>注后</p>'
                '<section><span id="next" class="center">下一章首块</span>'
                '<p id="target">目标正文</p></section></body></html>',
          ),
        )
        ..addFile(ArchiveFile.bytes('O/image.png', png));
      await file.writeAsBytes(ZipEncoder().encode(archive));
      final url = 'local://${file.path}';
      cachePaths(url);
      await assetPathsBeforeParse(file, url);
      final parsed = await EpubParser().parse(file);
      cachePaths(url);
      expect(parsed.chapters.map((c) => c.title), ['甲章', '乙章']);
      final chapters = parsed.chapters
          .map(
            (c) => ChapterInfo(
              title: c.title,
              startByte: c.startIndex,
              endByte: c.endIndex,
            ),
          )
          .toList();
      await reader.saveChaptersToDb(url, chapters);
      final stored = await reader.getChaptersFromDb(parsed.book);
      final texts = <String>[];
      final allPages = <List<TextPage>>[];
      for (var i = 0; i < stored.length; i++) {
        final raw = await reader.readChapterContent(parsed.book, stored[i]);
        expect(
          raw,
          parsed.fullContent.substring(stored[i].startByte, stored[i].endByte),
        );
        texts.add(raw);
        final pages = PageProvider(
          config: config.copyWith(enableIndent: false),
          pageWidth: 650,
          pageHeight: 180,
        ).paginate(content: raw, chapterIndex: i);
        allPages.add(pages);
        for (final page in pages) {
          expect(
            await paint(page, config.copyWith(enableIndent: false)),
            isNotEmpty,
          );
        }
      }
      final blocks = texts.first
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
          .map((b) => (b.alignment, visible(b.text)))
          .where((b) => b.$2.isNotEmpty)
          .toList();
      expect(blocks, [
        ('right', '甲乙丙'),
        ('left', '前'),
        ('center', '中内'),
        ('left', '后'),
        ('right', '右'),
        ('left', '邻段'),
        ('center', '整块链接'),
        ('left', '尾段'),
        ('left', '跨前'),
        ('center', '跨中'),
        ('left', '跨后链接外'),
        ('left', '图片定位'),
        ('right', '[IMAGE]'),
        ('left', '注注后'),
      ]);
      expect(texts.first, isNot(contains('下一章首块')));
      expect(
        texts.last,
        contains(
          EpubParagraphMarker.encode(
            'center',
            '${EpubAnchorMarker.encode('next', documentPath: 'O/a.xhtml')}下一章首块',
          ),
        ),
      );
      final chars = allPages.first
          .expand((p) => p.lines)
          .expand((l) => l.chars);
      expect(
        chars
            .where((c) => c.linkTarget == 'O/a.xhtml#target')
            .map((c) => c.char)
            .join(),
        '整块链接跨前跨中跨后注',
      );
      for (final entry in {
        'start': (0, '甲乙丙'),
        'center': (0, '中内'),
        'right': (0, '右'),
        'blockLink': (0, '整块链接'),
        'linkMid': (0, '跨中'),
        'imageTarget': (0, ''),
        'next': (1, '下一章首块'),
        'target': (1, '目标正文'),
      }.entries) {
        final chapter = await reader.findEpubAnchorChapter(
          parsed.book,
          stored,
          EpubAnchorMarker.encode(entry.key, documentPath: 'O/a.xhtml'),
        );
        expect(chapter, entry.value.$1, reason: entry.key);
        final page = allPages[chapter!].singleWhere(
          (page) => page.anchorLineForTarget('O/a.xhtml#${entry.key}') != null,
        );
        final line =
            page.lines[page.anchorLineForTarget('O/a.xhtml#${entry.key}')!];
        expect(line.lineText, entry.value.$2, reason: entry.key);
        if (entry.key == 'imageTarget') {
          expect(line.isImage, isTrue);
          expect(line.alignment, TextLineAlignment.right);
        }
      }
      expect(EpubImageMarker.extract(parsed.fullContent), hasLength(1));
    },
    skip: !enabled
        ? 'Requires explicit isolated EPUB_STAGE1_VALIDATION_ROOT'
        : false,
  );

  test(
    'isolated TOC ancestor context, DB roundtrip, links and Painter',
    () async {
      final dir = Directory(p.join(root!, 'synthetic'));
      inside(dir.path);
      await dir.create(recursive: true);
      final file = File(p.join(dir.path, 'ranges.epub'));
      inside(file.path);
      final archive = Archive()
        ..addFile(
          ArchiveFile.string(
            'META-INF/container.xml',
            '<container><rootfiles><rootfile full-path="O/content.opf"/></rootfiles></container>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'O/content.opf',
            '<package><metadata><title>范围测试</title></metadata><manifest>'
                '<item id="toc" href="toc.ncx" media-type="application/x-dtbncx+xml"/>'
                '<item id="a" href="a.xhtml" media-type="application/xhtml+xml"/>'
                '<item id="b" href="b.xhtml" media-type="application/xhtml+xml"/>'
                '</manifest><spine toc="toc"><itemref idref="a"/><itemref idref="b"/></spine></package>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'O/toc.ncx',
            '<ncx><navMap>'
                '<navPoint><navLabel><text>甲</text></navLabel><content src="a.xhtml#one"/></navPoint>'
                '<navPoint><navLabel><text>乙</text></navLabel><content src="a.xhtml#two"/></navPoint>'
                '<navPoint><navLabel><text>丙</text></navLabel><content src="b.xhtml#root"/></navPoint>'
                '</navMap></ncx>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'O/a.xhtml',
            '<html class="lang"><head><style>html.lang body.book {text-align:justify}'
                '.outer > p {text-align:right}</style></head><body class="book" id="body">'
                '<section class="outer" id="ancestor"><p id="one"><span style="text-align:center">首段</span>'
                '<a href="b.html#target">链接</a></p><div><p id="two">次段</p></div></section></body></html>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'O/b.xhtml',
            '<html><head><style>body{text-align:center}</style></head>'
                '<body id="root"><p id="target">目标</p></body></html>',
          ),
        );
      await file.writeAsBytes(ZipEncoder().encode(archive));
      final url = 'local://${file.path}';
      cachePaths(url);
      await assetPathsBeforeParse(file, url);
      final result = await EpubParser().parse(file);
      cachePaths(url);
      expect(
        await File(PathUtils.getEpubCachePath(url)).readAsString(),
        result.fullContent,
      );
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
      await reader.saveChaptersToDb(url, chapters);
      final roundtrip = await reader.getChaptersFromDb(result.book);
      expect(
        roundtrip.map((c) => [c.title, c.startByte, c.endByte]),
        chapters.map((c) => [c.title, c.startByte, c.endByte]),
      );
      final texts = <String>[];
      for (var i = 0; i < roundtrip.length; i++) {
        final raw = await reader.readChapterContent(result.book, roundtrip[i]);
        texts.add(raw);
        final pages = PageProvider(
          config: config,
          pageWidth: 650,
          pageHeight: 650,
        ).paginate(content: raw, chapterIndex: i);
        expect(await paint(pages.first, config), isNotEmpty);
      }
      expect(texts[0], contains('[[LEGADO_EPUB_BLOCK|right]]'));
      expect(texts[1], contains('[[LEGADO_EPUB_BLOCK|justify]]'));
      expect(texts[2], contains('[[LEGADO_EPUB_BLOCK|center]]'));
      expect(texts[0], isNot(contains('次段')));
      expect(texts[1], isNot(contains('首段')));
      expect(
        result.fullContent,
        isNot(
          contains(
            EpubAnchorMarker.encode('ancestor', documentPath: 'O/a.xhtml'),
          ),
        ),
      );
      expect(
        await reader.findEpubAnchorChapter(
          result.book,
          roundtrip,
          EpubAnchorMarker.encode('root', documentPath: 'O/b.xhtml'),
        ),
        2,
      );
      expect(
        result.fullContent,
        contains(EpubLinkMarker.encodeOpen('O/b.xhtml#target')),
      );
    },
    skip: !enabled
        ? 'Requires explicit isolated EPUB_STAGE1_VALIDATION_ROOT'
        : false,
  );

  if (enabled && samplesPath != null) {
    final samples = jsonDecode(File(samplesPath).readAsStringSync()) as List;
    for (var index = 0; index < samples.length; index++) {
      final number = index;
      test(
        'real EPUB $number: same-result directory, rendering and coordinate evidence',
        () async {
          final sample = samples[number] as Map;
          final file = File(sample['copy'] as String);
          inside(file.path);
          expect(
            sha256.convert(await file.readAsBytes()).toString(),
            sample['sha256'],
          );
          final url = 'local://${file.path}';
          cachePaths(url);
          await assetPathsBeforeParse(file, url);
          final parsed = await EpubParser().parse(file);
          cachePaths(url);
          final chapters = parsed.chapters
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
          await reader.saveChaptersToDb(url, chapters);
          final stored = await reader.getChaptersFromDb(parsed.book);
          expect(
            stored.map((c) => [c.title, c.startByte, c.endByte]),
            chapters.map((c) => [c.title, c.startByte, c.endByte]),
          );
          expect(
            await File(PathUtils.getEpubCachePath(url)).readAsString(),
            parsed.fullContent,
          );
          final before = await File(sample['before'] as String).readAsString();
          final baseline = sample['baseline'] == null
              ? null
              : jsonDecode(
                      await File(sample['baseline'] as String).readAsString(),
                    )
                    as Map;
          final oldChapters = baseline?['chapterData'] as List?;
          if (oldChapters != null) {
            expect(
              chapters.map((c) => c.title),
              oldChapters.map((c) => c['title']),
              reason: 'Stop book on unexplained TOC identity/order difference',
            );
            final blockMarker = RegExp(r'\[\[LEGADO_EPUB_BLOCK\|[^\]]+\]\]');
            expect(
              parsed.fullContent.replaceAll(blockMarker, ''),
              before.replaceAll(blockMarker, ''),
              reason:
                  'Only alignment markers may change; preserve text, boundaries, links, anchors and images',
            );
          }
          // These seven source classes are the 250 verified block spans in the
          // supplied book. Keep the expectation independent of the CSS resolver.
          final displaySpans = <Map<String, String>>[];
          if (number == 3) {
            const classes = {
              'calibre5': 'center',
              'calibre8': 'center',
              'calibre15': 'center',
              'calibre18': 'center',
              'calibre34': 'center',
              'calibre94': 'center',
              'calibre14': 'right',
            };
            final archive = ZipDecoder().decodeBytes(await file.readAsBytes());
            for (final entry in archive.files.where(
              (e) =>
                  e.isFile &&
                  (e.name.endsWith('.xhtml') || e.name.endsWith('.html')),
            )) {
              final document = html.parse(utf8.decode(entry.readBytes()!));
              for (final span in document.querySelectorAll('span')) {
                final matched = span.classes
                    .where(classes.containsKey)
                    .toList();
                if (matched.isEmpty) continue;
                expect(matched, hasLength(1));
                displaySpans.add({
                  'document': entry.name,
                  'class': matched.single,
                  'alignment': classes[matched.single]!,
                  'text': normalizedText(span.text),
                  'anchor': span.id,
                });
              }
            }
            expect(displaySpans, hasLength(250));
            expect(
              displaySpans.where((s) => s['alignment'] == 'center'),
              hasLength(248),
            );
            expect(
              displaySpans.where((s) => s['alignment'] == 'right'),
              hasLength(2),
            );
          }
          final currentVisible = visible(parsed.fullContent);
          final oldVisible = visible(before);
          final evidence = <String, Object?>{
            'book': number,
            'chapters': chapters.length,
            'sourceSha256': sample['sha256'],
            'oldLength': before.length,
            'newLength': parsed.fullContent.length,
            'visibleEqual': currentVisible == oldVisible,
            if (oldChapters != null) 'onlyAlignmentMarkersChanged': true,
          };
          final out = File(p.join(root, 'evidence', 'book-$number.json'));
          inside(out.path);
          // Save the discrepancy before the assertion stops this book. No migration.
          await out.writeAsString(jsonEncode(evidence));
          final outputText = File(
            p.join(root, 'evidence', 'book-$number-after.txt'),
          );
          inside(outputText.path);
          await outputText.writeAsString(parsed.fullContent);
          expect(
            currentVisible,
            oldVisible,
            reason: 'Stop book on unexplained visible text/range difference',
          );
          final pageData = <Map<String, Object?>>[];
          final allPages = <List<TextPage>>[];
          final renderedBlocks = <String, List<Map<String, int>>>{};
          final renderedExamples = <String>{};
          var images = 0;
          for (var i = 0; i < stored.length; i++) {
            final raw = await reader.readChapterContent(parsed.book, stored[i]);
            expect(
              raw,
              parsed.fullContent.substring(
                stored[i].startByte,
                stored[i].endByte,
              ),
            );
            final pages = PageProvider(
              config: config,
              pageWidth: 650,
              pageHeight: 650,
            ).paginate(content: raw, chapterIndex: i);
            allPages.add(pages);
            final oldChapter = oldChapters?[i];
            final oldPages = oldChapter == null
                ? null
                : PageProvider(
                    config: config,
                    pageWidth: 650,
                    pageHeight: 650,
                  ).paginate(
                    content: before.substring(
                      oldChapter['start'] as int,
                      oldChapter['end'] as int,
                    ),
                    chapterIndex: i,
                  );
            final pageVisibleEqual =
                oldPages == null ||
                oldPages.length == pages.length &&
                    List.generate(
                      pages.length,
                      (j) => pages[j].pageText == oldPages[j].pageText,
                    ).every((v) => v);
            if (!pageVisibleEqual) {
              evidence['stoppedChapter'] = i;
              evidence['pageVisibleEqual'] = false;
              await out.writeAsString(jsonEncode(evidence));
            }
            expect(
              pageVisibleEqual,
              isTrue,
              reason:
                  'Stop book on unexplained page text difference in chapter $i',
            );
            final aligns = <String, int>{};
            final paragraphLines = <TextLine>[];
            var paragraphPage = 0;
            for (final page in pages) {
              for (final line in page.lines) {
                aligns.update(
                  line.alignment.name,
                  (n) => n + 1,
                  ifAbsent: () => 1,
                );
                if (line.isImage) images++;
                if (number == 3 && !line.isImage) {
                  if (paragraphLines.isEmpty) paragraphPage = page.pageIndex;
                  paragraphLines.add(line);
                  if (line.isParagraphEnd) {
                    final text = normalizedText(
                      paragraphLines.map((l) => l.lineText).join(),
                    );
                    final matches = displaySpans
                        .where((s) => s['text'] == text)
                        .toList();
                    if (matches.isNotEmpty &&
                        paragraphLines.every((l) => l.isEpubStyled)) {
                      final alignment = matches.first['alignment']!;
                      expect(
                        paragraphLines.every(
                          (l) => l.alignment.name == alignment,
                        ),
                        isTrue,
                        reason:
                            'Author display block must reach every rendered line: $text',
                      );
                      (renderedBlocks['$alignment\u0000$text'] ??= []).add({
                        'chapter': i,
                        'page': paragraphPage,
                      });
                      if (renderedExamples.add(alignment)) {
                        final png = File(
                          p.join(root, 'evidence', 'span-$alignment.png'),
                        );
                        inside(png.path);
                        await png.writeAsBytes(
                          await paint(pages[paragraphPage], config),
                        );
                      }
                    }
                    paragraphLines.clear();
                  }
                }
              }
              if (page.lines.any((line) => line.isImage)) {
                expect(await paint(page, config), isNotEmpty);
              }
            }
            expect(pages, isNotEmpty);
            pageData.add({
              'title': stored[i].title,
              'start': stored[i].startByte,
              'end': stored[i].endByte,
              'pageStartOffsets': pages
                  .map((page) => page.startOffset)
                  .toList(),
              if (oldChapter != null) ...{
                'oldStart': oldChapter['start'],
                'oldEnd': oldChapter['end'],
                'oldPageStartOffsets': oldPages!
                    .map((p) => p.startOffset)
                    .toList(),
                'pageVisibleEqual': pageVisibleEqual,
              },
              'alignments': aligns,
            });
            if (number == 0 && i == 24) {
              expect(aligns['justify'] ?? 0, greaterThan(0));
              final png = File(p.join(root, 'evidence', 'body-justify.png'));
              inside(png.path);
              await png.writeAsBytes(await paint(pages.first, config));
              final variant = PageProvider(
                config: config.copyWith(
                  fontSize: 25,
                  lineHeight: 2,
                  enableIndent: false,
                  enableJustify: false,
                ),
                pageWidth: 650,
                pageHeight: 650,
              ).paginate(content: raw, chapterIndex: i);
              expect(
                variant
                    .expand((p) => p.lines)
                    .any((l) => l.alignment.name == 'justify'),
                isTrue,
              );
              expect(
                await paint(
                  variant.first,
                  config.copyWith(
                    fontSize: 25,
                    lineHeight: 2,
                    enableIndent: false,
                    enableJustify: false,
                  ),
                ),
                isNotEmpty,
              );
            }
          }
          var linked = 0;
          if (number == 3) {
            final expected = <String, int>{};
            for (final span in displaySpans) {
              expected.update(
                '${span['alignment']}\u0000${span['text']}',
                (n) => n + 1,
                ifAbsent: () => 1,
              );
            }
            final actual = <String, int>{};
            for (final line in parsed.fullContent.split('\n')) {
              final block = EpubParagraphMarker.tryParse(line);
              if (block == null) continue;
              final key =
                  '${block.alignment}\u0000${normalizedText(visible(block.text))}';
              actual.update(key, (n) => n + 1, ifAbsent: () => 1);
            }
            for (final entry in expected.entries) {
              expect(
                actual[entry.key],
                entry.value,
                reason: 'Source span to paragraph marker',
              );
              expect(
                renderedBlocks[entry.key]?.length,
                entry.value,
                reason: 'Source span to paginated paragraph',
              );
            }
            var anchorsPassed = 0;
            for (final span in displaySpans.where(
              (s) => s['anchor']!.isNotEmpty,
            )) {
              final target = '${span['document']}#${span['anchor']}';
              final chapter = await reader.findEpubAnchorChapter(
                parsed.book,
                stored,
                EpubAnchorMarker.encode(
                  span['anchor']!,
                  documentPath: span['document'],
                ),
              );
              expect(chapter, isNotNull, reason: target);
              final page = allPages[chapter!].singleWhere(
                (page) => page.anchorLineForTarget(target) != null,
              );
              final line = page.lines[page.anchorLineForTarget(target)!];
              expect(
                span['text'],
                startsWith(normalizedText(line.lineText)),
                reason: target,
              );
              expect(line.alignment.name, span['alignment'], reason: target);
              anchorsPassed++;
            }
            expect(anchorsPassed, 14);
            final displayEvidence = File(
              p.join(root, 'evidence', 'display-spans.json'),
            );
            inside(displayEvidence.path);
            await displayEvidence.writeAsString(
              jsonEncode({
                'sourceSpans': displaySpans,
                'renderedBlocks': renderedBlocks,
                'centerPassed': 248,
                'rightPassed': 2,
                'anchorsPassed': anchorsPassed,
              }),
            );
            evidence['displaySpansPassed'] = displaySpans.length;
          }
          if (number == 0) {
            final links =
                jsonDecode(await File(sample['links'] as String).readAsString())
                    as Map;
            for (final link in links['internalLinks'] as List) {
              final target = "${link['alternate']}#${link['fragment']}";
              final chapter = await reader.findEpubAnchorChapter(
                parsed.book,
                stored,
                EpubAnchorMarker.encode(
                  link['fragment'],
                  documentPath: link['alternate'],
                ),
              );
              expect(chapter, isNotNull, reason: target);
              final pages = allPages[chapter!];
              final matches = pages
                  .where((page) => page.anchorLineForTarget(target) != null)
                  .toList();
              expect(matches, isNotEmpty, reason: target);
              expect(
                matches
                    .first
                    .lines[matches.first.anchorLineForTarget(target)!]
                    .lineText,
                isNotEmpty,
              );
              linked++;
            }
            expect(linked, 197);
          }
          evidence.addAll({
            'chapterData': pageData,
            'images': images,
            'linksPassed': linked,
          });
          if (baseline != null) expect(images, baseline['images']);
          await out.writeAsString(jsonEncode(evidence));
          expect(
            sha256.convert(await file.readAsBytes()).toString(),
            sample['sha256'],
          );
        },
        timeout: const Timeout(Duration(minutes: 4)),
      );
    }
  }
}
