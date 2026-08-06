import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/utils/path_utils.dart';

void main() {
  late File epubFile;
  late String cachePath;
  late String cacheMetaPath;

  setUpAll(() async {
    PathUtils.init();
    PathUtils.usePrivateStorage(false);
    await PathUtils.ensureDirectories();

    final archive = Archive()
      ..addFile(
        ArchiveFile.string('META-INF/container.xml', '''<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>'''),
      )
      ..addFile(
        ArchiveFile.string(
          'OEBPS/content.opf',
          '''<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="2.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>缓存键测试</dc:title>
    <dc:creator>测试作者</dc:creator>
  </metadata>
  <manifest>
    <item id="style" href="style.css" media-type="text/css"/>
    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
    <item id="chapter1" href="chapter1.xhtml" media-type="application/xhtml+xml"/>
    <item id="chapter2" href="chapter2.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine toc="ncx">
    <itemref idref="chapter1"/>
    <itemref idref="chapter2"/>
  </spine>
</package>''',
        ),
      )
      ..addFile(
        ArchiveFile.string(
          'OEBPS/toc.ncx',
          '''<?xml version="1.0" encoding="UTF-8"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
  <navMap>
    <navPoint id="chapter1"><navLabel><text>第一章</text></navLabel><content src="chapter1.xhtml"/></navPoint>
    <navPoint id="chapter2"><navLabel><text>第二章</text></navLabel><content src="chapter2.xhtml#chapter2-root"/></navPoint>
  </navMap>
</ncx>''',
        ),
      )
      ..addFile(
        ArchiveFile.string(
          'OEBPS/style.css',
          '.right-block { text-align: right; }',
        ),
      )
      ..addFile(
        ArchiveFile.string(
          'OEBPS/chapter1.xhtml',
          '<html><head><style>.center-block { text-align: center; }</style></head>'
              '<body><h1>第一章</h1>'
              '<p class="center-block">第一章正文。'
              '<a epub:type="noteref" href="#fn1">注</a></p>'
              '<p>图片脚注前<a class="footnote" href="#fn2">'
              '<img src="../Images/note.png" alt="" /></a>图片脚注后</p>'
              '<aside epub:type="footnote"><p>脚注前缀'
              '<a id="fn1"></a>脚注正文</p>'
              '<p id="fn2">图片脚注正文</p></aside>'
              '</body></html>',
        ),
      )
      ..addFile(
        ArchiveFile.string(
          'OEBPS/chapter2.xhtml',
          '<html><head><link rel="stylesheet" href="style.css"/></head>'
              '<body id="chapter2-root"><h1>第二章</h1><p class="right-block">第二章正文。</p></body></html>',
        ),
      );

    epubFile = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}legado_epub_cache_key_test.epub',
    );
    await epubFile.writeAsBytes(ZipEncoder().encode(archive)!);
    cachePath = PathUtils.getEpubCachePath('local://${epubFile.path}');
    cacheMetaPath = PathUtils.getEpubCacheMetaPath('local://${epubFile.path}');
  });

  tearDownAll(() async {
    if (await epubFile.exists()) await epubFile.delete();
    final cacheFile = File(cachePath);
    if (await cacheFile.exists()) await cacheFile.delete();
    final cacheMetaFile = File(cacheMetaPath);
    if (await cacheMetaFile.exists()) await cacheMetaFile.delete();
  });

  test('EPUB 缓存使用与 Book.bookUrl 相同的 local:// 键', () async {
    final result = await EpubParser().parse(epubFile);

    expect(result.book.bookUrl, 'local://${epubFile.path}');
    expect(result.chapters.map((chapter) => chapter.title), ['第一章', '第二章']);
    expect(await File(cachePath).exists(), isTrue);
    expect(await File(cachePath).readAsString(), contains('第一章正文。'));
    expect(
      await File(cachePath).readAsString(),
      contains('[[LEGADO_EPUB_BLOCK|center]]第一章正文。'),
    );
    expect(
      await File(cachePath).readAsString(),
      contains('[[LEGADO_EPUB_BLOCK|right]]第二章正文。'),
    );
    expect(
      await File(cachePath).readAsString(),
      contains('[[LEGADO_EPUB_LINK|OEBPS%2Fchapter1.xhtml%23fn1|1]]注'),
    );
    expect(
      await File(cachePath).readAsString(),
      contains(
        '图片脚注前[[LEGADO_EPUB_LINK|OEBPS%2Fchapter1.xhtml%23fn2|1]]注[[/LEGADO_EPUB_LINK]]图片脚注后',
      ),
    );
    expect(
      await File(cachePath).readAsString(),
      isNot(contains('LEGADO_EPUB_IMAGE')),
    );
    expect(
      await File(cachePath).readAsString(),
      contains('[[LEGADO_EPUB_ANCHOR|OEBPS%2Fchapter1.xhtml%23fn1]]'),
    );
    expect(
      await File(cachePath).readAsString(),
      contains('[[LEGADO_EPUB_ANCHOR|OEBPS%2Fchapter2.xhtml%23chapter2-root]]'),
    );
    final chapter2Marker =
        '[[LEGADO_EPUB_ANCHOR|OEBPS%2Fchapter2.xhtml%23chapter2-root]]';
    final chapter2Content = await File(cachePath).readAsString();
    final chapter2MarkerOffset = chapter2Content.indexOf(chapter2Marker);
    expect(
      chapter2MarkerOffset,
      greaterThanOrEqualTo(result.chapters[1].startIndex),
    );
    expect(chapter2MarkerOffset, lessThan(result.chapters[1].endIndex));
    expect(chapter2MarkerOffset < result.chapters[0].endIndex, isFalse);
    expect(await File(cachePath).readAsString(), contains('脚注前缀'));
    expect(await File(cachePath).readAsString(), contains('脚注正文'));
    final cachedContent = await File(cachePath).readAsString();
    expect(cachedContent.split('第二章正文。').length - 1, 1);
    expect(
      await EpubParser.isCacheValid(epubFile, result.book.bookUrl),
      isTrue,
    );
  });

  test('EPUB 缓存缺少指纹时可自动重建', () async {
    final result = await EpubParser().parse(epubFile);
    final metaFile = File(cacheMetaPath);
    await metaFile.delete();

    expect(
      await EpubParser.isCacheValid(epubFile, result.book.bookUrl),
      isFalse,
    );

    await EpubParser.ensureCache(epubFile, result.book.bookUrl);
    expect(
      await EpubParser.isCacheValid(epubFile, result.book.bookUrl),
      isTrue,
    );
  });
}
