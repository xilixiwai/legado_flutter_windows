import 'dart:async';
import '../theme/optical_business.dart';
import '../theme/app_theme.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/bookmark.dart';
import '../../data/dao/cache_dao.dart';
import '../../config/app_constants.dart';
import '../../model/local_book/local_book_reader_service.dart';
import '../../model/text_search_service.dart';
import '../../utils/logger.dart';
import '../../utils/text_sanitizer.dart';

class ReaderDrawer extends StatefulWidget {
  final List<dynamic> chapters;
  final bool isScanningChapters;
  final int currentChapterIndex;
  final List<Bookmark> bookmarks;
  final Book? book;
  final CacheDao? cacheDao;
  final Map<int, int> chapterWordCounts;
  final VoidCallback onClose;
  final void Function(int index) onChapterTap;
  final void Function(Bookmark bookmark) onBookmarkTap;
  final void Function(int id) onBookmarkDelete;
  final Future<void> Function(
    String keyword,
    Function(List<SearchHit> batch) onBatch,
    VoidCallback onDone,
    bool Function() isCancelled,
  )?
  onSearchIncremental;
  final void Function(SearchHit hit, String keyword)? onSearchHitTap;
  final int initialTab;
  final String initialSearchKeyword;

  /// 持久化的搜索结果（跨 drawer 重建保留）
  final List<SearchHit> initialSearchResults;
  final bool initialSearchDone;

  /// 搜索结果变化时回调（用于父级保存状态）
  final void Function(List<SearchHit> results, bool isDone, String keyword)?
  onSearchResultsChanged;

  const ReaderDrawer({
    super.key,
    required this.chapters,
    this.isScanningChapters = false,
    required this.currentChapterIndex,
    required this.bookmarks,
    this.book,
    this.cacheDao,
    this.chapterWordCounts = const {},
    required this.onClose,
    required this.onChapterTap,
    required this.onBookmarkTap,
    required this.onBookmarkDelete,
    this.onSearchIncremental,
    this.onSearchHitTap,
    this.initialTab = 0,
    this.initialSearchKeyword = '',
    this.initialSearchResults = const [],
    this.initialSearchDone = true,
    this.onSearchResultsChanged,
  });

  @override
  State<ReaderDrawer> createState() => _ReaderDrawerState();
}

