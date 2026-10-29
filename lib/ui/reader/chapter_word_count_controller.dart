import 'dart:async';
import 'dart:collection';

import '../../data/dao/cache_dao.dart';
import '../../model/local_book/local_book_reader_service.dart';
import '../../utils/logger.dart';

/// 目录里每章「多少字」的来源：内存 Map + `caches` 表持久化 + 分批预加载。
///
/// 从 read_page.dart 抽出的第二簇（⑦-7）。和会话簇不同，这个簇**不是纯消费者**，
/// 它是被多方写入的共享缓存，所以抽出来的重点是把所有权收进来：
/// 内存 Map 只能通过本类的方法改，外部只拿 [counts]（只读视图）。
///
/// 缓存键格式 `wordcount_<bookUrl>_<chapterIndex>`，deadline 传 0 表示不过期。
/// 章节边界一变（切换 TXT 目录规则、切换编码）这套索引就全部失效，
/// 所以那两个场合调 [clear] 整体清掉，而不是逐条订正。
class ChapterWordCountController {
  final Map<int, int> _counts = {};

  /// 有新字数落进内存时通知宿主刷新。抽出来之前这里是散在各处的 `setState(() {})`。
  final void Function() onUpdated;

  bool _cancelled = false;
  Completer<void>? _canceller;

  ChapterWordCountController({required this.onUpdated});

  /// 只读视图，直接给目录抽屉用。
  ///
  /// 返回的是活视图不是拷贝：抽屉每帧读它，拷贝会让长目录白付一次复制。
  /// 外部拿不到写权限，写只能走 [record] / [clear] / [preload]。
  Map<int, int> get counts => UnmodifiableMapView(_counts);

  /// 记下某一章的字数。加载章节正文后调用。
  ///
  /// 刻意不写 `caches` 表——保持抽取前的行为。这里的字数是在**替换净化后的
  /// 正文**上算的，而 [preload] 是在原始正文上算的，两者口径不同；写进同一张
  /// 表会让「先读过的章」和「预加载的章」显示的数字不一致。这个不一致是既有
  /// 现象，不在 ⑦-7 范围内。
  void record(int chapterIndex, int wordCount) {
    _counts[chapterIndex] = wordCount;
  }

  /// 取消正在跑的预加载。切目录规则、切编码、退出阅读页时调用。
  void cancelPreload() {
    _cancelled = true;
    // 判 isCompleted：同一个 Completer 可能已经被上一轮完成过。
    // 抽出来之前这里靠调用点补一次 `_batchLoadCanceller = Completer()` 兜着，
    // 一旦 preload 提前 return 就会二次 complete 抛 StateError（被外层 catch
    // 吞掉，表现为预加载静默不启动）。收进来一起判掉。
    final canceller = _canceller;
    if (canceller != null && !canceller.isCompleted) {
      canceller.complete();
    }
  }

  /// 清空内存与库里这本书的字数缓存。章节边界变化后调用。
  Future<void> clear({required String bookUrl, CacheDao? cacheDao}) async {
    _counts.clear();
    if (cacheDao == null) return;
    try {
      final allCaches = await cacheDao.getAllCaches();
      for (final cache in allCaches) {
        if (cache.key.startsWith('wordcount_${bookUrl}_')) {
          await cacheDao.deleteCache(cache.key);
        }
      }
    } catch (e) {
      LogHelper.error('[字数预加载] 清除缓存失败', error: e);
    }
  }

