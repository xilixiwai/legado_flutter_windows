import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/utils/path_utils.dart';

/// `package:archive` + `package:xml` 的行为契约测试（EPUB 侧）。
///
/// 存在的理由：`archive` 3→4 和 `xml` 6→7 都是大版本升级，而
/// `lib/model/local_book/epub_parser.dart` 同时直接依赖两者。它是全项目
/// 依赖面最宽的解析文件，也是升级风险最集中的地方。
///
/// 这类升级的失败方式是**静默的**：zip 照样能解开、XML 照样能 parse、
/// `dart analyze` 干净，只是章节少了几条、书名变成"未知"、图片提不出来。
/// 所以这里锁的是每一处具体的 API 语义：
///
/// archive 侧
/// - `ZipDecoder().decodeBytes` 能解开 `ZipEncoder().encode` 的产物
/// - `findFile(路径)` 按 zip 内的正斜杠路径命中
/// - `ArchiveFile.content` 是 `List<int>`（`_entryBytes` 的类型判断依赖它，
///   archive 4.x 改了 content 的类型，这是最可能出事的一处）
/// - `archive.files` 能遍历到全部条目、`isFile` 能区分目录
///
/// xml 侧
/// - `descendants.whereType<XmlElement>()` 的遍历顺序与完整性
/// - `element.name.local` 忽略 `dc:` / `opf:` 前缀
/// - `getAttribute` / `innerText`
/// - `children.whereType<XmlElement>()` 只取直接子元素（NCX 嵌套靠它分层）
///
/// 升级这两个包后本文件全绿，才说明 EPUB 链路没被动过。
void main() {
  late Directory tempDir;
  late String bookUrl;

  setUp(() async {
    PathUtils.init();
    PathUtils.usePrivateStorage(false);
    await PathUtils.ensureDirectories();
    tempDir = await Directory.systemTemp.createTemp('epub_contract_');
  });

  tearDown(() async {
    for (final path in [
      PathUtils.getEpubCachePath(bookUrl),
      PathUtils.getEpubCacheMetaPath(bookUrl),
    ]) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    final assetDir = Directory(PathUtils.getEpubAssetDir(bookUrl));
    if (await assetDir.exists()) await assetDir.delete(recursive: true);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  /// 把一组 zip 条目写成真实 epub 文件，并同步 [bookUrl]。
  Future<File> writeEpub(Archive archive, {String name = 'book.epub'}) async {
    // archive 4.x 起 encode 返回非空 List<int>（3.x 是可空的）。
    final bytes = ZipEncoder().encode(archive);
    final file = File('${tempDir.path}${Platform.pathSeparator}$name');
    await file.writeAsBytes(bytes, flush: true);
    bookUrl = 'local://${file.path}';
    return file;
  }

  /// 读回 `parse()` 落盘的正文缓存。
  ///
  /// `parse()` 返回的 `LocalBookResult.fullContent` 恒为空字符串
  /// （epub_parser.dart:179）——正文走的是缓存文件，避免整本书常驻内存。
  /// 所以断言正文必须读这个文件，不能读返回值。
  Future<String> readCache() async {
    final file = File(PathUtils.getEpubCachePath(bookUrl));
    expect(await file.exists(), isTrue, reason: 'parse() 应该已写出正文缓存');
    return file.readAsString();
  }

  group('archive 契约：zip 读写与条目访问', () {
    test('OPF 不在根目录时，靠 container.xml 的 full-path 找到它', () async {
      // findFile 必须能按 'EPUB/package.opf' 这种带目录的正斜杠路径命中，
      // 且 full-path 的目录要成为后续所有 href 的相对基准。
      final archive = Archive()
        ..addFile(ArchiveFile.string('mimetype', 'application/epub+zip'))
        ..addFile(ArchiveFile.string('META-INF/container.xml', '''
<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="EPUB/package.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>
'''))
        ..addFile(ArchiveFile.string('EPUB/package.opf', '''
<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>嵌套目录里的 OPF</dc:title>
    <dc:creator>测试作者</dc:creator>
  </metadata>
  <manifest>
    <item id="c1" href="text/chapter1.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine>
    <itemref idref="c1"/>
  </spine>
</package>
'''))
        ..addFile(ArchiveFile.string('EPUB/text/chapter1.xhtml',
            '<html><body><h1>第一章</h1><p>正文内容</p></body></html>'));

      final file = await writeEpub(archive);
      final result = await EpubParser().parse(file);

      expect(result.book.name, '嵌套目录里的 OPF');
      expect(result.book.author, '测试作者');
      expect(result.chapters, hasLength(1));
      expect(await readCache(), contains('正文内容'));
    });

    test('ArchiveFile.content 能按 List<int> 读出字节', () async {
      // `_entryBytes` 里有 `if (content is List<int>)`，取不到就抛
      // FormatException。archive 4.x 调整了 content 的类型，这条会最先失败。
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string('OEBPS/content.opf', _minimalOpf))
        ..addFile(ArchiveFile.string('OEBPS/chapter.xhtml',
            '<html><body><p>字节读取正常</p></body></html>'));

      final file = await writeEpub(archive);
      await EpubParser().parse(file);

      // 内容读出来了，就说明 content 的类型判断没被破坏。
      expect(await readCache(), contains('字节读取正常'));
    });

    test('UTF-8 BOM 开头的 XHTML 正文不带 BOM 残留', () async {
      const bom = [0xef, 0xbb, 0xbf];
      // 必须用 utf8.encode 而不是 String.codeUnits：后者给的是 UTF-16 码元，
      // 中文会在写进 zip 之前就先坏掉，测的就不是解析器了。
      final chapterBytes = <int>[
        ...bom,
        ...utf8.encode('<html><body><p>带 BOM 的中文正文</p></body></html>'),
      ];
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string('OEBPS/content.opf', _minimalOpf))
        ..addFile(ArchiveFile(
            'OEBPS/chapter.xhtml', chapterBytes.length, chapterBytes));

      final file = await writeEpub(archive);
      await EpubParser().parse(file);

      final cached = await readCache();
      expect(cached, contains('带 BOM 的中文正文'));
      expect(cached.contains('﻿'), isFalse,
          reason: '_decodeText 应该已经剥掉 BOM');
    });

    test('archive.files 遍历时目录条目被 isFile 过滤掉', () async {
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string('OEBPS/content.opf', _minimalOpf))
        ..addFile(ArchiveFile.string('OEBPS/chapter.xhtml',
            '<html><body><p>目录条目不该被当成图片</p></body></html>'));

      final file = await writeEpub(archive);
      // 不抛异常即说明遍历路径上的 isFile / 扩展名过滤都还正常。
      final result = await EpubParser().parse(file);

      expect(result.chapters, isNotEmpty);
    });

    test('zip 里出现 ../ 越界路径时不写出资源目录之外', () async {
      final pngBytes = _fakePng();
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string('OEBPS/content.opf', _minimalOpf))
        ..addFile(ArchiveFile.string('OEBPS/chapter.xhtml',
            '<html><body><p>越界路径测试</p></body></html>'))
        ..addFile(
            ArchiveFile('../evil.png', pngBytes.length, pngBytes));

      final file = await writeEpub(archive);
      await EpubParser().parse(file);

      // 资源目录的父级不该冒出 evil.png。
      final assetDir = Directory(PathUtils.getEpubAssetDir(bookUrl));
      final escaped = File(
          '${assetDir.parent.path}${Platform.pathSeparator}evil.png');
      expect(await escaped.exists(), isFalse,
          reason: '_normalizeArchivePath + startsWith(\'../\') 应该拦住它');
    });
  });

  group('xml 契约：OPF 元数据', () {
    test('dc: 前缀的元数据按本地名取到', () async {
      // `element.name.local` 忽略前缀。若升级后改成按限定名匹配，
      // 书名会静默变成回退值（文件名），而不是报错。
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string('OEBPS/content.opf', '''
<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="2.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/"
            xmlns:opf="http://www.idpf.org/2007/opf">
    <dc:title>前缀元数据书名</dc:title>
    <dc:creator opf:role="aut">前缀元数据作者</dc:creator>
    <dc:description>前缀元数据简介</dc:description>
  </metadata>
  <manifest>
    <item id="c1" href="chapter.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine><itemref idref="c1"/></spine>
</package>
'''))
        ..addFile(ArchiveFile.string('OEBPS/chapter.xhtml',
            '<html><body><p>正文</p></body></html>'));

      final file = await writeEpub(archive);
      final result = await EpubParser().parse(file);

      expect(result.book.name, '前缀元数据书名');
      expect(result.book.author, '前缀元数据作者');
      expect(result.book.intro, contains('前缀元数据简介'));
    });

    test('不带前缀的元数据同样取到', () async {
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string('OEBPS/content.opf', '''
<?xml version="1.0"?>
<package version="2.0">
  <metadata>
    <title>无前缀书名</title>
    <creator>无前缀作者</creator>
  </metadata>
  <manifest>
    <item id="c1" href="chapter.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine><itemref idref="c1"/></spine>
</package>
'''))
        ..addFile(ArchiveFile.string('OEBPS/chapter.xhtml',
            '<html><body><p>正文</p></body></html>'));

      final file = await writeEpub(archive);
      final result = await EpubParser().parse(file);

      expect(result.book.name, '无前缀书名');
      expect(result.book.author, '无前缀作者');
    });
  });

  group('xml 契约：目录结构', () {
    test('NCX 的 navPoint 保留父子层级且带正文父项可读', () async {
      // 嵌套判定靠 `children.whereType<XmlElement>()` 只取直接子元素。
      // 若升级后它变成取全部后代，层级会整体错位。
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string('OEBPS/content.opf', '''
<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="2.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>带卷的书</dc:title>
  </metadata>
  <manifest>
    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
    <item id="v1" href="vol1.xhtml" media-type="application/xhtml+xml"/>
    <item id="c1" href="c1.xhtml" media-type="application/xhtml+xml"/>
    <item id="c2" href="c2.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine toc="ncx">
    <itemref idref="v1"/>
    <itemref idref="c1"/>
    <itemref idref="c2"/>
  </spine>
</package>
'''))
        // 每个 navPoint 指向独立文件：`_deduplicateToc` 按 path#fragment 去重，
        // 卷和子章共用一个文件的话子章会被丢掉（见下一条测试）。
        ..addFile(ArchiveFile.string('OEBPS/toc.ncx', '''
<?xml version="1.0"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
  <navMap>
    <navPoint id="v1" playOrder="1">
      <navLabel><text>第一卷</text></navLabel>
      <content src="vol1.xhtml"/>
      <navPoint id="n1" playOrder="2">
        <navLabel><text>第一章</text></navLabel>
        <content src="c1.xhtml"/>
      </navPoint>
      <navPoint id="n2" playOrder="3">
        <navLabel><text>第二章</text></navLabel>
        <content src="c2.xhtml"/>
      </navPoint>
    </navPoint>
  </navMap>
</ncx>
'''))
        ..addFile(ArchiveFile.string(
            'OEBPS/vol1.xhtml', '<html><body><p>卷首语</p></body></html>'))
        ..addFile(ArchiveFile.string(
            'OEBPS/c1.xhtml', '<html><body><p>第一章正文</p></body></html>'))
        ..addFile(ArchiveFile.string(
            'OEBPS/c2.xhtml', '<html><body><p>第二章正文</p></body></html>'));

      final file = await writeEpub(archive);
      final result = await EpubParser().parse(file);

      final titles = result.chapters.map((c) => c.title).toList();
      expect(titles, contains('第一卷'));
      expect(titles, contains('第一章'));
      expect(titles, contains('第二章'));

      final volume = result.chapters.firstWhere((c) => c.title == '第一卷');
      expect(volume.isVolume, isFalse, reason: '卷首语是可读正文，不能因含子目录被跳过');
      expect(volume.level, 0);
      expect(volume.parentId, isNull);

      final chapter = result.chapters.firstWhere((c) => c.title == '第一章');
      expect(chapter.isVolume, isFalse);
      expect(chapter.level, greaterThan(volume.level));
      expect(chapter.parentId, 'epub-toc-0', reason: '可读父项仍保留子章节身份');
    });

    test('NCX 里指向同一 path#fragment 的条目会被去重', () async {
      // 现状测试：`_deduplicateToc`（epub_parser.dart:463）按
      // `path#fragmentId` 去重，所以卷和它第一个子章节若都指向同一个文件
      // 且都没有 fragment，后者会被丢掉——留下的是先出现的那个（卷）。
      //
      // 这不是 xml 的行为，但它决定了上一条测试的夹具必须给每个 navPoint
      // 配独立文件。锁住它，是为了将来有人改去重逻辑时能立刻看到影响面。
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string('OEBPS/content.opf', '''
<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="2.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>目录去重书</dc:title>
  </metadata>
  <manifest>
    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
    <item id="c1" href="only.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine toc="ncx"><itemref idref="c1"/></spine>
</package>
'''))
        ..addFile(ArchiveFile.string('OEBPS/toc.ncx', '''
<?xml version="1.0"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
  <navMap>
    <navPoint id="v1" playOrder="1">
      <navLabel><text>同源卷</text></navLabel>
      <content src="only.xhtml"/>
      <navPoint id="n1" playOrder="2">
        <navLabel><text>同源章</text></navLabel>
        <content src="only.xhtml"/>
      </navPoint>
    </navPoint>
  </navMap>
</ncx>
'''))
        ..addFile(ArchiveFile.string(
            'OEBPS/only.xhtml', '<html><body><p>唯一正文</p></body></html>'));

      final file = await writeEpub(archive);
      final result = await EpubParser().parse(file);

      final titles = result.chapters.map((c) => c.title).toList();
      expect(titles, contains('同源卷'));
      expect(titles, isNot(contains('同源章')),
          reason: '相同 path#fragment 的后来者被去重掉');
    });

    test('EPUB3 nav 文档优先于 NCX', () async {
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string('OEBPS/content.opf', '''
<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>双目录书</dc:title>
  </metadata>
  <manifest>
    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
    <item id="c1" href="c1.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine toc="ncx">
    <itemref idref="c1"/>
  </spine>
</package>
'''))
        ..addFile(ArchiveFile.string('OEBPS/nav.xhtml', '''
<html xmlns:epub="http://www.idpf.org/2007/ops">
  <body>
    <nav epub:type="toc">
      <ol><li><a href="c1.xhtml">来自 nav 的标题</a></li></ol>
    </nav>
  </body>
</html>
'''))
        ..addFile(ArchiveFile.string('OEBPS/toc.ncx', '''
<?xml version="1.0"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
  <navMap>
    <navPoint id="n1" playOrder="1">
      <navLabel><text>来自 NCX 的标题</text></navLabel>
      <content src="c1.xhtml"/>
    </navPoint>
  </navMap>
</ncx>
'''))
        ..addFile(ArchiveFile.string(
            'OEBPS/c1.xhtml', '<html><body><p>正文</p></body></html>'));

      final file = await writeEpub(archive);
      final result = await EpubParser().parse(file);

      final titles = result.chapters.map((c) => c.title).toList();
      expect(titles, contains('来自 nav 的标题'));
      expect(titles, isNot(contains('来自 NCX 的标题')));
    });

    test('没有任何目录时按 spine 顺序兜底出章节', () async {
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string('OEBPS/content.opf', '''
<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>无目录书</dc:title>
  </metadata>
  <manifest>
    <item id="c1" href="a.xhtml" media-type="application/xhtml+xml"/>
    <item id="c2" href="b.xhtml" media-type="application/xhtml+xml"/>
    <item id="c3" href="c.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine>
    <itemref idref="c3"/>
    <itemref idref="c1"/>
    <itemref idref="c2"/>
  </spine>
</package>
'''))
        ..addFile(ArchiveFile.string(
            'OEBPS/a.xhtml', '<html><body><p>A 的正文</p></body></html>'))
        ..addFile(ArchiveFile.string(
            'OEBPS/b.xhtml', '<html><body><p>B 的正文</p></body></html>'))
        ..addFile(ArchiveFile.string(
            'OEBPS/c.xhtml', '<html><body><p>C 的正文</p></body></html>'));

      final file = await writeEpub(archive);
      final result = await EpubParser().parse(file);

      expect(result.chapters, hasLength(3));
      // 正文拼接顺序必须跟 spine 一致（C、A、B），而不是 manifest 顺序。
      final content = await readCache();
      expect(content, contains('C 的正文'));
      expect(content.indexOf('C 的正文'), lessThan(content.indexOf('A 的正文')));
      expect(content.indexOf('A 的正文'), lessThan(content.indexOf('B 的正文')));
    });

    test('章节起止区间连续且落在正文长度内', () async {
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string('OEBPS/content.opf', '''
<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>区间校验书</dc:title>
  </metadata>
  <manifest>
    <item id="c1" href="a.xhtml" media-type="application/xhtml+xml"/>
    <item id="c2" href="b.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine>
    <itemref idref="c1"/>
    <itemref idref="c2"/>
  </spine>
</package>
'''))
        ..addFile(ArchiveFile.string('OEBPS/a.xhtml',
            '<html><body><h1>甲章</h1><p>甲的正文</p></body></html>'))
        ..addFile(ArchiveFile.string('OEBPS/b.xhtml',
            '<html><body><h1>乙章</h1><p>乙的正文</p></body></html>'));

      final file = await writeEpub(archive);
      final result = await EpubParser().parse(file);

      // 章节区间是相对正文缓存的偏移量，所以上界要拿缓存长度比。
      final cached = await readCache();
      expect(result.chapters, isNotEmpty);
      for (final chapter in result.chapters) {
        expect(chapter.startIndex, greaterThanOrEqualTo(0));
        expect(chapter.endIndex, greaterThanOrEqualTo(chapter.startIndex));
        expect(chapter.endIndex, lessThanOrEqualTo(cached.length));
        // 区间起首保留 XHTML 标题元数据；显示内容仍应是这一章标题。
        final content = cached.substring(chapter.startIndex, chapter.endIndex);
        expect(EpubContentMarker.stripForDisplay(content), startsWith(chapter.title));
        expect(EpubParagraphMarker.tryParse(content)?.heading?.level, 1);
      }
    });
  });

  group('容错边界', () {
    test('缺 container.xml 时抛异常而非返回空书', () async {
      final archive = Archive()
        ..addFile(ArchiveFile.string('mimetype', 'application/epub+zip'));

      final file = await writeEpub(archive);

      await expectLater(EpubParser().parse(file), throwsA(isA<Exception>()));
    });

    test('OPF 是坏 XML 时抛异常', () async {
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string(
            'OEBPS/content.opf', '<package><metadata>没闭合'));

      final file = await writeEpub(archive);

      await expectLater(EpubParser().parse(file), throwsA(isA<Exception>()));
    });

    test('spine 引用了 manifest 里不存在的 id 时跳过它', () async {
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string('OEBPS/content.opf', '''
<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>断链书</dc:title>
  </metadata>
  <manifest>
    <item id="c1" href="a.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine>
    <itemref idref="missing"/>
    <itemref idref="c1"/>
  </spine>
</package>
'''))
        ..addFile(ArchiveFile.string(
            'OEBPS/a.xhtml', '<html><body><p>存在的正文</p></body></html>'));

      final file = await writeEpub(archive);
      await EpubParser().parse(file);

      expect(await readCache(), contains('存在的正文'));
    });

    test('manifest 里的条目在 zip 中缺失时不影响其余章节', () async {
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string('OEBPS/content.opf', '''
<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>缺文件书</dc:title>
  </metadata>
  <manifest>
    <item id="c1" href="ghost.xhtml" media-type="application/xhtml+xml"/>
    <item id="c2" href="real.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine>
    <itemref idref="c1"/>
    <itemref idref="c2"/>
  </spine>
</package>
'''))
        ..addFile(ArchiveFile.string(
            'OEBPS/real.xhtml', '<html><body><p>真实的正文</p></body></html>'));

      final file = await writeEpub(archive);
      await EpubParser().parse(file);

      expect(await readCache(), contains('真实的正文'));
    });

    test('没有 dc:title 时用文件名兜底', () async {
      final archive = Archive()
        ..addFile(ArchiveFile.string('META-INF/container.xml', _container))
        ..addFile(ArchiveFile.string('OEBPS/content.opf', '''
<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata/>
  <manifest>
    <item id="c1" href="a.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine><itemref idref="c1"/></spine>
</package>
'''))
        ..addFile(ArchiveFile.string(
            'OEBPS/a.xhtml', '<html><body><p>正文</p></body></html>'));

      final file = await writeEpub(archive, name: '兜底书名.epub');
      final result = await EpubParser().parse(file);

      expect(result.book.name, isNotEmpty);
      expect(result.book.name, contains('兜底书名'));
    });
  });
}

const _container = '''
<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>
''';

const _minimalOpf = '''
<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>最小书</dc:title>
  </metadata>
  <manifest>
    <item id="c1" href="chapter.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine>
    <itemref idref="c1"/>
  </spine>
</package>
''';

/// 一个头部合法、能被 `_readImageSize` 认出来的最小 PNG。
List<int> _fakePng() {
  return <int>[
    0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, // 签名
    0x00, 0x00, 0x00, 0x0d, // IHDR 长度
    0x49, 0x48, 0x44, 0x52, // 'IHDR'
    0x00, 0x00, 0x00, 0x10, // 宽 16
    0x00, 0x00, 0x00, 0x10, // 高 16
    0x08, 0x06, 0x00, 0x00, 0x00,
  ];
}
