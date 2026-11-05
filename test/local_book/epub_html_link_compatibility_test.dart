import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';
import 'package:legado_windows/utils/path_utils.dart';

// 保留《大数据时代》故障的路径、编号及 id/name 结构，不包含原书正文。
Future<File> makeEpub(
  Directory dir, {
  bool toc = false,
  String href = '../Text/part0023.html#m1',
  Map<String, String> extraDocuments = const {},
}) async {
  final documents = <String, String>{
    'Text/part0023.xhtml':
        '<body><h1>正文</h1><a name="w1"></a>'
        '<p>合成正文<a href="$href">[1]</a></p>'
        '<p id="m1">合成注释<a href="../Text/part0023.html#w1">返回</a></p></body>',
    ...extraDocuments,
  };
  final archive = Archive()
    ..addFile(
      ArchiveFile.string(
        'META-INF/container.xml',
        '<container><rootfiles><rootfile full-path="OEBPS/content.opf"/>'
            '</rootfiles></container>',
      ),
    )
    ..addFile(
      ArchiveFile.string(
        'OEBPS/content.opf',
        '<package xmlns="http://www.idpf.org/2007/opf" version="2.0">'
            '<metadata/><manifest>'
            '${toc ? '<item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>' : ''}'
            '${documents.keys.indexed.map((e) => '<item id="c${e.$1}" href="${e.$2}" media-type="application/xhtml+xml"/>').join()}'
            '</manifest><spine${toc ? ' toc="ncx"' : ''}>'
            '${documents.keys.indexed.map((e) => '<itemref idref="c${e.$1}"/>').join()}'
            '</spine></package>',
      ),
    );
  if (toc) {
    archive.addFile(
      ArchiveFile.string(
        'OEBPS/toc.ncx',
        '<ncx><navMap>${documents.keys.indexed.map((e) => '<navPoint id="n${e.$1}">'
            '<navLabel><text>合成章节${e.$1}</text></navLabel>'
            '<content src="${e.$2}"/></navPoint>').join()}</navMap></ncx>',
      ),
    );
  }
  for (final entry in documents.entries) {
    archive.addFile(
      ArchiveFile.string('OEBPS/${entry.key}', '<html>${entry.value}</html>'),
    );
  }
  return File('${dir.path}/sample.epub')
    ..writeAsBytesSync(ZipEncoder().encode(archive));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late AppDatabase db;
  late LocalBookReaderService reader;
  setUp(() {
    PathUtils.init();
    PathUtils.usePrivateStorage(false);
    dir = Directory.systemTemp.createTempSync('epub-html-link-');
    db = AppDatabase.forTesting(NativeDatabase.memory());
    reader = LocalBookReaderService(db);
  });
  tearDown(() async {
    await db.close();
    final url = 'local://${dir.path}/sample.epub';
    for (final path in [
      PathUtils.getEpubCachePath(url),
      PathUtils.getEpubCacheMetaPath(url),
    ]) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    await dir.delete(recursive: true);
  });

  Future<void> checkLink(File file, String target, int? index) async {
    final result = await EpubParser().parse(file);
    final chapters = result.chapters
        .map(
          (c) => ChapterInfo(
            title: c.title,
            startByte: c.startIndex,
            endByte: c.endIndex,
          ),
        )
        .toList();
    final content = await File(
      PathUtils.getEpubCachePath(result.book.bookUrl),
    ).readAsString();
    expect(content, contains(EpubLinkMarker.encodeOpen(target)));
    final split = target.lastIndexOf('#');
    expect(
      await reader.findEpubAnchorChapter(
        result.book,
        chapters,
        EpubAnchorMarker.encode(
          target.substring(split + 1),
          documentPath: target.substring(0, split),
        ),
      ),
      index,
    );
    if (index != null) {
      final chapter = await reader.readChapterContent(
        result.book,
        chapters[index],
      );
      expect(
        chapter,
        contains(
          EpubAnchorMarker.encode(
            target.substring(split + 1),
            documentPath: target.substring(0, split),
          ),
        ),
      );
      final pages = PageProvider(
        config: const ReadConfig(),
        pageWidth: 500,
        pageHeight: 350,
      ).paginate(content: chapter, chapterIndex: index);
      expect(
        pages.any(
          (page) => page.anchorIds.any(
            (anchor) => EpubAnchorMarker.matchesTarget(anchor, target),
          ),
        ),
        isTrue,
      );
    }
  }

  for (final toc in [false, true]) {
    test('${toc ? 'TOC' : 'spine'}：实际故障结构的同章编号及 name 返回锚点', () async {
      final file = await makeEpub(dir, toc: toc);
      await checkLink(file, 'OEBPS/Text/part0023.xhtml#m1', 0);
      await checkLink(file, 'OEBPS/Text/part0023.xhtml#w1', 0);
    });
    test('${toc ? 'TOC' : 'spine'}：跨文档参考定位与章节切片一致', () async {
      final file = await makeEpub(
        dir,
        toc: toc,
        href: '../Text/references.html#r1',
        extraDocuments: {
          'Text/references.xhtml': '<body id="r1"><p>合成参考文献</p></body>',
        },
      );
      await checkLink(file, 'OEBPS/Text/references.xhtml#r1', 1);
    });
  }
  test('html 与 xhtml 同时存在时保持精确目标，即使 html 缺少锚点', () async {
    final file = await makeEpub(
      dir,
      extraDocuments: {'Text/part0023.html': '<body><p>另一文档</p></body>'},
    );
    await checkLink(file, 'OEBPS/Text/part0023.html#m1', null);
  });
  test('html 与 xhtml 同时存在且均有锚点时定位 html', () async {
    final file = await makeEpub(
      dir,
      extraDocuments: {'Text/part0023.html': '<body><p id="m1">原目标</p></body>'},
    );
    await checkLink(file, 'OEBPS/Text/part0023.html#m1', 1);
  });
  test('不存在的文件不借用其他目录同名文档', () async {
    final file = await makeEpub(dir, href: '../Other/part0023.html#m1');
    await checkLink(file, 'OEBPS/Other/part0023.html#m1', null);
  });
  test('文件回退后仍精确匹配 fragment，缺少锚点返回未找到', () async {
    final file = await makeEpub(dir, href: '../Text/part0023.html#M1');
    await checkLink(file, 'OEBPS/Text/part0023.xhtml#M1', null);
  });
  test('保留相对路径与百分号编码解析', () async {
    final file = await makeEpub(
      dir,
      href: './notes%20one.html#ref%201',
      extraDocuments: {
        'Text/notes one.xhtml': '<body><a name="ref 1"></a><p>合成注释</p></body>',
      },
    );
    await checkLink(file, 'OEBPS/Text/notes one.xhtml#ref 1', 1);
  });
  test('版本 10 缓存失效后重建链接与章节偏移，原 EPUB 字节不变', () async {
    final file = await makeEpub(
      dir,
      toc: true,
      href: 'references.html#r1',
      extraDocuments: {
        'Text/references.xhtml': '<body><p id="r1">合成参考</p></body>',
      },
    );
    final original = await file.readAsBytes();
    final result = await EpubParser().parse(file);
    final cache = File(PathUtils.getEpubCachePath(result.book.bookUrl));
    await cache.writeAsString(
      (await cache.readAsString()).replaceAll(
        EpubLinkMarker.encodeOpen('OEBPS/Text/references.xhtml#r1'),
        EpubLinkMarker.encodeOpen('OEBPS/Text/references.html#r1'),
      ),
    );
    final metaFile = File(PathUtils.getEpubCacheMetaPath(result.book.bookUrl));
    final meta =
        jsonDecode(await metaFile.readAsString()) as Map<String, dynamic>;
    meta['version'] = 10;
    await metaFile.writeAsString(jsonEncode(meta));
    expect(await EpubParser.isCacheValid(file, result.book.bookUrl), isFalse);
    // ReadPage 在缓存失效时走重新 parse 并保存新目录的既有初始化路径。
    await checkLink(file, 'OEBPS/Text/references.xhtml#r1', 1);
    expect(await EpubParser.isCacheValid(file, result.book.bookUrl), isTrue);
    expect(await file.readAsBytes(), original);
  });
}