class _ReaderDrawerState extends State<ReaderDrawer>
    with SingleTickerProviderStateMixin {
  /// 章节列表项固定高度（用于滚动定位计算）
  static const double _chapterTileHeight = ListItemHeight.chapter;

  /// 搜索结果列表项固定高度
  static const double _searchResultTileHeight = ListItemHeight.searchResult;

  /// 日志去重：记录上次输出时间
  static final Map<String, int> _lastLogTime = {};

  /// 输出日志（带去重，避免短时间内重复输出）
  static void _logOnce(String key, String message, {int intervalMs = 2000}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_lastLogTime.containsKey(key) &&
        now - _lastLogTime[key]! < intervalMs) {
      return;
    }
    _lastLogTime[key] = now;
    LogHelper.debug(message);
  }

  late TabController _tabController;
  final _searchController = TextEditingController();
  final _searchScrollController = ScrollController();
  final _chapterScrollController = ScrollController();
  final List<SearchHit> _searchResults = [];
  bool _isSearching = false;
  bool _searchCancelled = false;
  int _searchHitIndex = -1;
  String _lastSearchKeyword = '';
  int _searchGeneration = 0;
  Timer? _searchThrottle;
  final List<SearchHit> _pendingBatch = [];

  /// 缓存状态：true=已缓存，false=未缓存
  final Map<int, bool> _cacheStatus = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );

    // 批量查询缓存状态
    _batchCheckCacheStatus();

    // 恢复持久化的搜索结果
    if (widget.initialSearchResults.isNotEmpty) {
      _searchResults.addAll(widget.initialSearchResults);
      _isSearching = !widget.initialSearchDone;
      _lastSearchKeyword = widget.initialSearchKeyword;
      if (widget.initialSearchKeyword.isNotEmpty) {
        _searchController.text = widget.initialSearchKeyword;
      }
      if (_searchResults.isNotEmpty) {
        _searchHitIndex = 0;
      }
    }

    // 仅在有新关键词且无已有结果时触发搜索
    if (widget.initialSearchKeyword.isNotEmpty && _searchResults.isEmpty) {
      _searchController.text = widget.initialSearchKeyword;
      WidgetsBinding.instance.addPostFrameCallback((_) => _doSearch());
    }

    // 自动滚动到当前章节
    _scrollToCurrentChapter();
  }

  void _scrollToCurrentChapter() {
    final index = widget.currentChapterIndex;
    _logOnce(
      'scroll_start',
      '[目录滚动] _scrollToCurrentChapter: index=$index, chapters=${widget.chapters.length}',
    );
    if (index < 0 || index >= widget.chapters.length) {
      _logOnce('scroll_invalid', '[目录滚动] 跳过: index=$index 无效');
      return;
    }

    _doScrollToChapter(index, retryCount: 0);
  }

  /// 公开方法：滚动到当前章节（供父级调用）
  void scrollToCurrentChapter() {
    _scrollToCurrentChapter();
  }

  /// 执行滚动到指定章节（带重试机制，确保 ListView 已完成布局）
  void _doScrollToChapter(int index, {int retryCount = 0}) {
    // 首次用 Future.delayed 等待布局完成，后续用 addPostFrameCallback 重试
    final delay = retryCount == 0
        ? const Duration(milliseconds: 100)
        : Duration.zero;
    Future.delayed(delay, () {
      if (!mounted) return;

      if (!_chapterScrollController.hasClients) {
        // ListView 尚未完成布局，最多重试 5 次
        if (retryCount < 5) {
          _logOnce(
            'scroll_retry_$retryCount',
            '[目录滚动] ScrollController 未就绪，重试 ${retryCount + 1}/5',
          );
          _doScrollToChapter(index, retryCount: retryCount + 1);
        } else {
          _logOnce('scroll_give_up', '[目录滚动] ScrollController 始终未就绪，放弃滚动');
        }
        return;
      }

      final itemOffset = index * _chapterTileHeight;
      final viewportHeight =
          _chapterScrollController.position.viewportDimension;
      final maxScroll = _chapterScrollController.position.maxScrollExtent;
      final currentOffset = _chapterScrollController.offset;

      // 只有当章节不在可视区域内时才滚动
      final isVisible =
          itemOffset >= currentOffset &&
          itemOffset <= currentOffset + viewportHeight - _chapterTileHeight;
      if (!isVisible) {
        final targetOffset = (itemOffset - viewportHeight / 3).clamp(
          0.0,
          maxScroll,
        );
        _logOnce('scroll_target', '[目录滚动] 滚动到 targetOffset=$targetOffset');
        _chapterScrollController.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      } else {
        _logOnce('scroll_visible', '[目录滚动] 章节已在可视区域内，跳过滚动');
      }
    });
  }

  @override
  void didUpdateWidget(ReaderDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 章节列表加载完成或当前章节变化时，重新滚动
    if (widget.chapters.length != oldWidget.chapters.length ||
        widget.currentChapterIndex != oldWidget.currentChapterIndex) {
      _logOnce(
        'scroll_update',
        '[目录滚动] didUpdateWidget: chapters ${oldWidget.chapters.length} -> ${widget.chapters.length}, index ${oldWidget.currentChapterIndex} -> ${widget.currentChapterIndex}',
      );
      _scrollToCurrentChapter();
    }
  }

  @override
  void dispose() {
    _searchThrottle?.cancel();
    _searchController.dispose();
    _searchScrollController.dispose();
    _chapterScrollController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _doSearch() {
    final keyword = _searchController.text.trim();
    if (keyword.isEmpty || widget.onSearchIncremental == null) return;

    // 如果正在搜索且关键词相同，不重复搜索
    if (_isSearching && keyword == _lastSearchKeyword) return;

    _searchCancelled = false;
    final generation = ++_searchGeneration;
    _lastSearchKeyword = keyword;
    _searchThrottle?.cancel();
    _pendingBatch.clear();
    setState(() {
      _searchResults.clear();
      _isSearching = true;
      _searchHitIndex = -1;
    });

    widget.onSearchIncremental!(
      keyword,
      (batch) {
        if (!mounted || _searchCancelled || generation != _searchGeneration) {
          return;
        }
        // 节流：累积批次，每 100ms 刷新一次 UI
        _pendingBatch.addAll(batch);
        _searchThrottle ??= Timer(const Duration(milliseconds: 100), () {
          if (!mounted || _searchCancelled || generation != _searchGeneration) {
            _searchThrottle = null;
            return;
          }
          final pending = List<SearchHit>.from(_pendingBatch);
          _pendingBatch.clear();
          _searchThrottle = null;
          setState(() {
            _searchResults.addAll(pending);
          });
          // 通知父级保存状态
          widget.onSearchResultsChanged?.call(_searchResults, false, keyword);
        });
      },
      // onDone
      () {
        if (!mounted || generation != _searchGeneration) return;
        // 刷新剩余待处理结果
        if (_pendingBatch.isNotEmpty) {
          final pending = List<SearchHit>.from(_pendingBatch);
          _pendingBatch.clear();
          _searchResults.addAll(pending);
        }
        _searchThrottle?.cancel();
        _searchThrottle = null;
        Logger.info('搜索完成: ${_searchResults.length} 个结果', tag: 'Search');
        if (_searchResults.isNotEmpty) {
          final kw = _searchController.text.toLowerCase();
          final matchCount = _searchResults
              .where((h) => h.contextPreview.toLowerCase().contains(kw))
              .length;
          Logger.info(
            'snippet验证: 含关键词=$matchCount/${_searchResults.length}',
            tag: 'Search',
          );
          final first = _searchResults.first;
          Logger.info(
            '首个结果: ch${first.chapterIndex} "${first.chapterTitle}" snippet="${first.contextPreview.substring(0, first.contextPreview.length.clamp(0, 80))}"',
            tag: 'Search',
          );
        }
        setState(() => _isSearching = false);
        // 通知父级保存最终状态
        widget.onSearchResultsChanged?.call(
          _searchResults,
          true,
          _searchController.text,
        );
      },
      () => _searchCancelled || generation != _searchGeneration,
    );
  }

  void _cancelSearch() {
    _searchCancelled = true;
    _searchGeneration++;
    _searchThrottle?.cancel();
    _searchThrottle = null;
    _pendingBatch.clear();
    Logger.info('搜索已取消: ${_searchResults.length} 个结果', tag: 'Search');
    setState(() => _isSearching = false);
  }

  void _scrollToCurrentHit() {
    if (_searchHitIndex < 0 || !_searchScrollController.hasClients) return;
    final target = (_searchHitIndex * _searchResultTileHeight).clamp(
      0.0,
      _searchScrollController.position.maxScrollExtent,
    );
    // 如果已在可见区域则不滚动
    final viewport = _searchScrollController.position.viewportDimension;
    final offset = _searchScrollController.offset;
    if (target >= offset &&
        target <= offset + viewport - _searchResultTileHeight) {
      return;
    }

    _searchScrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) => OpticalBusinessPage(
    backdrop: true,
    child: Builder(
      builder: (_) => OpticalBusinessPanel(child: _buildSurface()),
    ),
  );

  LiquidStudyColors? get _optical =>
      Theme.of(context).extension<LiquidStudyColors>();

  Widget _buildSurface() {
    return Material(
      color: _optical == null ? Colors.white : Colors.transparent,
      // The optical panel already casts its own shadow. A transparent Material
      // shadow would show through the glass as an opaque grey interior.
      elevation: _optical == null ? 16 : 0,
      child: Column(
        children: [
          // Tab 栏
          Container(
            color: _optical?.information ?? Colors.grey[100],
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: widget.onClose,
                ),
                Expanded(
                  child: TabBar(
                    controller: _tabController,
                    labelColor: _optical?.accent ?? Colors.blue,
                    unselectedLabelColor: _optical?.muted ?? Colors.grey[600],
                    indicatorColor: _optical?.accent ?? Colors.blue,
                    indicatorSize: TabBarIndicatorSize.label,
                    labelStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                    unselectedLabelStyle: const TextStyle(fontSize: 13),
                    tabs: const [
                      Tab(text: '目录'),
                      Tab(text: '书签'),
                      Tab(text: '搜索'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Tab 内容
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildChapterSummary(),
                    Expanded(child: _buildChapterList()),
                  ],
                ),
                _buildBookmarkList(),
                _buildSearchTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const _chapterNormalStyle = TextStyle(
    fontSize: 13,
    color: Colors.black87,
  );
  static const _chapterCurrentStyle = TextStyle(
    fontSize: 13,
    color: Colors.blue,
    fontWeight: FontWeight.bold,
  );
  static const _wordCountStyle = TextStyle(fontSize: 11, color: Colors.grey);

  Widget _buildChapterSummary() {
    final chapters = widget.chapters;
    final String summary;
    if (widget.isScanningChapters) {
      summary = '正在扫描 · 当前 ${chapters.length} 项';
    } else if (chapters.isEmpty) {
      summary = '章节目录 · 暂无章节';
    } else if (chapters.every(
      (chapter) => chapter is ChapterInfo && chapter.isFallback,
    )) {
      summary = '临时目录 · 共 ${chapters.length} 段';
    } else {
      final volumeCount = chapters
          .where((chapter) => chapter.isVolume == true)
          .length;
      summary = volumeCount == 0
          ? '章节目录 · 共 ${chapters.length} 项'
          : '章节目录 · 共 ${chapters.length} 项（$volumeCount 卷）';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Tooltip(
        message: '按当前目录条目统计，包含卷标题和拆分续段，不等同于原书章节数。',
        child: Text(
          summary,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: _optical?.muted ?? Colors.grey[600],
          ),
        ),
      ),
    );
  }

  /// 检查章节是否已缓存
  Future<bool> _isChapterCached(dynamic chapter) async {
    if (widget.book == null || widget.cacheDao == null) {
      return true;
    }
    // 本地书籍默认已缓存
    if (widget.book!.origin == AppConstants.localOrigin ||
        widget.book!.origin == AppConstants.localBookOrigin) {
      return true;
    }
    // 在线书籍检查缓存（使用与 BookContentService 相同的 key 生成逻辑）
    final hash = md5
        .convert(utf8.encode('${widget.book!.bookUrl}|${chapter.url}'))
        .toString()
        .substring(0, 12);
    final cacheKey = 'content_$hash';
    final cached = await widget.cacheDao!.getCacheValue(cacheKey);
    return cached != null;
  }

  /// 批量查询所有章节的缓存状态
  Future<void> _batchCheckCacheStatus() async {
    if (widget.book == null || widget.cacheDao == null) return;
    // 本地书籍默认全部已缓存
    if (widget.book!.origin == AppConstants.localOrigin ||
        widget.book!.origin == AppConstants.localBookOrigin) {
      for (int i = 0; i < widget.chapters.length; i++) {
        _cacheStatus[i] = true;
      }
      return;
    }

    // 在线书籍：批量查询
    for (int i = 0; i < widget.chapters.length; i++) {
      final chapter = widget.chapters[i];
      _cacheStatus[i] = await _isChapterCached(chapter);
    }
    if (mounted) setState(() {});
  }

  /// 获取章节字数
  String _getWordCount(dynamic chapter, int index) {
    // 优先从缓存中获取
    final cachedCount = widget.chapterWordCounts[index];
    if (cachedCount != null && cachedCount > 0) {
      return '$cachedCount';
    }
    // 否则从 chapter 对象获取
    if (chapter is BookChapter &&
        chapter.wordCount != null &&
        chapter.wordCount!.isNotEmpty) {
      return chapter.wordCount!;
    }
    return '';
  }

  Widget _buildChapterList() {
    if (widget.chapters.isEmpty) {
      return Center(
        child: Text(
          '暂无章节',
          style: TextStyle(color: _optical?.muted ?? Colors.grey),
        ),
      );
    }
    return Stack(
      children: [
        ListView.builder(
          controller: _chapterScrollController,
          itemCount: widget.chapters.length,
          itemExtent: _chapterTileHeight,
          itemBuilder: (context, index) {
            final chapter = widget.chapters[index];
            final isCurrent = index == widget.currentChapterIndex;
            final isVolume = chapter.isVolume == true;
            final wordCount = _getWordCount(chapter, index);

            // 卷标题：加粗，无缩进，不同背景
            if (isVolume) {
              return Container(
                color: _optical?.information ?? Colors.grey[100],
                child: Material(
                  color: Colors.transparent,
                  child: ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    title: Text(
                      TextSanitizer.displayText(chapter.title),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: _optical?.ink ?? Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () {
                      // 点击卷标题：跳到该卷下第一章
                      widget.onChapterTap(index);
                      widget.onClose();
                    },
                  ),
                ),
              );
            }

            // 章标题：缩进
            final isCached = _cacheStatus[index] ?? true;
            return ListTile(
              dense: true,
              contentPadding: const EdgeInsets.only(left: 32, right: 16),
              selected: isCurrent,
              selectedTileColor: _optical?.selected ?? Colors.blue[50],
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    TextSanitizer.displayText(chapter.title),
                    style: isCurrent
                        ? _chapterCurrentStyle.copyWith(color: _optical?.accent)
                        : _chapterNormalStyle.copyWith(color: _optical?.ink),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (wordCount.isNotEmpty)
                    Text(
                      '字数：$wordCount',
                      style: _wordCountStyle.copyWith(color: _optical?.muted),
                    ),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isCached)
                    Icon(
                      Icons.cloud_outlined,
                      size: 16,
                      color: _optical?.muted ?? Colors.grey,
                    ),
                  if (isCurrent)
                    Icon(
                      Icons.check_circle,
                      size: 16,
                      color: _optical?.accent ?? Colors.blue,
                    ),
                ],
              ),
              onTap: () {
                widget.onChapterTap(index);
                widget.onClose();
              },
            );
          },
        ),
        // 回到当前章节的浮动按钮
        Positioned(
          bottom: 16,
          right: 16,
          child: FloatingActionButton.small(
            heroTag: 'reader_drawer_fab',
            onPressed: () {
              LogHelper.debug('[目录滚动] 用户点击「回到当前章节」按钮');
              _scrollToCurrentChapter();
            },
            tooltip: '回到当前章节',
            child: const Icon(Icons.my_location, size: 18),
          ),
        ),
      ],
    );
  }

  Widget _buildBookmarkList() {
    if (widget.bookmarks.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bookmark_border, size: 48, color: Colors.grey),
            SizedBox(height: 8),
            Text('暂无书签', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }
    return ListView.builder(
      itemCount: widget.bookmarks.length,
      itemExtent: _chapterTileHeight,
      itemBuilder: (context, index) {
        final bookmark = widget.bookmarks[index];
        return ListTile(
          dense: true,
          leading: const Icon(Icons.bookmark, color: Colors.amber, size: 20),
          title: Text(
            TextSanitizer.displayText(bookmark.chapterName),
            style: const TextStyle(fontSize: 13),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: TextSanitizer.hasDisplayText(bookmark.content)
              ? Text(
                  TextSanitizer.displayText(bookmark.content),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                )
              : null,
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline, size: 18),
            onPressed: () => widget.onBookmarkDelete(bookmark.id),
          ),
          onTap: () {
            widget.onBookmarkTap(bookmark);
            widget.onClose();
          },
        );
      },
    );
  }

  Widget _buildSearchTab() {
    return Column(
      children: [
        // 搜索输入框
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: '输入关键词搜索...',
                    hintStyle: TextStyle(
                      color: _optical?.muted ?? Colors.grey[400],
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(
                        color: _optical?.track ?? Colors.grey[300]!,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(
                        color: _optical?.accent ?? Colors.blue,
                      ),
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              _cancelSearch();
                              setState(() {
                                _searchResults.clear();
                                _searchHitIndex = -1;
                              });
                            },
                          )
                        : null,
                  ),
                  onSubmitted: (_) => _doSearch(),
                  onChanged: (value) {
                    final keyword = value.trim();
                    if (keyword != _lastSearchKeyword &&
                        (_isSearching || _searchResults.isNotEmpty)) {
                      _cancelSearch();
                      setState(() {
                        _searchResults.clear();
                        _searchHitIndex = -1;
                      });
                    } else {
                      setState(() {});
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _isSearching ? _cancelSearch : _doSearch,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                child: Text(
                  _isSearching ? '停止' : '搜索',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        // 搜索状态栏
        if (_searchResults.isNotEmpty || _isSearching)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Text(
                  _isSearching
                      ? '正在搜索... 已找到 ${_searchResults.length} 个'
                      : '共 ${_searchResults.length} 个结果',
                  style: TextStyle(
                    fontSize: 11,
                    color: _optical?.muted ?? Colors.grey[500],
                  ),
                ),
                if (_isSearching) ...[
                  const SizedBox(width: 8),
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 1.5),
                  ),
                ],
              ],
            ),
          ),
        // 结果列表
        Expanded(
          child: _searchResults.isEmpty
              ? Center(
                  child: Text(
                    _isSearching ? '正在搜索...' : '输入关键词搜索全文',
                    style: TextStyle(
                      color: _optical?.muted ?? Colors.grey[400],
                      fontSize: 13,
                    ),
                  ),
                )
              : Material(
                  type: MaterialType.transparency,
                  child: ListView.builder(
                    controller: _searchScrollController,
                    itemCount: _searchResults.length,
                    itemExtent: _searchResultTileHeight,
                    addAutomaticKeepAlives: false,
                    addRepaintBoundaries: true,
                    itemBuilder: (context, index) {
                      final hit = _searchResults[index];
                      final isCurrent = index == _searchHitIndex;
                      final keyword = _searchController.text;
                      final safeKeyword = TextSanitizer.displayText(keyword);
                      final safePreview = TextSanitizer.displayText(
                        hit.contextPreview,
                      );
                      // 诊断：首个结果渲染时验证数据
                      if (index == 0) {
                        final contains = safePreview.toLowerCase().contains(
                          safeKeyword.toLowerCase(),
                        );
                        Logger.info(
                          '[SearchItemUI] ch${hit.chapterIndex} contains=$contains preview="${safePreview.substring(0, safePreview.length.clamp(0, 60))}"',
                          tag: 'Search',
                        );
                      }

                      return _SearchResultTile(
                        key: ValueKey('${hit.chapterIndex}_${hit.startOffset}'),
                        hit: hit,
                        index: index,
                        isCurrent: isCurrent,
                        keyword: keyword,
                        onTap: () {
                          Logger.info(
                            '[SearchItemClick] index=$index ch${hit.chapterIndex} hash=${hit.hashCode} preview="${safePreview.substring(0, safePreview.length.clamp(0, 60))}"',
                            tag: 'Search',
                          );
                          setState(() => _searchHitIndex = index);
                          widget.onSearchHitTap?.call(
                            hit,
                            _searchController.text,
                          );
                          _scrollToCurrentHit();
                        },
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

/// 搜索结果列表项（独立 StatelessWidget，避免父级 setState 导致全部重建）
class _SearchResultTile extends StatelessWidget {
  final SearchHit hit;
  final int index;
  final bool isCurrent;
  final String keyword;
  final VoidCallback onTap;

  const _SearchResultTile({
    super.key,
    required this.hit,
    required this.index,
    required this.isCurrent,
    required this.keyword,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final preview = _effectivePreview();
    final colors = OpticalBusiness.active(context)
        ? LiquidStudyColors.of(context)
        : null;
    return Material(
      color: isCurrent
          ? (colors?.selected ?? Colors.blue[50])
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: isCurrent
                    ? (colors?.accent ?? Colors.blue)
                    : (colors?.information ?? Colors.grey[300]),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    fontSize: 9,
                    color: isCurrent
                        ? (colors?.onAccent ?? Colors.white)
                        : (colors?.muted ?? Colors.grey[600]),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      TextSanitizer.displayText(hit.chapterTitle),
                      style: TextStyle(
                        fontSize: 11,
                        color: colors?.muted ?? Colors.grey[500],
                        height: 1.1,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    _buildPreview(context, preview, keyword),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 诊断：记录前3次 _buildPreview 调用
  String _effectivePreview() {
    final safeKeyword = TextSanitizer.displayText(keyword);
    final preview = TextSanitizer.displayText(hit.contextPreview);
    final title = TextSanitizer.displayText(hit.chapterTitle);
    if (safeKeyword.isEmpty) return preview;

    final lowerKeyword = safeKeyword.toLowerCase();
    if (preview.toLowerCase().contains(lowerKeyword)) {
      return preview;
    }

    if (title.toLowerCase().contains(lowerKeyword)) {
      return '$title\n$preview';
    }

    Logger.warning(
      '[SearchPreview] keyword="$keyword" not found in preview/title: ch${hit.chapterIndex}',
      tag: 'Search',
    );
    return preview;
  }

  Widget _buildPreview(BuildContext context, String preview, String keyword) {
    final colors = OpticalBusiness.active(context)
        ? LiquidStudyColors.of(context)
        : null;
    final safeContext = TextSanitizer.displayText(preview);
    final safeKeyword = TextSanitizer.displayText(keyword);

    if (safeKeyword.isEmpty) {
      return Text(
        safeContext,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12, height: 1.15),
      );
    }
    final spans = <TextSpan>[];
    final lower = safeContext.toLowerCase();
    final lowerKey = safeKeyword.toLowerCase();
    var lastEnd = 0;
    var start = 0;
    while (true) {
      final idx = lower.indexOf(lowerKey, start);
      if (idx == -1) break;
      if (idx > lastEnd) {
        spans.add(TextSpan(text: safeContext.substring(lastEnd, idx)));
      }
      spans.add(
        TextSpan(
          text: safeContext.substring(idx, idx + safeKeyword.length),
          style: TextStyle(
            color: colors?.accent ?? Colors.red,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
      lastEnd = idx + safeKeyword.length;
      start = lastEnd;
    }
    if (lastEnd < safeContext.length) {
      spans.add(TextSpan(text: safeContext.substring(lastEnd)));
    }

    return RichText(
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: TextStyle(
          fontSize: 12,
          color: colors?.ink ?? Colors.black87,
          height: 1.15,
        ),
        children: spans.isEmpty ? [TextSpan(text: safeContext)] : spans,
      ),
    );
  }
}
