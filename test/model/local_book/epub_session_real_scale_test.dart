/// 真实大样本（如《剑来》474 章）的阶段化会话等价验证。
///
/// 仅当环境变量 `LEGADO_REAL_EPUB` 指向真实 EPUB 文件时执行；未设置时跳过，
/// 不进入常规全量测试。验证四件事：
/// 1. 会话按 worker 顺序（目标章优先暂存 → 流式逐章提交）的产物与整体
///    parse 逐字节一致：缓存文件字节、章节偏移与 meta 字段；
/// 2. 真实规模下构建能在测试时限内完成；
/// 3. 提交后无 `.building` 残留；
/// 4. DOM LRU + 条目缓存释放启用时，最坏单章重复转换仍然确定性一致。
///
/// 用法：
/// `LEGADO_REAL_EPUB="E:\...\剑来.epub" flutter test test/model/local_book/epub_session_real_scale_test.dart`
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/epub_content_marker.dart';
import 'package:legado_windows/model/local_book/epub_parser.dart';
import 'package:legado_windows/utils/path_utils.dart';

bool _bytesEqual(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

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

  test('真实大样本：worker 顺序流式构建与整体 parse 逐字节一致', () async {
    expect(await sourceFile.exists(), isTrue, reason: '样本文件必须存在');

    final watch = Stopwatch()..start();
    final legacy = await EpubParser().parse(sourceFile);
    final legacyMs = watch.elapsedMilliseconds;
    final legacyCacheBytes =
        await File(PathUtils.getEpubCachePath(bookUrl)).readAsBytes();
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

    // 模拟 worker 顺序：目标章优先转换暂存，其余按 spine 序流式提交。
    const target = 2;
    final staged = <int, String>{target: await session.convertChapter(target)};
    final targetMs = watch.elapsedMilliseconds;
    await session.beginStreamingCommit();
    final offsets = <(int, int)>[];
    for (var i = 0; i < plans.length; i++) {
      final text = staged.remove(i) ?? await session.convertChapter(i);
      offsets.add(session.appendChapterToCache(plans[i].title, text));
    }
    final assembleMs = watch.elapsedMilliseconds;

    // 最坏单章转换时长：按整体 parse 偏移找最长章；此时该章的 DOM 与
    // 条目缓存均已被 LRU/释放逐出，测的是"确定性重建"路径。
    var longest = 0;
    for (var i = 0; i < legacy.chapters.length; i++) {
      if (legacy.chapters[i].endIndex - legacy.chapters[i].startIndex >
          legacy.chapters[longest].endIndex -
              legacy.chapters[longest].startIndex) {
        longest = i;
      }
    }
    watch.reset();
    final longestReconverted = await session.convertChapter(longest);
    final longestMs = watch.elapsedMilliseconds;

    final finishStart = watch.elapsedMilliseconds;
    await session.finishBuild();
    final finishMs = watch.elapsedMilliseconds - finishStart;

    // 流式提交的字节与整体 parse 的字节必须完全一致（缓存文件级对比，
    // 比字符串对比更严格）。
    final workerCacheBytes =
        await File(PathUtils.getEpubCachePath(bookUrl)).readAsBytes();
    expect(
      _bytesEqual(workerCacheBytes, legacyCacheBytes),
      isTrue,
      reason: '缓存文件字节级一致',
    );
    for (var i = 0; i < plans.length; i++) {
      expect(offsets[i].$1, legacy.chapters[i].startIndex, reason: '章 $i 起点');
      expect(offsets[i].$2, legacy.chapters[i].endIndex, reason: '章 $i 终点');
    }
    // 最长章重复转换（缓存已逐出）必须与整体 parse 的分段一致。
    final longestSegment = legacy.fullContent.substring(
      legacy.chapters[longest].startIndex,
      legacy.chapters[longest].endIndex,
    );
    final longestTitle = legacy.chapters[longest].title;
    final normalized = EpubParagraphMarker.hasLeadingTitle(
          longestReconverted,
          longestTitle,
        )
        ? longestSegment
        : longestSegment.substring(longestTitle.length + 2);
    expect(longestReconverted, normalized, reason: '最长章淘汰后重转一致');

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
      '[real-scale] 章节数=${plans.length} 总字符=${session.cachedCharCount} '
      'legacyParse=${legacyMs}ms open=$openMs '
      'targetConvert=${targetMs - openMs} assemble=${assembleMs - targetMs} '
      'finishBuild=$finishMs 最长章=$longest '
      '(${legacy.chapters[longest].endIndex - legacy.chapters[longest].startIndex}字符 '
      '淘汰后重转=${longestMs}ms)',
    );
  }, timeout: const Timeout(Duration(minutes: 10)),
     skip: realPath.isEmpty ? '未设置 LEGADO_REAL_EPUB，跳过真实大样本验证' : null);
}
