import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';
import 'package:legado_windows/utils/path_utils.dart';

void main() {
  late File epubFile;
  late String bookUrl;

  setUp(() async {
    PathUtils.init();
    PathUtils.usePrivateStorage(false);
    await PathUtils.ensureDirectories();

    final imageBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAYAAAD0In+KAAAADUlEQVR42mNk+M/wHwAF/gL+Jb4XWQAAAABJRU5ErkJggg==',
    );
    final archive = Archive()
      ..addFile(
        ArchiveFile.string('META-INF/container.xml', '''<?xml version="1.0"?>
<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>'''),
      )
      ..addFile(
        ArchiveFile.string('OEBPS/content.opf', '''<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="2.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>Image Book</dc:title>
    <dc:creator>Tester</dc:creator>
  </metadata>
  <manifest>
    <item id="chapter" href="chapter.xhtml" media-type="application/xhtml+xml"/>
    <item id="image" href="images/chart.png" media-type="image/png"/>
  </manifest>
  <spine><itemref idref="chapter"/></spine>
</package>'''),
      )
      ..addFile(
        ArchiveFile.string(
          'OEBPS/chapter.xhtml',
          '<html><body><h1>Chapter One</h1><p>Before chart.</p>'
              '<img src="images/chart.png"/><p>After chart.</p></body></html>',
        ),
      )
      ..addFile(
        ArchiveFile('OEBPS/images/chart.png', imageBytes.length, imageBytes),
      );

    epubFile = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}'
      'legado_epub_image_${DateTime.now().microsecondsSinceEpoch}.epub',
    );
    await epubFile.writeAsBytes(ZipEncoder().encode(archive)!);
    bookUrl = 'local://${epubFile.path}';
  });

  tearDown(() async {
    if (await epubFile.exists()) await epubFile.delete();
    for (final path in [
      PathUtils.getEpubCachePath(bookUrl),
      PathUtils.getEpubCacheMetaPath(bookUrl),
    ]) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    final assets = Directory(PathUtils.getEpubAssetDir(bookUrl));
    if (await assets.exists()) await assets.delete(recursive: true);
  });

  test(
    'EPUB extracts images and keeps an inline marker in chapter content',
    () async {
      await EpubParser().parse(epubFile);
      final cachedContent = await File(
        PathUtils.getEpubCachePath(bookUrl),
      ).readAsString();
      final markers = EpubImageMarker.extract(cachedContent);

      expect(RegExp('Chapter One').allMatches(cachedContent), hasLength(1));
      expect(markers, hasLength(1));
      expect(markers.single.width, 2);
      expect(markers.single.height, 1);
      expect(await File(markers.single.path).exists(), isTrue);
      expect(await EpubParser.isCacheValid(epubFile, bookUrl), isTrue);

      await File(markers.single.path).delete();
      expect(
        await Directory(PathUtils.getEpubAssetDir(bookUrl)).exists(),
        isTrue,
      );
      expect(await EpubParser.isCacheValid(epubFile, bookUrl), isFalse);
    },
  );

  test(
    'PageProvider converts an EPUB image marker into a scaled image line',
    () {
      final marker = EpubImageMarker.encode(
        path: r'C:\cache\chart.png',
        width: 400,
        height: 200,
      );
      final provider = PageProvider(
        config: const ReadConfig(
          pagePaddingHorizontal: 20,
          pagePaddingVertical: 20,
        ),
        pageWidth: 240,
        pageHeight: 400,
      );

      final pages = provider.paginate(
        content: marker,
        chapterIndex: 0,
        chapterTitle: 'Chapter One',
      );
      final imageLine = pages
          .expand((page) => page.lines)
          .singleWhere((line) => line.isImage);

      expect(imageLine.imagePath, r'C:\cache\chart.png');
      expect(imageLine.imageWidth, 200);
      expect(imageLine.imageHeight, 100);
    },
  );

  test(
    'PageProvider keeps a long EPUB image attached to its caption and splits it',
    () {
      final marker = EpubImageMarker.encode(
        path: r'C:\cache\table.jpg',
        width: 1388,
        height: 1500,
      );
      final provider = PageProvider(
        config: const ReadConfig(),
        pageWidth: 1743,
        pageHeight: 921,
      );

      final pages = provider.paginate(
        content:
            '${EpubParagraphMarker.encode('center', '表1 成熟技术与破坏性技术')}\n'
            '${EpubParagraphMarker.encode('center', marker)}',
        chapterIndex: 0,
      );
      final imageLines = pages
          .expand((page) => page.lines)
          .where((line) => line.isImage)
          .toList();

      expect(pages, hasLength(2));
      expect(pages.first.lines.first.lineText, endsWith('表1 成熟技术与破坏性技术'));
      expect(pages.first.lines.any((line) => line.isImage), isTrue);
      expect(imageLines, hasLength(2));
      expect(imageLines.first.imageSourceTop, 0);
      expect(imageLines.first.imageSourceHeight, inInclusiveRange(0.4, 0.7));
      expect(
        imageLines.last.imageSourceTop,
        closeTo(imageLines.first.imageSourceHeight, 0.001),
      );
      expect(
        imageLines.first.imageSourceHeight + imageLines.last.imageSourceHeight,
        closeTo(1, 0.001),
      );
    },
  );
}
