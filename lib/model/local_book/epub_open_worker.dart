import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import '../../utils/logger.dart';
import '../../utils/path_utils.dart';
import 'epub_parser.dart';

/// EPUB 打开 worker 的启动参数。
class EpubOpenRequest {
  final SendPort replyPort;
  final String bookUrl;
  final String filePath;
  final String projectRoot;
  final bool privateStorage;

  /// 首屏要优先准备的章节（来自恢复的阅读进度/目录跳转），worker 会夹取
  /// 到合法范围。
  final int targetChapterIndex;

  const EpubOpenRequest({
    required this.replyPort,
    required this.bookUrl,
    required this.filePath,
    required this.projectRoot,
    required this.privateStorage,
    required this.targetChapterIndex,
  });
}

/// worker → 主 isolate：会话打开成功，可显示首屏。
///
/// [previewText] 非空表示 TOC 快路径：目标章文本已就绪，章节偏移尚未确定
/// （-1 占位），整书仍在后台构建；为 null 表示 spine 兜底书，已在 worker
/// 完成旧整体解析并提交缓存，[chapters] 即最终偏移（[offsetsFinal] 为真）。
class EpubOpenedMessage {
  final int targetChapterIndex;
  final String? previewText;
  final List<EpubChapterRecord> chapters;
  final bool offsetsFinal;

  const EpubOpenedMessage({
    required this.targetChapterIndex,
    required this.chapters,
    required this.offsetsFinal,
    this.previewText,
  });
}

/// worker → 主 isolate：按需请求的章节文本（构建期间跳章用）。
class EpubChapterTextMessage {
  final int chapterIndex;
  final String text;

  const EpubChapterTextMessage(this.chapterIndex, this.text);
}

/// worker → 主 isolate：整书构建完成，缓存已提交，[chapters] 为最终偏移。
class EpubCompletedMessage {
  final List<EpubChapterRecord> chapters;

  const EpubCompletedMessage(this.chapters);
}

/// worker → 主 isolate：构建失败（ZIP/OPF 损坏、转换异常等）。
class EpubFailedMessage {
  final String error;

  const EpubFailedMessage(this.error);
}

/// worker → 主 isolate：构建被协作取消（同书新构建接管，控制消息
/// `['cancel']` 在章节边界生效）。
///
/// 收到方（旧阅读页）只做取消清理：不注册 compute 失败回退——同书新
/// 页面已经接管构建，回退只会造成重复整书解析。
class EpubCancelledMessage {
  const EpubCancelledMessage();
}

/// 单章正文的最大首屏预览长度（UTF-16 单元），与旧 quickInit 的 100KB
/// 上限一致，防止超大章节在主 isolate 分页过久。
const int epubPreviewMaxUnits = 102400;

/// 首屏预览按UTF-16单元限长，但不能暴露半个代理对或不完整的EPUB标记。
String truncateEpubPreview(String text) {
  if (text.length <= epubPreviewMaxUnits) return text;

  var end = epubPreviewMaxUnits;
  const markerPrefix = '[[LEGADO_EPUB_';
  final markerStart = text.lastIndexOf(markerPrefix, end - 1);
  if (markerStart >= 0) {
    final markerEnd = text.indexOf(']]', markerStart + markerPrefix.length);
    if (markerEnd < 0 || markerEnd + 2 > end) {
      end = markerStart;
    }
  }

  if (end > 0 && end < text.length) {
    final before = text.codeUnitAt(end - 1);
    final after = text.codeUnitAt(end);
    final splitsSurrogatePair =
        before >= 0xd800 &&
        before <= 0xdbff &&
        after >= 0xdc00 &&
        after <= 0xdfff;
    if (splitsSurrogatePair) end--;
  }
  return text.substring(0, end);
}

/// 乱序章节暂存上限。超出后丢弃索引最大的暂存结果，放置推进到该章时
/// 重新转换（确定性转换，允许少量重复计算换内存上限）。
const int epubStagingCap = 32;

/// EPUB 打开 worker 入口：以 `Isolate.spawn` 启动，长生命周期。
///
/// 消息顺序：先回发控制 [SendPort]，然后 `EpubOpenedMessage`；TOC 快路径
/// 之后按需回发 `EpubChapterTextMessage`，整书完成时回发
/// `EpubCompletedMessage`；任何失败回发 `EpubFailedMessage` 后退出。
/// 主 isolate → worker 的控制消息为 `['need', 章节索引]`，worker 在章节
/// 边界处理（单章同步转换期间消息排队等待，不抢占）。
void epubOpenWorkerMain(EpubOpenRequest request) {
  // Isolate 的库级静态不继承 UI 选定的库，必须重新初始化存储根。
  PathUtils.init(projectRoot: request.projectRoot);
  PathUtils.usePrivateStorage(request.privateStorage);
  runZonedGuarded(() => _runEpubOpen(request), (error, stackTrace) {
    LogHelper.error(
      '[EPUB-Worker] 构建异常退出',
      error: error,
      stackTrace: stackTrace,
    );
    request.replyPort.send(EpubFailedMessage(error.toString()));
  });
}

