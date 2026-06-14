import 'dart:async';
import 'package:flutter/material.dart';
import '../../data/entities/bookmark.dart';
import '../../model/local_book/local_book_reader_service.dart';
import '../../model/text_search_service.dart';

class ReaderDrawer extends StatefulWidget {
  final List<dynamic> chapters;
  final int currentChapterIndex;
  final List<Bookmark> bookmarks;
  final VoidCallback onClose;
  final void Function(int index) onChapterTap;
  final void Function(Bookmark bookmark) onBookmarkTap;
  final void Function(int id) onBookmarkDelete;
  final Future<void> Function(String keyword, Function(List<SearchHit> batch) onBatch, VoidCallback onDone, bool Function() isCancelled)? onSearchIncremental;
  final void Function(SearchHit hit, String keyword)? onSearchHitTap;
  final int initialTab;
  final String initialSearchKeyword;
  /// 持久化的搜索结果（跨 drawer 重建保留）
  final List<SearchHit> initialSearchResults;
  final bool initialSearchDone;
  /// 搜索结果变化时回调（用于父级保存状态）
  final void Function(List<SearchHit> results, bool isDone, String keyword)? onSearchResultsChanged;

  const ReaderDrawer({
    super.key,
    required this.chapters,
    required this.currentChapterIndex,
    required this.bookmarks,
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

class _ReaderDrawerState extends State<ReaderDrawer> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _searchController = TextEditingController();
  final _searchScrollController = ScrollController();
  final _chapterScrollController = ScrollController();
  final List<SearchHit> _searchResults = [];
  bool _isSearching = false;
  bool _searchCancelled = false;
  int _searchHitIndex = -1;
  String _lastSearchKeyword = '';
  Timer? _searchThrottle;
  final List<SearchHit> _pendingBatch = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this, initialIndex: widget.initialTab.clamp(0, 2));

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      print('[目录滚动] postFrameCallback 触发, currentChapterIndex=${widget.currentChapterIndex}, chapters=${widget.chapters.length}');
      _scrollToCurrentChapter();
    });
  }

  void _scrollToCurrentChapter() {
    final index = widget.currentChapterIndex;
    final hasClients = _chapterScrollController.hasClients;
    print('[目录滚动] _scrollToCurrentChapter: index=$index, hasClients=$hasClients, chapters=${widget.chapters.length}');
    if (index >= 0 && index < widget.chapters.length && hasClients) {
      final itemOffset = index * 44.0; // itemExtent = 44
      final viewportHeight = _chapterScrollController.position.viewportDimension;
      final maxScroll = _chapterScrollController.position.maxScrollExtent;
      final targetOffset = (itemOffset - viewportHeight / 2 + 22).clamp(0.0, maxScroll);
      print('[目录滚动] 计算偏移: itemOffset=$itemOffset, viewportHeight=$viewportHeight, maxScroll=$maxScroll, targetOffset=$targetOffset');
      _chapterScrollController.jumpTo(targetOffset);
      print('[目录滚动] jumpTo 完成');
    } else {
      print('[目录滚动] 跳过: index=$index 无效或无 clients');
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
        if (!mounted || _searchCancelled) return;
        // 节流：累积批次，每 100ms 刷新一次 UI
        _pendingBatch.addAll(batch);
        _searchThrottle ??= Timer(const Duration(milliseconds: 100), () {
          if (!mounted || _searchCancelled) { _searchThrottle = null; return; }
          final pending = List<SearchHit>.from(_pendingBatch);
          _pendingBatch.clear();
          _searchThrottle = null;
          setState(() {
            _searchResults.addAll(pending);
            if (_searchHitIndex < 0 && _searchResults.isNotEmpty) {
              _searchHitIndex = 0;
              widget.onSearchHitTap?.call(_searchResults[0], keyword);
              WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrentHit());
            }
          });
          // 通知父级保存状态
          widget.onSearchResultsChanged?.call(_searchResults, false, keyword);
        });
      },
      // onDone
      () {
        if (!mounted) return;
        // 刷新剩余待处理结果
        if (_pendingBatch.isNotEmpty) {
          final pending = List<SearchHit>.from(_pendingBatch);
          _pendingBatch.clear();
          _searchResults.addAll(pending);
        }
        _searchThrottle?.cancel();
        _searchThrottle = null;
        setState(() => _isSearching = false);
        // 通知父级保存最终状态
        widget.onSearchResultsChanged?.call(_searchResults, true, _searchController.text);
      },
      () => _searchCancelled,
    );
  }

  void _cancelSearch() {
    _searchCancelled = true;
    _searchThrottle?.cancel();
    _searchThrottle = null;
    _pendingBatch.clear();
    setState(() => _isSearching = false);
  }

  void _scrollToCurrentHit() {
    if (_searchHitIndex < 0 || !_searchScrollController.hasClients) return;
    final target = (_searchHitIndex * 64.0).clamp(
      0.0,
      _searchScrollController.position.maxScrollExtent,
    );
    // 如果已在可见区域则不滚动
    final viewport = _searchScrollController.position.viewportDimension;
    final offset = _searchScrollController.offset;
    if (target >= offset && target <= offset + viewport - 64) return;

    _searchScrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 16,
      child: Column(
        children: [
          // Tab 栏
          Container(
            color: Colors.grey[100],
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: widget.onClose,
                ),
                Expanded(
                  child: TabBar(
                    controller: _tabController,
                    labelColor: Colors.blue,
                    unselectedLabelColor: Colors.grey[600],
                    indicatorColor: Colors.blue,
                    indicatorSize: TabBarIndicatorSize.label,
                    labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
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
                _buildChapterList(),
                _buildBookmarkList(),
                _buildSearchTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const _chapterNormalStyle = TextStyle(fontSize: 13, color: Colors.black87);
  static const _chapterCurrentStyle = TextStyle(fontSize: 13, color: Colors.blue, fontWeight: FontWeight.bold);

  Widget _buildChapterList() {
    if (widget.chapters.isEmpty) {
      return const Center(child: Text('暂无章节', style: TextStyle(color: Colors.grey)));
    }
    return Stack(
      children: [
        ListView.builder(
          controller: _chapterScrollController,
          itemCount: widget.chapters.length,
          itemExtent: 44.0,
          itemBuilder: (context, index) {
            final chapter = widget.chapters[index];
            final isCurrent = index == widget.currentChapterIndex;
            return ListTile(
              dense: true,
              selected: isCurrent,
              selectedTileColor: Colors.blue[50],
              title: Text(
                chapter.title,
                style: isCurrent ? _chapterCurrentStyle : _chapterNormalStyle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: isCurrent
                  ? const Icon(Icons.check_circle, size: 16, color: Colors.blue)
                  : null,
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
            onPressed: () {
              print('[目录滚动] 用户点击「回到当前章节」按钮');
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
      itemExtent: 56.0,
      itemBuilder: (context, index) {
        final bookmark = widget.bookmarks[index];
        return ListTile(
          dense: true,
          leading: const Icon(Icons.bookmark, color: Colors.amber, size: 20),
          title: Text(
            bookmark.chapterName,
            style: const TextStyle(fontSize: 13),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: bookmark.content != null && bookmark.content!.isNotEmpty
              ? Text(bookmark.content!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11))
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
                    hintStyle: TextStyle(color: Colors.grey[400]),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Colors.blue),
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
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _isSearching ? _cancelSearch : _doSearch,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                child: Text(_isSearching ? '停止' : '搜索', style: const TextStyle(fontSize: 13)),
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
                  _isSearching ? '正在搜索... 已找到 ${_searchResults.length} 个' : '共 ${_searchResults.length} 个结果',
                  style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                ),
                if (_isSearching) ...[
                  const SizedBox(width: 8),
                  const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.5)),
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
                    style: TextStyle(color: Colors.grey[400], fontSize: 13),
                  ),
                )
              : Material(
                  type: MaterialType.transparency,
                  child: ListView.builder(
                    controller: _searchScrollController,
                    itemCount: _searchResults.length,
                    itemExtent: 64.0,
                    addAutomaticKeepAlives: false,
                    addRepaintBoundaries: true,
                    itemBuilder: (context, index) {
                      final hit = _searchResults[index];
                      final isCurrent = index == _searchHitIndex;
                      final keyword = _searchController.text;

                      return _SearchResultTile(
                        key: ValueKey('${hit.chapterIndex}_${hit.startOffset}'),
                        hit: hit,
                        index: index,
                        isCurrent: isCurrent,
                        keyword: keyword,
                        onTap: () {
                          setState(() => _searchHitIndex = index);
                          widget.onSearchHitTap?.call(hit, _searchController.text);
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
    return ListTile(
      tileColor: isCurrent ? Colors.blue[50] : null,
      dense: true,
      leading: CircleAvatar(
        radius: 12,
        backgroundColor: isCurrent ? Colors.blue : Colors.grey[300],
        child: Text('${index + 1}', style: TextStyle(fontSize: 9, color: isCurrent ? Colors.white : Colors.grey[600])),
      ),
      title: Text(hit.chapterTitle, style: TextStyle(fontSize: 11, color: Colors.grey[500]), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: _buildPreview(hit.contextPreview, keyword),
      onTap: onTap,
    );
  }

  Widget _buildPreview(String context, String keyword) {
    if (keyword.isEmpty) return Text(context, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12));
    final spans = <TextSpan>[];
    final lower = context.toLowerCase();
    final lowerKey = keyword.toLowerCase();
    var lastEnd = 0;
    var start = 0;
    while (true) {
      final idx = lower.indexOf(lowerKey, start);
      if (idx == -1) break;
      if (idx > lastEnd) spans.add(TextSpan(text: context.substring(lastEnd, idx)));
      spans.add(TextSpan(text: context.substring(idx, idx + keyword.length), style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)));
      lastEnd = idx + keyword.length;
      start = lastEnd;
    }
    if (lastEnd < context.length) spans.add(TextSpan(text: context.substring(lastEnd)));
    return RichText(maxLines: 2, overflow: TextOverflow.ellipsis, text: TextSpan(style: const TextStyle(fontSize: 12, color: Colors.black87, height: 1.4), children: spans.isEmpty ? [TextSpan(text: context)] : spans));
  }
}