  /// 分批预加载所有章节字数。
  ///
  /// 先把库里已缓存的读进内存，再只补没缓存的那些；每 20 章歇 50ms，
  /// 避免长目录把 UI 卡住。字数为 0 视为读取失败，不落库，下次重试。
  ///
  /// [readContent] 由宿主提供，返回 null 表示读不到（含被取消）。
  Future<void> preload({
    required String bookUrl,
    required List<ChapterInfo> chapters,
    required CacheDao? cacheDao,
    required Future<String?> Function(ChapterInfo chapter) readContent,
  }) async {
    if (chapters.isEmpty || cacheDao == null) return;

    _cancelled = false;
    _canceller = Completer<void>();
    final cancelFuture = _canceller!.future;

    final totalChapters = chapters.length;
    const batchSize = 20;
    const batchDelay = Duration(milliseconds: 50);
    final startTime = DateTime.now().millisecondsSinceEpoch;

    LogHelper.info('[字数预加载] 开始: 总章节=$totalChapters');

    await _loadCached(bookUrl: bookUrl, cacheDao: cacheDao);
    final cachedCount = _counts.length;
    if (cachedCount > 0) {
      LogHelper.debug('[字数预加载] 从缓存加载了 $cachedCount 章');
    }

    if (_cancelled) return;
    onUpdated();

    int loadedCount = 0;
    const showCount = 3; // 首尾各显示 3 条
    bool middleLogged = false;
    final totalUncached = totalChapters - _counts.length;
    final enableCompression = totalUncached > showCount * 2; // 超过 6 条才压缩
    for (int start = 0; start < totalChapters; start += batchSize) {
      if (_cancelled) return;

      final end = (start + batchSize).clamp(0, totalChapters);
      bool hasNewData = false;

      for (int i = start; i < end; i++) {
        if (_counts.containsKey(i)) continue; // 已缓存，跳过
        if (chapters[i].isVolume) continue; // 跳过卷标题
        if (_cancelled) return;

        try {
          final chapter = chapters[i];

          // 智能首尾日志：超过 6 条时只显示前 3、后 3，中间用统计替代
          final uncachedIndex = loadedCount;
          if (!enableCompression || uncachedIndex < showCount) {
            LogHelper.debug('[字数预加载] 第${i + 1}章: ${chapter.title}');
          } else if (uncachedIndex == showCount && !middleLogged) {
            LogHelper.debug(
              '[字数预加载] 中间已处理 ${totalUncached - showCount * 2} 章...',
            );
            middleLogged = true;
          }

          // 同时等读取和取消信号，取消时 cancelFuture 先完成、返回 null
          String? content;
          try {
            content = await Future.any([
              readContent(chapter),
              cancelFuture.then((_) => null),
            ]);
          } catch (e) {
            // Future.any 可能抛出异常，忽略
          }

          if (_cancelled || content == null) return;

          final wordCount = countWords(content);

          // 只有字数大于 0 才保存，0 表示加载失败，下次会重试
          if (wordCount > 0) {
            _counts[i] = wordCount;
            hasNewData = true;
            loadedCount++;

            // 后 3 条日志（仅压缩模式下）
            if (enableCompression &&
                uncachedIndex >= totalUncached - showCount) {
              LogHelper.debug('[字数预加载] 第${i + 1}章: ${chapter.title}');
            }

            await cacheDao.saveCache(
              'wordcount_${bookUrl}_$i',
              wordCount.toString(),
              0,
              bookUrl: bookUrl,
              kind: 'wordcount',
            );
          }
        } catch (e) {
          // 不设置字数，保持未加载状态，下次打开时会重试
        }
      }

      if (hasNewData && end % 100 == 0) {
        LogHelper.debug('[字数预加载] 进度: $end/$totalChapters');
      }

      if (hasNewData) onUpdated();

      if (end < totalChapters) {
        await Future.delayed(batchDelay);
      }
    }

    final elapsed = DateTime.now().millisecondsSinceEpoch - startTime;
    LogHelper.info(
      '[字数预加载] 完成: 新增加载 $loadedCount 章, 总计 ${_counts.length} 章, 耗时 ${elapsed}ms',
    );
  }

  /// 从 `caches` 表把这本书已算过的字数读进内存。
  Future<void> _loadCached({
    required String bookUrl,
    required CacheDao cacheDao,
  }) async {
    try {
      final prefix = 'wordcount_${bookUrl}_';
      final allCaches = await cacheDao.getAllCaches();
      for (final cache in allCaches) {
        if (!cache.key.startsWith(prefix)) continue;
        final index = int.tryParse(cache.key.substring(prefix.length));
        final wordCount = int.tryParse(cache.value ?? '0');
        if (index != null && wordCount != null) {
          _counts[index] = wordCount;
        }
      }
    } catch (e) {
      LogHelper.error('[字数预加载] 读取缓存失败', error: e);
    }
  }

  static final RegExp _htmlTagRegExp = RegExp(r'<[^>]*>');
  static final RegExp _whitespaceRegExp = RegExp(r'\s+');

  /// 去掉 HTML 标签和全部空白后的字符数。
  ///
  /// 和阅读会话的「中文字数」不是一个口径：这里数的是所有非空白字符，
  /// 拉丁字母、数字都算，用于目录里显示章节长度。
  static int countWords(String content) {
    if (content.isEmpty) return 0;
    final plainText = content.replaceAll(_htmlTagRegExp, '');
    return plainText.replaceAll(_whitespaceRegExp, '').length;
  }
}
