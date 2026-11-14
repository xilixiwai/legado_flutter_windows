// 步骤 1 异常路径测试：ZIP 惰性化后，失败路径与放弃路径的句柄必须关闭。
//
// Windows 判据：句柄未关时删除源文件失败（errno=32 共享冲突）；
// 删除成功即为句柄已关闭的铁证。isolate 退出不代关句柄（已实证，
// 见 build/task-tmp/zip-probe-20261114/PROBE.md 第 5 节）。
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/utils/path_utils.dart';

Archive _buildTocArchive() {
  return Archive()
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
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>Lifecycle Book</dc:title>
  </metadata>
  <manifest>
    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
    <item id="c1" href="c1.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine><itemref idref="c1"/></spine>
</package>'''),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/nav.xhtml', '''<?xml version="1.0"?>
<html xmlns="http://www.w3.org/1999/xhtml">
<body><nav epub:type="toc"><ol>
<li><a href="c1.xhtml">第一章</a></li>
</ol></nav></body></html>'''),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/c1.xhtml', '''
<html xmlns="http://www.w3.org/1999/xhtml"><body>
<h1>第一章</h1><p>生命周期测试正文。</p>
</body></html>'''),
    );
}

/// 无 TOC 的 spine 兜底书：与 _buildTocArchive 同结构，但缺 nav 及其引用。
Archive _buildSpineOnlyArchive() {
  return Archive()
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
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>Lifecycle Book</dc:title>
  </metadata>
  <manifest>
    <item id="c1" href="c1.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine><itemref idref="c1"/></spine>
</package>'''),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/c1.xhtml', '''
<html xmlns="http://www.w3.org/1999/xhtml"><body>
<h1>第一章</h1><p>生命周期测试正文。</p>
</body></html>'''),
    );
}

void main() {
  late String tag;

  setUpAll(() async {
    PathUtils.init();
    PathUtils.usePrivateStorage(false);
    await PathUtils.ensureDirectories();
  });

  setUp(() {
    tag = DateTime.now().microsecondsSinceEpoch.toString();
  });

  Future<File> writeEpub(List<int> bytes, String label) async {
    final file = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}'
      'legado_epub_lifecycle_${label}_$tag.epub',
    );
    await file.writeAsBytes(bytes);
    return file;
  }

  /// 删除成功 = 句柄已关；失败则抛出并让测试失败。
  Future<void> expectHandleReleased(File file) async {
    await file.delete();
  }

  test('垃圾数据：inspect 抛 FormatException 且句柄已关闭', () async {
    final file = await writeEpub(
      List<int>.generate(64, (i) => i & 0xFF),
      'garbage',
    );
    try {
      await expectLater(
        EpubParser().inspect(file),
        throwsFormatException,
      );
      await expectHandleReleased(file);
    } finally {
      if (await file.exists()) await file.delete();
    }
  });

  test('截断文件（EOCD 丢失）：parse 抛 FormatException 且句柄已关闭', () async {
    final full = ZipEncoder().encode(_buildTocArchive());
    final file = await writeEpub(full.sublist(0, full.length ~/ 2), 'truncated');
    try {
      await expectLater(
        EpubParser().parse(file),
        throwsFormatException,
      );
      await expectHandleReleased(file);
    } finally {
      if (await file.exists()) await file.delete();
    }
  });

  test('parse 成功路径句柄已关闭（返回后源文件可删除）', () async {
    final file = await writeEpub(ZipEncoder().encode(_buildTocArchive()), 'ok');
    try {
      final result = await EpubParser().parse(file);
      expect(result.chapters, hasLength(1));
      await expectHandleReleased(file);
    } finally {
      if (await file.exists()) await file.delete();
    }
  });

  test('无 TOC 书：session.open 返回 null 且句柄已关闭', () async {
    final file = await writeEpub(
      ZipEncoder().encode(_buildSpineOnlyArchive()),
      'notoc',
    );
    try {
      final session = await EpubParseSession.open(
        file,
        'local://${file.path}',
      );
      expect(session, isNull);
      await expectHandleReleased(file);
    } finally {
      if (await file.exists()) await file.delete();
    }
  });

  test('放弃会话：close() 幂等且句柄已关闭', () async {
    final file = await writeEpub(ZipEncoder().encode(_buildTocArchive()), 'abandon');
    try {
      final session = (await EpubParseSession.open(
        file,
        'local://${file.path}',
      ))!;
      await session.close();
      await session.close(); // 幂等
      await expectHandleReleased(file);
    } finally {
      if (await file.exists()) await file.delete();
    }
  });

  test('finishBuild 后再 close()：幂等且句柄已关闭', () async {
    final file = await writeEpub(ZipEncoder().encode(_buildTocArchive()), 'finish');
    final bookUrl = 'local://${file.path}';
    try {
      final session = (await EpubParseSession.open(file, bookUrl))!;
      final plans = session.plans;
      await session.beginStreamingCommit();
      for (var i = 0; i < plans.length; i++) {
        session.appendChapterToCache(
          plans[i].title,
          await session.convertChapter(i),
        );
      }
      await session.finishBuild();
      await session.close(); // 幂等：finishBuild 已关
      await expectHandleReleased(file);
      expect(await File(PathUtils.getEpubCachePath(bookUrl)).exists(), isTrue);
    } finally {
      if (await file.exists()) await file.delete();
      final cacheFile = File(PathUtils.getEpubCachePath(bookUrl));
      if (await cacheFile.exists()) await cacheFile.delete();
      final metaFile = File(PathUtils.getEpubCacheMetaPath(bookUrl));
      if (await metaFile.exists()) await metaFile.delete();
      final assets = Directory(PathUtils.getEpubAssetDir(bookUrl));
      if (await assets.exists()) await assets.delete(recursive: true);
    }
  });
}
