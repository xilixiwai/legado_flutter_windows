import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../../data/dao/cache_dao.dart';
import '../../data/entities/book.dart';
import '../../data/entities/replace_rule.dart';
import '../../config/app_constants.dart';
import '../../model/local_book/epub_content_marker.dart';
import '../../model/local_book/local_book_reader_service.dart';
import '../../utils/logger.dart';
import '../../utils/path_utils.dart';
import 'provider/chapter_provider.dart' show displayTextForSearch;

/// Metadata identity follows the local reader's existing file snapshot contract.
/// It deliberately avoids hashing an entire large book on every open.
class LocalWordCountIdentity {
  final String? scope;
  final List<(File, FileStat)> _files;

  LocalWordCountIdentity._(this.scope, this._files);

  Future<bool> isCurrent() async {
    try {
      for (final (file, before) in _files) {
        final after = await file.stat();
        if (after.type != FileSystemEntityType.file ||
            after.size != before.size ||
            after.modified != before.modified ||
            after.changed != before.changed) {
          return false;
        }
      }
      return true;
    } on FileSystemException {
      return false;
    }
  }
}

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
  String? _cacheScope;
  bool _hasCacheScope = false;

  ChapterWordCountController({required this.onUpdated});

  /// 只读视图，直接给目录抽屉用。
  ///
  /// 返回的是活视图不是拷贝：抽屉每帧读它，拷贝会让长目录白付一次复制。
  /// 外部拿不到写权限，写只能走 [record] / [clear] / [preload]。
  Map<int, int> get counts => UnmodifiableMapView(_counts);

  /// 记下某一章的字数。加载章节正文后调用。
  ///
  /// 当前章立即显示；持久化由 [preload] 读取完整、同口径正文后统一完成，
  /// 避免将 EPUB 冷开时尚未补全的预览字数写入永久缓存。
  void record(int chapterIndex, int wordCount) {
    _counts[chapterIndex] = wordCount;
  }

  /// 规则变化时先取消旧任务，再清掉内存；不删除其他口径的磁盘缓存。
  void invalidate() {
    cancelPreload();
    _counts.clear();
    _cacheScope = null;
    _hasCacheScope = false;
  }

  /// 计数口径与替换规则的身份；详情页与阅读器必须使用同一个身份。
  static String cacheScope(Book book, Iterable<ReplaceRule> rules) => sha256
      .convert(
        utf8.encode(
          jsonEncode([
            book.name,
            book.origin,
            for (final rule in rules) rule.toJson(),
          ]),
        ),
      )
      .toString();

  /// Reader and details share the same persisted identity. An unknown/automatic
  /// TXT charset cannot prove which decoder was used, so only live counts apply.
  static Future<LocalWordCountIdentity?> localCacheIdentity(
    Book book,
    Iterable<ReplaceRule> rules,
    Iterable<ChapterInfo> chapters, {
    required String? charset,
  }) async {
    if (!book.bookUrl.startsWith(AppConstants.localScheme)) return null;
    final file = File(book.bookUrl.substring(AppConstants.localScheme.length));
    final isEpub = file.path.toLowerCase().endsWith('.epub');
    final canPersist =
        isEpub ||
        const {
          'UTF-8',
          'UTF-16LE',
          'UTF-16BE',
          'GB18030',
          'GBK',
          'Latin1',
        }.contains(charset);
    try {
      final files = <(File, FileStat)>[];
      for (final input in [
        file,
        if (isEpub) File(PathUtils.getEpubCachePath(book.bookUrl)),
      ]) {
        final stat = await input.stat();
        if (stat.type != FileSystemEntityType.file) return null;
        files.add((input, stat));
      }
      final scope = sha256
          .convert(
            utf8.encode(
              jsonEncode([
                // Bump this revision when the decoder/preparation contract changes.
                'local-visible-253-gb18030-252',
                cacheScope(book, rules),
                isEpub ? 'EPUB' : charset,
                for (final (input, stat) in files)
                  [
                    input.absolute.path,
                    stat.size,
                    stat.modified.microsecondsSinceEpoch,
                    stat.changed.microsecondsSinceEpoch,
                  ],
                for (final chapter in chapters)
                  [
                    chapter.title,
                    chapter.startByte,
                    chapter.endByte,
                    chapter.isVolume,
                  ],
              ]),
            ),
          )
          .toString();
      final identity = LocalWordCountIdentity._(
        canPersist ? scope : null,
        files,
      );
      return await identity.isCurrent() ? identity : null;
    } on FileSystemException {
      return null;
    }
  }

  static String encodeCachedCount(int count, {String scope = ''}) =>
      'visible-v2|$scope|$count';

  /// 拒绝旧原文计数、规则身份不符及无效值，不迁移或清理真实数据库。
  static int? decodeCachedCount(String? value, {String scope = ''}) {
    final prefix = 'visible-v2|$scope|';
    if (value == null || !value.startsWith(prefix)) return null;
    final count = int.tryParse(value.substring(prefix.length));
    return count != null && count > 0 ? count : null;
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
    invalidate();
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
    bool isEpub = false,
    String? cacheScope = '',
    Future<bool> Function()? isContentCurrent,
  }) async {
    cancelPreload();
    if (chapters.isEmpty || cacheDao == null) return;
    if (_hasCacheScope && _cacheScope != cacheScope) _counts.clear();
    _cacheScope = cacheScope;
    _hasCacheScope = true;
    _cancelled = false;
    _canceller = Completer<void>();
    final owner = _canceller!;
    final cancelFuture = owner.future;
    bool isActive() => !_cancelled && identical(_canceller, owner);
    Future<bool> canUseContent() async {
      if (!isActive()) return false;
      final current = await isContentCurrent?.call() ?? true;
      if (!isActive()) return false;
      if (!current) {
        _counts.clear();
        cancelPreload();
        onUpdated();
      }
      return current;
    }

    final totalChapters = chapters.length;
    const batchSize = 20;
    const batchDelay = Duration(milliseconds: 50);
    final startTime = DateTime.now().millisecondsSinceEpoch;

    LogHelper.info('[字数预加载] 开始: 总章节=$totalChapters');

    final cached = await _loadCached(
      bookUrl: bookUrl,
      cacheDao: cacheDao,
      chapters: chapters,
      scope: cacheScope,
      canUseContent: canUseContent,
    );
    final cachedCount = cached.length;
    if (cachedCount > 0) {
      LogHelper.debug('[字数预加载] 从缓存加载了 $cachedCount 章');
    }

    if (!isActive()) return;
    onUpdated();

    int loadedCount = 0;
    const showCount = 3; // 首尾各显示 3 条
    bool middleLogged = false;
    final totalUncached = totalChapters - cached.length;
    final enableCompression = totalUncached > showCount * 2; // 超过 6 条才压缩
    for (int start = 0; start < totalChapters; start += batchSize) {
      if (!isActive()) return;

      final end = (start + batchSize).clamp(0, totalChapters);
      bool hasNewData = false;

      for (int i = start; i < end; i++) {
        if (cached.contains(i)) continue; // 完整正文已持久化，跳过
        if (chapters[i].isVolume) continue; // 跳过卷标题
        if (!isActive()) return;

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

          if (!isActive() || content == null || !await canUseContent()) return;

          final wordCount = countWords(content, isEpub: isEpub);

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

            if (cacheScope != null) {
              await cacheDao.saveCache(
                'wordcount_${bookUrl}_$i',
                encodeCachedCount(wordCount, scope: cacheScope),
                0,
                bookUrl: bookUrl,
                kind: 'wordcount',
              );
              if (!await canUseContent()) return;
            }
          }
        } catch (e) {
          // 不设置字数，保持未加载状态，下次打开时会重试
        }
      }

      if (hasNewData && end % 100 == 0) {
        LogHelper.debug('[字数预加载] 进度: $end/$totalChapters');
      }

      if (hasNewData && isActive()) onUpdated();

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
  Future<Set<int>> _loadCached({
    required String bookUrl,
    required CacheDao cacheDao,
    required List<ChapterInfo> chapters,
    required String? scope,
    required Future<bool> Function() canUseContent,
  }) async {
    final loaded = <int>{};
    try {
      if (!await canUseContent() || scope == null) return loaded;
      final prefix = 'wordcount_${bookUrl}_';
      final allCaches = await cacheDao.getAllCaches();
      if (!await canUseContent()) return loaded;
      for (final cache in allCaches) {
        if (!cache.key.startsWith(prefix)) continue;
        final index = int.tryParse(cache.key.substring(prefix.length));
        final wordCount = decodeCachedCount(cache.value, scope: scope);
        if (index != null &&
            index >= 0 &&
            index < chapters.length &&
            !chapters[index].isVolume &&
            wordCount != null) {
          _counts.putIfAbsent(index, () => wordCount);
          loaded.add(index);
        }
      }
    } catch (e) {
      LogHelper.error('[字数预加载] 读取缓存失败', error: e);
    }
    return loaded;
  }

  static final RegExp _htmlTagRegExp = RegExp(r'<[^>]*>');
  static final RegExp _whitespaceRegExp = RegExp(r'\s+');

  /// EPUB 按实际可见文字计数；其他正文沿用去 HTML 标签、空白的合同。
  ///
  /// 和阅读会话的「中文字数」不是一个口径：这里数的是所有非空白字符，
  /// 拉丁字母、数字都算，用于目录里显示章节长度。
  static int countWords(String content, {bool isEpub = false}) {
    if (content.isEmpty) return 0;
    if (isEpub) {
      // 复用分页/搜索对合法样式与图片的解析；这里只移除定位占位符，
      // 不改正文、搜索文本或 UTF-16 坐标。TXT 的同名字面保持原样。
      content = displayTextForSearch(content)
          .split('\n')
          .map((line) => EpubParagraphMarker.tryParse(line)?.text ?? line)
          .join('\n')
          .replaceAll('\u2060', '');
      // EPUB 文本已由解析器解码；未知尖括号是可见字面，不能再当 HTML 删掉。
      return content.replaceAll(_whitespaceRegExp, '').length;
    }
    final plainText = content.replaceAll(_htmlTagRegExp, '');
    return plainText.replaceAll(_whitespaceRegExp, '').length;
  }
}
