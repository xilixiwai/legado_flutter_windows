/// 真实大样本（如《剑来》474 章）的阶段化会话等价验证。
///
/// 仅当环境变量 `LEGADO_REAL_EPUB` 指向真实 EPUB 文件时执行；未设置时跳过，
/// 不进入常规全量测试。验证三件事：
/// 1. 会话按 worker 顺序（目标章优先暂存 → 按 spine 序推进拼接）的产物与
///    整体 parse 逐字节一致：全文、章节偏移、缓存文件与 meta 字段；
/// 2. 真实规模下构建能在测试时限内完成；
/// 3. 提交后无 `.building` 残留。
///
/// 用法：
/// `LEGADO_REAL_EPUB="E:\...\剑来.epub" flutter test test/model/local_book/epub_session_real_scale_test.dart`
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/utils/path_utils.dart';

void main() {
  final realPath = Platform.environment['LEGADO_REAL_EPUB'] ?? '';
  late Directory sandbox;
  late File sourceFile;
  late String bookUrl;

  setUpAll(() {
    sandbox = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}'
      'legado_epub_session_real_${DateTime.now().microsecondsSinceEpoch}',
    )..createSync(recursive: true);
    PathUtils.init(projectRoot: sandbox.path);
    PathUtils.usePrivateStorage(false);
    sourceFile = File(realPath);
    bookUrl = 'local://${sourceFile.path}';
  });

  tearDownAll(() async {
    final dir = sandbox;
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('真实大样本：worker 顺序构建与整体 parse 逐字节一致', () async {
    expect(await sourceFile.exists(), isTrue, reason: '样本文件必须存在');

    final watch = Stopwatch()..start();
    final legacy = await EpubParser().parse(sourceFile);
    final legacyMs = watch.elapsedMilliseconds;
    final legacyCache = await File(
      PathUtils.getEpubCachePath(bookUrl),
    ).readAsString();
    final legacyMeta = jsonDecode(
      await File(PathUtils.getEpubCacheMetaPath(bookUrl)).readAsString(),
    ) as Map<String, dynamic>;

    // 清理整体 parse 的产物，让会话从零构建。
    await File(PathUtils.getEpubCachePath(bookUrl)).delete();
    await File(PathUtils.getEpubCacheMetaPath(bookUrl)).delete();

    watch.reset();
    final session = await EpubParseSession.open(sourceFile, bookUrl);
    final openMs = watch.elapsedMilliseconds;
    expect(session, isNotNull);
    final plans = session!.plans;
    expect(plans, hasLength(legacy.chapters.length));
    for (var i = 0; i < plans.length; i++) {
      expect(plans[i].title, legacy.chapters[i].title, reason: '章 $i 标题');
    }

    // 模拟 worker 顺序：目标章优先转换暂存，其余按 spine 序推进放置。
    const target = 2;
    final staged = <int, String>{target: await session.convertChapter(target)};
    final targetMs = watch.elapsedMilliseconds;
    final buffer = StringBuffer();
    final offsets = <(int, int)>[];
    for (var i = 0; i < plans.length; i++) {
      final text = staged.remove(i) ?? await session.convertChapter(i);
      offsets.add(
        EpubParser.appendChapterText(buffer, plans[i].title, text),
      );
    }
    final assembleMs = watch.elapsedMilliseconds;
    await session.finishBuild(buffer.toString());
    final finishMs = watch.elapsedMilliseconds - assembleMs;

    // 最坏单章转换时长：按整体 parse 偏移找最长章，单独转换计时。
    var longest = 0;
    for (var i = 0; i < legacy.chapters.length; i++) {
      if (legacy.chapters[i].endIndex - legacy.chapters[i].startIndex >
          legacy.chapters[longest].endIndex -
              legacy.chapters[longest].startIndex) {
        longest = i;
      }
    }
    watch.reset();
    await session.convertChapter(longest);
    final longestMs = watch.elapsedMilliseconds;

    expect(buffer.toString(), legacy.fullContent, reason: '全文逐字节一致');
    for (var i = 0; i < plans.length; i++) {
      expect(offsets[i].$1, legacy.chapters[i].startIndex, reason: '章 $i 起点');
      expect(offsets[i].$2, legacy.chapters[i].endIndex, reason: '章 $i 终点');
    }
    final cache = await File(PathUtils.getEpubCachePath(bookUrl)).readAsString();
    expect(cache, legacyCache, reason: '缓存文件与整体 parse 产物一致');
    final meta = jsonDecode(
      await File(PathUtils.getEpubCacheMetaPath(bookUrl)).readAsString(),
    ) as Map<String, dynamic>;
    expect(meta['version'], legacyMeta['version'], reason: 'meta 版本');
    expect(meta['imageCount'], legacyMeta['imageCount'], reason: 'meta 图片数');
    expect(meta['sourceSize'], legacyMeta['sourceSize'], reason: 'meta 源大小');
    expect(meta['sourceModified'], legacyMeta['sourceModified'], reason: 'meta 源修改时间');
    expect(
      File('${PathUtils.getEpubCachePath(bookUrl)}.building').existsSync(),
      isFalse,
      reason: '无 .building 残留',
    );

    print(
      '[real-scale] 章节数=${plans.length} 总字符=${buffer.length} '
      'legacyParse=${legacyMs}ms open=$openMs '
      'targetConvert=${targetMs - openMs} assemble=${assembleMs - targetMs} '
      'finishBuild=$finishMs 最长章=$longest '
      '(${legacy.chapters[longest].endIndex - legacy.chapters[longest].startIndex}字符 '
      '单次转换=${longestMs}ms)',
    );
  }, timeout: const Timeout(Duration(minutes: 10)),
     skip: realPath.isEmpty ? '未设置 LEGADO_REAL_EPUB，跳过真实大样本验证' : null);
}
