import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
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
          final currentVisible = visible(parsed.fullContent);
          final oldVisible = visible(before);
          final evidence = <String, Object?>{
            'book': number,
            'chapters': chapters.length,
            'sourceSha256': sample['sha256'],
            'oldLength': before.length,
            'newLength': parsed.fullContent.length,
            'visibleEqual': currentVisible == oldVisible,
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
            final aligns = <String, int>{};
            for (final page in pages) {
              for (final line in page.lines) {
                aligns.update(
                  line.alignment.name,
                  (n) => n + 1,
                  ifAbsent: () => 1,
                );
                if (line.isImage) images++;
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
