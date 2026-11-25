import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/model/local_book/epub_open_worker.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/utils/path_utils.dart';

/// 构造一本带 nav TOC 的合成 EPUB：
/// spine = [cover（TOC 前扉页，含图）, ch1, ch2a, ch2b]，
/// TOC = [ch1「第一章」, ch2a#start「第二章」]（第二章跨 ch2a/ch2b 两个文档）。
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
    <dc:title>Session Book</dc:title>
    <dc:creator>Tester</dc:creator>
  </metadata>
  <manifest>
    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
    <item id="cover" href="cover.xhtml" media-type="application/xhtml+xml"/>
    <item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
    <item id="ch2a" href="ch2a.xhtml" media-type="application/xhtml+xml"/>
    <item id="ch2b" href="ch2b.xhtml" media-type="application/xhtml+xml"/>
    <item id="img1" href="images/dot.png" media-type="image/png"/>
  </manifest>
  <spine>
    <itemref idref="cover"/>
    <itemref idref="ch1"/>
    <itemref idref="ch2a"/>
    <itemref idref="ch2b"/>
  </spine>
</package>'''),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/nav.xhtml', '''<?xml version="1.0"?>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
<body><nav epub:type="toc"><ol>
<li><a href="ch1.xhtml">第一章</a></li>
<li><a href="ch2a.xhtml#start">第二章</a></li>
</ol></nav></body></html>'''),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/cover.xhtml', '''
<html xmlns="http://www.w3.org/1999/xhtml"><body>
<h1>扉页</h1><img src="images/dot.png"/><p>卷首插图页。</p>
</body></html>'''),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/ch1.xhtml', '''
<html xmlns="http://www.w3.org/1999/xhtml"><body>
<h1>第一章 起点</h1><p>这是第一章的正文内容，包含足够多的文字用于分页与转换校验。</p>
<p>第一章第二段，用于覆盖多段落转换。</p>
</body></html>'''),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/ch2a.xhtml', '''
<html xmlns="http://www.w3.org/1999/xhtml"><body>
<p id="start">第二章从这里开始，正文跨两个文档。</p>
<p>第二章第一文档剩余段落。</p>
</body></html>'''),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/ch2b.xhtml', '''
<html xmlns="http://www.w3.org/1999/xhtml"><body>
<p>第二章第二文档的延续内容。</p>
</body></html>'''),
    )
    ..addFile(
      ArchiveFile('OEBPS/images/dot.png', 70, base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAYAAAD0In+KAAAADUlEQVR42mNk+M/wHwAF/gL+Jb4XWQAAAABJRU5ErkJggg==',
      )),
    );
}

Archive _buildSpineArchive() {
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
<package xmlns="http://www.idpf.org/2007/opf" version="2.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>Spine Book</dc:title>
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
<h1>唯一章节</h1><p>无 TOC 书的正文。</p>
</body></html>'''),
    );
}