Future<void> _runEpubOpen(EpubOpenRequest request) async {
  final controlPort = ReceivePort();
  request.replyPort.send(controlPort.sendPort);
  final pendingNeeds = <int>[];
  var cancelRequested = false;
  controlPort.listen((message) {
    if (message is List && message.length == 2 && message[0] == 'need') {
      final index = message[1];
      if (index is int && index >= 0 && !pendingNeeds.contains(index)) {
        pendingNeeds.add(index);
      }
      return;
    }
    if (message is List && message.isNotEmpty && message[0] == 'cancel') {
      // 协作取消：在章节边界生效（单章同步转换期间消息排队等待）。
      cancelRequested = true;
    }
  });

  Future<void> yieldToEvents() => Future<void>.delayed(Duration.zero);

  // 提升到 try 外：失败路径（catch）需要显式关闭会话持有的 ZIP 流。
  EpubParseSession? session;
  try {
    final file = File(request.filePath);
    session = await EpubParseSession.open(file, request.bookUrl);

    // spine 兜底书：沿用旧整体解析（同一 isolate 内），解析即包含缓存提交。
    if (session == null) {
      LogHelper.info('[EPUB-Worker] 无 TOC，回退整体解析: ${file.path}');
      final result = await EpubParser().parse(file);
      final records = result.chapters
          .map(
            (chapter) => EpubChapterRecord(
              title: chapter.title,
              startIndex: chapter.startIndex,
              endIndex: chapter.endIndex,
              isVolume: chapter.isVolume,
              level: chapter.level,
              parentId: chapter.parentId,
            ),
          )
          .toList();
      request.replyPort.send(
        EpubOpenedMessage(
          targetChapterIndex: request.targetChapterIndex,
          chapters: records,
          offsetsFinal: true,
        ),
      );
      LogHelper.info('[EPUB-Worker] 整书构建完成（spine 兜底）');
      return;
    }

    final plans = session.plans;
    final target = request.targetChapterIndex.clamp(0, plans.length - 1);
    LogHelper.info(
      '[EPUB-Worker] 会话打开: ${file.path}, ${plans.length} 章, 目标章=$target',
    );
    final targetFullText = await session.convertChapter(target);
    final previewText = truncateEpubPreview(targetFullText);
    request.replyPort.send(
      EpubOpenedMessage(
        targetChapterIndex: target,
        previewText: previewText,
        chapters: plans,
        offsetsFinal: false,
      ),
    );

    // 流式提交：逐章写入 <缓存>.building，取代整书 StringBuffer——
    // 构建工作集从 O(整本书) 降到 O(单章及暂存文本)，缓存文件与旧
    // 整串路径逐字节一致（utf8 分片编码拼接等价）。
    await session.beginStreamingCommit();
    final records = <EpubChapterRecord>[];
    final staged = <int, String>{target: targetFullText};
    for (var i = 0; i < plans.length; i++) {
      // 协作取消在章节边界生效：清理半成品并回执后退出。
      if (cancelRequested) {
        await session.abortStreamingCommit();
        await session.close();
        request.replyPort.send(const EpubCancelledMessage());
        return;
      }
      // 章节边界处理按需请求：目标章若在游标之前则直接转换回发，
      // 在游标之后（含当前章）则暂存等待放置，避免重复转换。
      while (pendingNeeds.isNotEmpty) {
        final need = pendingNeeds.removeAt(0);
        if (need >= plans.length) continue;
        var text = staged.remove(need);
        text ??= await session.convertChapter(need);
        if (need >= i) {
          staged[need] = text;
          if (staged.length > epubStagingCap) {
            staged.remove(staged.keys.reduce((a, b) => a > b ? a : b));
          }
        }
        request.replyPort.send(EpubChapterTextMessage(need, text));
        await yieldToEvents();
      }

      var text = staged.remove(i);
      text ??= await session.convertChapter(i);
      final (startIndex, endIndex) = session.appendChapterToCache(
        plans[i].title,
        text,
      );
      final plan = plans[i];
      records.add(
        EpubChapterRecord(
          title: plan.title,
          startIndex: startIndex,
          endIndex: endIndex,
          isVolume: plan.isVolume,
          level: plan.level,
          parentId: plan.parentId,
        ),
      );
      await yieldToEvents();
    }

    await session.finishBuild();
    LogHelper.info(
      '[EPUB-Worker] 整书构建完成: ${records.length} 章, '
      '${session.cachedCharCount} 字符',
    );
    request.replyPort.send(EpubCompletedMessage(records));
  } catch (error, stackTrace) {
    LogHelper.error('[EPUB-Worker] 构建失败', error: error, stackTrace: stackTrace);
    // 构建失败即会话终止：清理半成品 .building（幂等；删除失败可容忍，
    // 下次构建截断打开会替换），并显式关闭底层 ZIP 流——isolate 退出
    // 不会自动关闭 dart:io 文件句柄（已实证），必须显式关闭。
    await session?.abortStreamingCommit();
    await session?.close();
    request.replyPort.send(EpubFailedMessage(error.toString()));
  } finally {
    controlPort.close();
  }
}