/// 构造一本章数较多（转换较慢）的合成 EPUB，用于覆盖构建中途取消与
/// 主侧提前退出后 worker 仍完成构建的场景。
Archive _buildManyChapterArchive(int count) {
  final archive = Archive()
    ..addFile(
      ArchiveFile.string('META-INF/container.xml', '''<?xml version="1.0"?>
<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>'''),
    );
  final manifest = StringBuffer();
  final spine = StringBuffer();
  final nav = StringBuffer();
  for (var i = 1; i <= count; i++) {
    manifest.write(
      '    <item id="c$i" href="c$i.xhtml" media-type="application/xhtml+xml"/>\n',
    );
    spine.write('    <itemref idref="c$i"/>\n');
    nav.write('<li><a href="c$i.xhtml">第 $i 章</a></li>\n');
    final paragraphs = List.generate(
      8,
      (p) => '<p>第 $i 章第 ${p + 1} 段正文，用于拉长单章转换时间的内容。'
          '补充句子让段落体量接近真实章节，验证顺序构建与取消路径。</p>',
    ).join('\n');
    archive.addFile(
      ArchiveFile.string(
        'OEBPS/c$i.xhtml',
        '<html xmlns="http://www.w3.org/1999/xhtml"><body>'
        '<h1>第 $i 章</h1>\n$paragraphs</body></html>',
      ),
    );
  }
  archive
    ..addFile(
      ArchiveFile.string('OEBPS/content.opf', '''<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>Many Chapter Book</dc:title>
  </metadata>
  <manifest>
    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
$manifest  </manifest>
  <spine>
$spine  </spine>
</package>'''),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/nav.xhtml', '''<?xml version="1.0"?>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
<body><nav epub:type="toc"><ol>
$nav</ol></nav></body></html>'''),
    );
  return archive;
}

/// 构造章数超过 DOM LRU 容量、且每章都使用 CSS 样式的合成 EPUB，
/// 用于覆盖"DOM 与条目缓存被逐出后重转"的一致性。
Archive _buildCssManyChapterArchive(int count) {
  final archive = Archive()
    ..addFile(
      ArchiveFile.string('META-INF/container.xml', '''<?xml version="1.0"?>
<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>'''),
    );
  final manifest = StringBuffer();
  final spine = StringBuffer();
  final nav = StringBuffer();
  for (var i = 1; i <= count; i++) {
    manifest.write(
      '    <item id="c$i" href="c$i.xhtml" media-type="application/xhtml+xml"/>\n',
    );
    spine.write('    <itemref idref="c$i"/>\n');
    nav.write('<li><a href="c$i.xhtml">第 $i 章</a></li>\n');
    archive.addFile(
      ArchiveFile.string(
        'OEBPS/c$i.xhtml',
        '<html xmlns="http://www.w3.org/1999/xhtml"><head>'
        '<link rel="stylesheet" href="style.css"/></head><body>'
        '<h1>第 $i 章</h1>'
        '<p class="right-block">第 $i 章样式化段落一。</p>'
        '<p class="right-block">第 $i 章样式化段落二。</p>'
        '</body></html>',
      ),
    );
  }
  archive
    ..addFile(
      ArchiveFile.string('OEBPS/style.css', '.right-block { text-align: right; }'),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/content.opf', '''<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>CSS Many Chapter Book</dc:title>
  </metadata>
  <manifest>
    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
    <item id="style" href="style.css" media-type="text/css"/>
$manifest  </manifest>
  <spine>
$spine  </spine>
</package>'''),
    )
    ..addFile(
      ArchiveFile.string('OEBPS/nav.xhtml', '''<?xml version="1.0"?>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
<body><nav epub:type="toc"><ol>
$nav</ol></nav></body></html>'''),
    );
  return archive;
}

Future<File> _writeEpub(Archive archive, String tag) async {
  final file = File(
    '${Directory.systemTemp.path}${Platform.pathSeparator}'
    'legado_epub_session_${tag}_${DateTime.now().microsecondsSinceEpoch}.epub',
  );
  await file.writeAsBytes(ZipEncoder().encode(archive));
  return file;
}

void main() {
  late File epubFile;
  late String bookUrl;

  setUp(() async {
    PathUtils.init();
    PathUtils.usePrivateStorage(false);
    await PathUtils.ensureDirectories();
    epubFile = await _writeEpub(_buildTocArchive(), 'toc');
    bookUrl = 'local://${epubFile.path}';
  });

  tearDown(() async {
    if (await epubFile.exists()) await epubFile.delete();
    for (final path in [
      PathUtils.getEpubCachePath(bookUrl),
      PathUtils.getEpubCacheMetaPath(bookUrl),
      '${PathUtils.getEpubCachePath(bookUrl)}.building',
    ]) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    final assets = Directory(PathUtils.getEpubAssetDir(bookUrl));
    if (await assets.exists()) await assets.delete(recursive: true);
  });

  test('阶段化会话计划与整体 parse 的章节列表一致且偏移为占位', () async {
    final legacy = await EpubParser().parse(epubFile);
    final session = await EpubParseSession.open(epubFile, bookUrl);
    expect(session, isNotNull);
    final plans = session!.plans;
    expect(plans, hasLength(legacy.chapters.length));
    for (var i = 0; i < plans.length; i++) {
      expect(plans[i].title, legacy.chapters[i].title, reason: '章 $i 标题');
      expect(plans[i].isVolume, legacy.chapters[i].isVolume, reason: '章 $i 卷标');
      expect(plans[i].level, legacy.chapters[i].level, reason: '章 $i 层级');
      expect(plans[i].parentId, legacy.chapters[i].parentId, reason: '章 $i 父级');
      expect(plans[i].startIndex, -1, reason: '计划阶段偏移为占位');
      expect(plans[i].endIndex, -1);
    }
    // 放弃会话必须显式关闭（isolate/测试进程都不会代关文件句柄），
    // 否则源文件句柄残留，tearDown 的删除会因共享冲突失败。
    await session.close();
  });

  test('阶段化会话乱序转换拼接结果与整体 parse 逐字节一致', () async {
    final legacy = await EpubParser().parse(epubFile);
    final session = (await EpubParseSession.open(epubFile, bookUrl))!;
    final plans = session.plans;

    // 模拟 worker 的目标优先 + 乱序暂存：先转目标章，再补其余，最后按序拼接。
    const target = 2;
    final staged = <int, String>{
      target: await session.convertChapter(target),
    };
    for (var i = 0; i < plans.length; i++) {
      staged[i] ??= await session.convertChapter(i);
    }
    final buffer = StringBuffer();
    final offsets = <(int, int)>[];
    for (var i = 0; i < plans.length; i++) {
      offsets.add(
        EpubParser.appendChapterText(buffer, plans[i].title, staged[i]!),
      );
    }

    expect(buffer.toString(), legacy.fullContent);
    for (var i = 0; i < plans.length; i++) {
      expect(offsets[i].$1, legacy.chapters[i].startIndex, reason: '章 $i 起');
      expect(offsets[i].$2, legacy.chapters[i].endIndex, reason: '章 $i 止');
    }
    await session.close();
  });

  test('单章转换确定性且与整体 parse 分段吻合', () async {
    final legacy = await EpubParser().parse(epubFile);
    final session = (await EpubParseSession.open(epubFile, bookUrl))!;
    for (var i = 0; i < legacy.chapters.length; i++) {
      final record = legacy.chapters[i];
      final segment = legacy.fullContent.substring(
        record.startIndex,
        record.endIndex,
      );
      final first = await session.convertChapter(i);
      final second = await session.convertChapter(i);
      expect(first, second, reason: '章 $i 重复转换应确定');
      if (EpubParagraphMarker.hasLeadingTitle(first, record.title)) {
        // 转换文本自带标题：缓存分段即转换文本本身。
        expect(first, segment, reason: '章 $i 自带标题时分段');
      } else {
        // 不带标题：缓存分段 = 标题 + 空行 + 转换文本（非空正文）。
        expect(
          first,
          first.isNotEmpty
              ? segment.substring(record.title.length + 2)
              : segment.substring(0, record.title.length),
          reason: '章 $i 补题分段',
        );
      }
    }
    await session.close();
  });

  test('spine 兜底书返回 null 会话', () async {
    final spineFile = await _writeEpub(_buildSpineArchive(), 'spine');
    try {
      final session = await EpubParseSession.open(
        spineFile,
        'local://${spineFile.path}',
      );
      expect(session, isNull);
    } finally {
      if (await spineFile.exists()) await spineFile.delete();
    }
  });

  test('worker 完整协议：首屏/按需取章/完成且缓存与整体 parse 字节一致', () async {
    final legacy = await EpubParser().parse(epubFile);
    final legacyCache = await File(
      PathUtils.getEpubCachePath(bookUrl),
    ).readAsString();
    final legacyMeta = jsonDecode(
      await File(PathUtils.getEpubCacheMetaPath(bookUrl)).readAsString(),
    ) as Map<String, dynamic>;

    // 清理旧产物，让 worker 从零构建。
    await File(PathUtils.getEpubCachePath(bookUrl)).delete();
    await File(PathUtils.getEpubCacheMetaPath(bookUrl)).delete();

    final reply = ReceivePort();
    final exit = ReceivePort();
    final isolateExited = Completer<void>();
    exit.listen((_) => isolateExited.complete());

    const targetChapter = 2;
    final request = EpubOpenRequest(
      replyPort: reply.sendPort,
      bookUrl: bookUrl,
      filePath: epubFile.path,
      projectRoot: PathUtils.projectRoot,
      privateStorage: PathUtils.isUsingPrivateStorage,
      targetChapterIndex: targetChapter,
    );
    final isolate = await Isolate.spawn(
      epubOpenWorkerMain,
      request,
      onExit: exit.sendPort,
    );

    final portReady = Completer<SendPort>();
    final openedDone = Completer<EpubOpenedMessage>();
    final chapterText = Completer<EpubChapterTextMessage>();
    final completedDone = Completer<EpubCompletedMessage>();
    reply.listen((message) {
      if (message is SendPort) {
        if (!portReady.isCompleted) portReady.complete(message);
        return;
      }
      if (message is EpubOpenedMessage && !openedDone.isCompleted) {
        openedDone.complete(message);
      } else if (message is EpubChapterTextMessage &&
          !chapterText.isCompleted) {
        chapterText.complete(message);
      } else if (message is EpubCompletedMessage && !completedDone.isCompleted) {
        completedDone.complete(message);
      }
    });

    final controlPort = await portReady.future.timeout(
      const Duration(seconds: 30),
    );
    // 按需请求在首屏消息之前发出：worker 的控制监听在会话打开期间的
    // await 点入队，章节边界必然能看到该请求（全书极小，构建很快）。
    controlPort.send(['need', 0]);
    final opened = await openedDone.future.timeout(
      const Duration(seconds: 30),
    );
    expect(opened.targetChapterIndex, targetChapter);
    expect(opened.offsetsFinal, isFalse);
    expect(opened.chapters, hasLength(legacy.chapters.length));
    expect(opened.chapters[targetChapter].startIndex, -1);
    expect(opened.previewText, isNotNull);
    // 首屏预览应等于目标章的转换文本（本书各章均补题写入）。
    final targetRecord = legacy.chapters[targetChapter];
    final targetSegment = legacy.fullContent.substring(
      targetRecord.startIndex,
      targetRecord.endIndex,
    );
    expect(
      opened.previewText!,
      EpubParagraphMarker.hasLeadingTitle(
        opened.previewText!,
        targetRecord.title,
      )
          ? targetSegment
          : targetSegment.substring(targetRecord.title.length + 2),
    );

    final needMessage = await chapterText.future.timeout(
      const Duration(seconds: 30),
    );
    expect(needMessage.chapterIndex, 0);
    expect(needMessage.text, isNotEmpty);

    final completed = await completedDone.future.timeout(
      const Duration(seconds: 30),
    );
    expect(completed.chapters, hasLength(legacy.chapters.length));
    for (var i = 0; i < completed.chapters.length; i++) {
      expect(completed.chapters[i].title, legacy.chapters[i].title);
      expect(completed.chapters[i].startIndex, legacy.chapters[i].startIndex);
      expect(completed.chapters[i].endIndex, legacy.chapters[i].endIndex);
    }

    // worker 提交的缓存与 meta 必须与整体 parse 产物一致。
    final workerCache = await File(
      PathUtils.getEpubCachePath(bookUrl),
    ).readAsString();
    expect(workerCache, legacyCache);
    final workerMeta = jsonDecode(
      await File(PathUtils.getEpubCacheMetaPath(bookUrl)).readAsString(),
    ) as Map<String, dynamic>;
    expect(workerMeta['version'], legacyMeta['version']);
    expect(workerMeta['sourceSize'], legacyMeta['sourceSize']);
    expect(workerMeta['sourceModified'], legacyMeta['sourceModified']);
    expect(workerMeta['imageCount'], legacyMeta['imageCount']);
    // 不允许残留临时文件。
    expect(
      File('${PathUtils.getEpubCachePath(bookUrl)}.building').existsSync(),
      isFalse,
    );

    isolate.kill(priority: Isolate.immediate);
    reply.close();
    exit.close();
    await isolateExited.future.timeout(const Duration(seconds: 5));
  });

  test('worker 对损坏文件回发失败消息', () async {
    final corrupt = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}'
      'legado_epub_corrupt_${DateTime.now().microsecondsSinceEpoch}.epub',
    );
    await corrupt.writeAsBytes(List<int>.generate(64, (i) => i & 0xFF));
    final corruptUrl = 'local://${corrupt.path}';
    try {
      final reply = ReceivePort();
      final request = EpubOpenRequest(
        replyPort: reply.sendPort,
        bookUrl: corruptUrl,
        filePath: corrupt.path,
        projectRoot: PathUtils.projectRoot,
        privateStorage: PathUtils.isUsingPrivateStorage,
        targetChapterIndex: 0,
      );
      final isolate = await Isolate.spawn(epubOpenWorkerMain, request);
      final messages = await reply.take(2).toList();
      expect(messages[0], isA<SendPort>());
      expect(messages[1], isA<EpubFailedMessage>());
      isolate.kill(priority: Isolate.immediate);
      reply.close();
    } finally {
      if (await corrupt.exists()) await corrupt.delete();
    }
  });

  test('构建中途 kill：无缓存/meta 残留，.building 允许残留', () async {
    final bigFile = await _writeEpub(_buildManyChapterArchive(60), 'many');
    final bigUrl = 'local://${bigFile.path}';
    try {
      final reply = ReceivePort();
      final exit = ReceivePort();
      final isolateExited = Completer<void>();
      exit.listen((_) => isolateExited.complete());
      final request = EpubOpenRequest(
        replyPort: reply.sendPort,
        bookUrl: bigUrl,
        filePath: bigFile.path,
        projectRoot: PathUtils.projectRoot,
        privateStorage: PathUtils.isUsingPrivateStorage,
        targetChapterIndex: 10,
      );
      final isolate = await Isolate.spawn(
        epubOpenWorkerMain,
        request,
        onExit: exit.sendPort,
      );
      await reply.first as SendPort;
      // 控制端口可用即说明 worker 已进入会话构建；60 章的顺序构建远未
      // 完成（缓存只在 finishBuild 提交），此时 kill 等价于任意阶段取消。
      await Future<void>.delayed(const Duration(milliseconds: 30));
      isolate.kill(priority: Isolate.immediate);
      reply.close();
      // 先等 onExit 再关端口：提前 close 会丢掉退出消息。
      await isolateExited.future.timeout(const Duration(seconds: 5));
      exit.close();
      expect(
        File(PathUtils.getEpubCachePath(bigUrl)).existsSync(),
        isFalse,
        reason: '构建未完成不得提交缓存',
      );
      expect(File(PathUtils.getEpubCacheMetaPath(bigUrl)).existsSync(), isFalse);
      // 流式提交的 .building 贯穿构建期，kill 后允许残留（不参与
      // isCacheValid，下一次构建的截断打开会整体替换，见下一条测试）。
    } finally {
      // Isolate.kill 立即终止 worker：源 EPUB 与 .building 的句柄无法在
      // 死前关闭，残留到测试进程退出（tool/epub_open/handle_lifecycle_probe.dart
      // 实证）。删除失败在此为预期，不作为失败信号。
      try {
        if (await bigFile.exists()) await bigFile.delete();
      } on FileSystemException {
        // 句柄残留导致的共享冲突：预期。
      }
      try {
        final building =
            File('${PathUtils.getEpubCachePath(bigUrl)}.building');
        if (await building.exists()) await building.delete();
      } on FileSystemException {
        // 同上。
      }
      final assets = Directory(PathUtils.getEpubAssetDir(bigUrl));
      if (await assets.exists()) await assets.delete(recursive: true);
    }
  });

  test('kill 残留的 .building 被下一次构建截断替换并正常提交', () async {
    final bigFile = await _writeEpub(_buildManyChapterArchive(60), 'residue');
    final bigUrl = 'local://${bigFile.path}';
    try {
      // 先布置一个"死构建"残留：打开 sink 写入前缀并持有句柄不关闭
      // （等价于被 kill 的 worker），下一次构建必须能截断替换。
      final buildingPath = '${PathUtils.getEpubCachePath(bigUrl)}.building';
      await File(buildingPath).parent.create(recursive: true);
      final deadSink = File(buildingPath).openWrite(mode: FileMode.write);
      deadSink.add('stale-prefix-from-dead-build'.codeUnits);
      await deadSink.flush();

      // 下一次构建：与 worker 相同的流式路径。
      final session = (await EpubParseSession.open(bigFile, bigUrl))!;
      final plans = session.plans;
      await session.beginStreamingCommit();
      for (var i = 0; i < plans.length; i++) {
        session.appendChapterToCache(
          plans[i].title,
          await session.convertChapter(i),
        );
      }
      await session.finishBuild();
      await session.close();

      final cache = await File(PathUtils.getEpubCachePath(bigUrl)).readAsString();
      expect(cache, isNot(contains('stale-prefix-from-dead-build')));
      expect(cache, contains('第 60 章'));
      expect(
        await EpubParser.isCacheValid(bigFile, bigUrl),
        isTrue,
        reason: '替换后提交的缓存必须完整可用',
      );
      // deadSink 句柄仍开着：提交走复制回退（rename 因共享冲突被拒），
      // 锁定的 .building 允许残留到进程退出（已实证并登记的残差）；
      // 正常路径（无残留句柄）的"提交后无 .building"由其他测试覆盖。
    } finally {
      if (await bigFile.exists()) await bigFile.delete();
      for (final path in [
        PathUtils.getEpubCachePath(bigUrl),
        PathUtils.getEpubCacheMetaPath(bigUrl),
        '${PathUtils.getEpubCachePath(bigUrl)}.building',
      ]) {
        final file = File(path);
        try {
          if (await file.exists()) await file.delete();
        } on FileSystemException {
          // deadSink 句柄按设计泄漏（模拟死构建），.building 删除失败
          // 在此为预期；截断替换已被上方断言验证。
        }
      }
      final assets = Directory(PathUtils.getEpubAssetDir(bigUrl));
      if (await assets.exists()) await assets.delete(recursive: true);
    }
  });

  test('流式提交与整体 parse 缓存字节级一致；abort 清理半成品', () async {
    await EpubParser().parse(epubFile);
    final legacyCacheBytes = await File(
      PathUtils.getEpubCachePath(bookUrl),
    ).readAsBytes();
    await File(PathUtils.getEpubCachePath(bookUrl)).delete();
    await File(PathUtils.getEpubCacheMetaPath(bookUrl)).delete();

    final session = (await EpubParseSession.open(epubFile, bookUrl))!;
    final plans = session.plans;
    await session.beginStreamingCommit();
    for (var i = 0; i < plans.length; i++) {
      session.appendChapterToCache(
        plans[i].title,
        await session.convertChapter(i),
      );
    }
    await session.finishBuild();
    await session.close();

    // 字节级一致（比字符串对比更严格：UTF-8 编码分片拼接等价性的实证）。
    final workerCacheBytes = await File(
      PathUtils.getEpubCachePath(bookUrl),
    ).readAsBytes();
    expect(workerCacheBytes.length, legacyCacheBytes.length, reason: '字节长度');
    var byteIdentical = true;
    for (var i = 0; i < legacyCacheBytes.length; i++) {
      if (workerCacheBytes[i] != legacyCacheBytes[i]) {
        byteIdentical = false;
        break;
      }
    }
    expect(byteIdentical, isTrue, reason: '缓存文件字节级一致');
    expect(
      File('${PathUtils.getEpubCachePath(bookUrl)}.building').existsSync(),
      isFalse,
    );

    // abort 契约：中途放弃后无 cache/meta/.building。
    final abortedSession = (await EpubParseSession.open(epubFile, bookUrl))!;
    try {
      await abortedSession.beginStreamingCommit();
      abortedSession.appendChapterToCache(
        plans[0].title,
        await abortedSession.convertChapter(0),
      );
      // openWrite/add 异步创建文件；预转换首章并不提供额外 I/O 屏障。
      final building = File('${PathUtils.getEpubCachePath(bookUrl)}.building');
      final deadline = Stopwatch()..start();
      while (!await building.exists() &&
          deadline.elapsed < const Duration(seconds: 5)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await building.exists(), isTrue, reason: 'abort 前临时文件应存在');
    } finally {
      try {
        await abortedSession.abortStreamingCommit();
      } finally {
        await abortedSession.close();
      }
    }
    expect(
      File('${PathUtils.getEpubCachePath(bookUrl)}.building').existsSync(),
      isFalse,
      reason: 'abort 后无 .building',
    );
    expect(File(PathUtils.getEpubCachePath(bookUrl)).existsSync(), isTrue,
        reason: '此前提交的正式缓存不受 abort 影响');
  });

  test('worker 协作取消：边界退出、清理 .building 并回执取消消息', () async {
    final bigFile = await _writeEpub(_buildManyChapterArchive(60), 'cancel');
    final bigUrl = 'local://${bigFile.path}';
    try {
      final reply = ReceivePort();
      final exit = ReceivePort();
      final isolateExited = Completer<void>();
      exit.listen((_) => isolateExited.complete());
      final request = EpubOpenRequest(
        replyPort: reply.sendPort,
        bookUrl: bigUrl,
        filePath: bigFile.path,
        projectRoot: PathUtils.projectRoot,
        privateStorage: PathUtils.isUsingPrivateStorage,
        targetChapterIndex: 10,
      );
      await Isolate.spawn(
        epubOpenWorkerMain,
        request,
        onExit: exit.sendPort,
      );
      final cancelled = Completer<EpubCancelledMessage>();
      reply.listen((message) {
        if (message is SendPort) {
          // 控制端口就绪即取消：worker 在章节边界退出。
          message.send(const ['cancel']);
        } else if (message is EpubCancelledMessage && !cancelled.isCompleted) {
          cancelled.complete(message);
        }
      });
      await cancelled.future.timeout(const Duration(seconds: 30));
      await isolateExited.future.timeout(const Duration(seconds: 5));
      reply.close();
      exit.close();

      // 协作取消是优雅路径：abort 清理 .building、关闭 ZIP 流，无任何
      // 残留；源文件句柄已关闭（删除成功即证明，kill 路径做不到）。
      expect(
        File(PathUtils.getEpubCachePath(bigUrl)).existsSync(),
        isFalse,
        reason: '取消不得提交缓存',
      );
      expect(
        File('${PathUtils.getEpubCachePath(bigUrl)}.building').existsSync(),
        isFalse,
        reason: '取消必须清理 .building',
      );
      expect(File(PathUtils.getEpubCacheMetaPath(bigUrl)).existsSync(), isFalse);
      await bigFile.delete();
    } finally {
      if (await bigFile.exists()) await bigFile.delete();
      final assets = Directory(PathUtils.getEpubAssetDir(bigUrl));
      if (await assets.exists()) await assets.delete(recursive: true);
    }
  });

  test('主侧提前关闭端口：worker 仍完成构建并提交完整缓存', () async {
    final bigFile = await _writeEpub(_buildManyChapterArchive(60), 'many');
    final bigUrl = 'local://${bigFile.path}';
    try {
      final reply = ReceivePort();
      final request = EpubOpenRequest(
        replyPort: reply.sendPort,
        bookUrl: bigUrl,
        filePath: bigFile.path,
        projectRoot: PathUtils.projectRoot,
        privateStorage: PathUtils.isUsingPrivateStorage,
        targetChapterIndex: 0,
      );
      final isolate = await Isolate.spawn(epubOpenWorkerMain, request);
      await reply.first as SendPort;
      // 模拟阅读页退出：不再接收消息，worker 按设计继续完成构建以留下缓存。
      reply.close();
      final cachePath = PathUtils.getEpubCachePath(bigUrl);
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while (!File(cachePath).existsSync()) {
        if (DateTime.now().isAfter(deadline)) {
          fail('worker 未在期限内完成构建并提交缓存');
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(await File(cachePath).readAsString(), isNotEmpty);
      expect(
        await EpubParser.isCacheValid(bigFile, bigUrl),
        isTrue,
        reason: '提交后的缓存必须完整可用（存在⇒完整）',
      );
      final meta = jsonDecode(
        await File(PathUtils.getEpubCacheMetaPath(bigUrl)).readAsString(),
      ) as Map<String, dynamic>;
      expect(meta['sourceSize'], bigFile.lengthSync());
      isolate.kill(priority: Isolate.immediate);
    } finally {
      if (await bigFile.exists()) await bigFile.delete();
      for (final path in [
        PathUtils.getEpubCachePath(bigUrl),
        PathUtils.getEpubCacheMetaPath(bigUrl),
        '${PathUtils.getEpubCachePath(bigUrl)}.building',
      ]) {
        final file = File(path);
        if (await file.exists()) await file.delete();
      }
      final assets = Directory(PathUtils.getEpubAssetDir(bigUrl));
      if (await assets.exists()) await assets.delete(recursive: true);
    }
  });

  test('DOM LRU 淘汰后重转与首次一致，全序拼接与整体 parse 逐字节一致', () async {
    const chapterCount = 12; // > epubDocumentLruCap(8)：第 0 章必然被逐出
    final cssFile = await _writeEpub(
      _buildCssManyChapterArchive(chapterCount),
      'csslru',
    );
    final cssUrl = 'local://${cssFile.path}';
    try {
      final legacy = await EpubParser().parse(cssFile);
      final session = (await EpubParseSession.open(cssFile, cssUrl))!;

      final texts = List<String?>.filled(chapterCount, null);
      texts[0] = await session.convertChapter(0);
      // 样式确实参与：块对齐标记必须存在（此后重转若丢样式会不一致）。
      expect(texts[0]!, contains('[[LEGADO_EPUB_BLOCK|right]]'));
      for (var i = 1; i < chapterCount; i++) {
        texts[i] = await session.convertChapter(i);
      }

      // 12 个文档全部经过 LRU：第 0 章的 DOM 与条目解压缓存均已被逐出，
      // 重转走确定性重建（重新解压 + 重新建 DOM + 重建 resolver）。
      final reconverted = await session.convertChapter(0);
      expect(reconverted, texts[0], reason: '淘汰后重转应与首次一致');

      final buffer = StringBuffer();
      for (var i = 0; i < chapterCount; i++) {
        EpubParser.appendChapterText(buffer, legacy.chapters[i].title, texts[i]!);
      }
      expect(buffer.toString(), legacy.fullContent);
      await session.close();
    } finally {
      if (await cssFile.exists()) await cssFile.delete();
      for (final path in [
        PathUtils.getEpubCachePath(cssUrl),
        PathUtils.getEpubCacheMetaPath(cssUrl),
        '${PathUtils.getEpubCachePath(cssUrl)}.building',
      ]) {
        final file = File(path);
        if (await file.exists()) await file.delete();
      }
      final assets = Directory(PathUtils.getEpubAssetDir(cssUrl));
      if (await assets.exists()) await assets.delete(recursive: true);
    }
  });

  test('finishBuild 中途失败：abort 清理半成品且下一次构建成功', () async {
    if (!Platform.isWindows) {
      // 注入手段依赖 Windows 的目录删除共享冲突（打开的资产文件句柄
      // 会让 assetDir.delete(recursive) 抛出）；其他平台跳过。
      return;
    }
    final session = (await EpubParseSession.open(epubFile, bookUrl))!;
    final plans = session.plans;
    await session.beginStreamingCommit();
    // 转换第 0 章（扉页含图），资产目录与 .building 都已产生。
    session.appendChapterToCache(
      plans[0].title,
      await session.convertChapter(0),
    );
    final assetDir = Directory(PathUtils.getEpubAssetDir(bookUrl));
    expect(assetDir.existsSync(), isTrue, reason: '前置：资产目录已生成');

    // 注入提交期失败：锁定资产目录内的文件，finishBuild 的
    // assetDir.delete(recursive) 会抛出（Windows 共享冲突）。
    final assetFile = assetDir
        .listSync(recursive: true)
        .whereType<File>()
        .first;
    final lockHandle = await assetFile.open(mode: FileMode.append);
    try {
      await expectLater(session.finishBuild(), throwsA(isA<FileSystemException>()));
    } finally {
      await lockHandle.close();
    }

    // 模拟 worker 失败路径的清理。
    await session.abortStreamingCommit();
    await session.close();
    expect(
      File('${PathUtils.getEpubCachePath(bookUrl)}.building').existsSync(),
      isFalse,
      reason: '失败路径必须清理 .building',
    );
    expect(
      File(PathUtils.getEpubCachePath(bookUrl)).existsSync(),
      isFalse,
      reason: '失败路径不得提交正式缓存',
    );
    expect(
      File(PathUtils.getEpubCacheMetaPath(bookUrl)).existsSync(),
      isFalse,
      reason: '失败路径不得提交 meta',
    );

    // 清理后下一次构建正常完成（资产目录重建）。
    final nextSession = (await EpubParseSession.open(epubFile, bookUrl))!;
    final nextPlans = nextSession.plans;
    await nextSession.beginStreamingCommit();
    for (var i = 0; i < nextPlans.length; i++) {
      nextSession.appendChapterToCache(
        nextPlans[i].title,
        await nextSession.convertChapter(i),
      );
    }
    await nextSession.finishBuild();
    await nextSession.close();
    expect(
      await EpubParser.isCacheValid(epubFile, bookUrl),
      isTrue,
      reason: '下一次构建必须成功提交',
    );
  });

  test('ensureCache 等待注册的外部构建而不是自行解析', () async {
    final external = Completer<void>();
    EpubParser.registerExternalBuild(bookUrl, external.future);
    final ensureFuture = EpubParser.ensureCache(epubFile, bookUrl);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    // 外部构建未完成时 ensureCache 不能提前返回，也不应自行写缓存。
    expect(
      File(PathUtils.getEpubCachePath(bookUrl)).existsSync(),
      isFalse,
    );

    await EpubParser.writeCacheFiles(epubFile, bookUrl, '外部构建内容', imageCount: 0);
    external.complete();
    await ensureFuture;
    expect(
      await File(PathUtils.getEpubCachePath(bookUrl)).readAsString(),
      '外部构建内容',
    );
    EpubParser.unregisterExternalBuild(bookUrl, external.future);
  });

  test('ensureCache 在外部构建失败后跟随替代构建', () async {
    final first = Completer<void>();
    EpubParser.registerExternalBuild(bookUrl, first.future);
    final ensureFuture = EpubParser.ensureCache(epubFile, bookUrl);
    await Future<void>.delayed(const Duration(milliseconds: 30));

    // 模拟失败回退：先注册替代构建，再让第一次构建无产物结束。
    final second = Completer<void>();
    EpubParser.registerExternalBuild(bookUrl, second.future);
    first.complete();
    await Future<void>.delayed(const Duration(milliseconds: 30));

    await EpubParser.writeCacheFiles(epubFile, bookUrl, '回退构建内容', imageCount: 0);
    second.complete();
    await ensureFuture;
    expect(
      await File(PathUtils.getEpubCachePath(bookUrl)).readAsString(),
      '回退构建内容',
    );
    EpubParser.unregisterExternalBuild(bookUrl, second.future);
  });
}
