import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../providers/chapter_provider.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/book_chapter.dart';

class ChapterListPage extends StatefulWidget {
  final Book book;
  final BookSource? source;
  final int currentChapterIndex;

  const ChapterListPage({
    super.key,
    required this.book,
    this.source,
    this.currentChapterIndex = -1,
  });

  @override
  State<ChapterListPage> createState() => _ChapterListPageState();
}

class _ChapterListPageState extends State<ChapterListPage> {
  /// 章节列表项固定高度（用于滚动定位计算）
  static const double _chapterTileHeight = ListItemHeight.chapter;

  final _scrollController = ScrollController();
  int _currentChapterIndex = -1;
  /// 是否已执行过自动滚动（避免重复滚动）
  bool _autoScrolled = false;
  /// 上次章节总数（用于检测章节加载完成）
  int _lastChapterCount = 0;

  @override
  void initState() {
    super.initState();
    _currentChapterIndex = widget.currentChapterIndex;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadChapters();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _loadChapters() {
    context.read<ChapterProvider>().loadChapters(
          book: widget.book,
          source: widget.source,
        );
  }

  /// 尝试滚动到当前章节（带重试机制）
  void _scrollToCurrentChapter({int retryCount = 0}) {
    if (_currentChapterIndex < 0) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (!_scrollController.hasClients) {
        // ListView 尚未就绪，重试
        if (retryCount < 5) {
          _scrollToCurrentChapter(retryCount: retryCount + 1);
        }
        return;
      }

      final provider = context.read<ChapterProvider>();
      if (provider.totalChapters == 0) return;
      final index = provider.isAscending
          ? _currentChapterIndex
          : provider.totalChapters - 1 - _currentChapterIndex;

      if (index >= 0 && index < provider.totalChapters) {
        final targetOffset = (index * _chapterTileHeight).clamp(
          0.0,
          _scrollController.position.maxScrollExtent,
        );
        _scrollController.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  /// 检测章节加载完成并自动滚动到当前章节
  void _checkAndAutoScroll(ChapterProvider provider) {
    if (_autoScrolled) return;
    if (provider.isLoading) return;
    if (provider.chapters.isEmpty) return;

    // 章节列表已加载完成
    if (provider.totalChapters != _lastChapterCount) {
      _lastChapterCount = provider.totalChapters;
      _autoScrolled = true;
      _scrollToCurrentChapter();
      // 异步查询缓存状态
      provider.checkCacheStatus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('目录 - ${widget.book.name}'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          Consumer<ChapterProvider>(
            builder: (context, provider, child) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (provider.newChapterCount > 0)
                    TextButton.icon(
                      onPressed: () => _refreshChapters(),
                      icon: Badge(
                        label: Text('${provider.newChapterCount}'),
                        child: const Icon(Icons.new_releases),
                      ),
                      label: const Text('有更新'),
                    ),
                  IconButton(
                    icon: Icon(
                      provider.isAscending
                          ? Icons.arrow_downward
                          : Icons.arrow_upward,
                    ),
                    onPressed: () => provider.toggleOrder(),
                    tooltip: provider.isAscending ? '正序' : '倒序',
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    onPressed: () => _refreshChapters(),
                    tooltip: '刷新',
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: Consumer<ChapterProvider>(
        builder: (context, provider, child) {
          // 检测章节加载完成并自动滚动
          _checkAndAutoScroll(provider);

          if (provider.isLoading && provider.chapters.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('加载章节中...'),
                ],
              ),
            );
          }

          if (provider.errorMessage != null && provider.chapters.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text(provider.errorMessage!),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _loadChapters,
                    child: const Text('重试'),
                  ),
                ],
              ),
            );
          }

          if (provider.chapters.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.menu_book, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text('暂无章节', style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: _loadChapters,
                    child: const Text('加载章节'),
                  ),
                ],
              ),
            );
          }

          return _buildChapterList(provider);
        },
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'chapter_list_fab',
        onPressed: _scrollToCurrentChapter,
        child: const Icon(Icons.my_location),
        tooltip: '跳转到当前章节',
      ),
    );
  }

  Widget _buildChapterList(ChapterProvider provider) {
    return Column(
      children: [
        _buildChapterHeader(provider),
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            itemCount: provider.chapters.length,
            itemExtent: _chapterTileHeight,
            itemBuilder: (context, index) {
              final chapter = provider.chapters[index];
              final originalIndex = provider.isAscending
                  ? index
                  : provider.totalChapters - 1 - index;
              final isCurrent = originalIndex == _currentChapterIndex;

              return _buildChapterItem(
                chapter: chapter,
                index: originalIndex,
                isCurrent: isCurrent,
                isCached: provider.cacheStatus[originalIndex],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildChapterHeader(ChapterProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '共 ${provider.totalChapters} 章',
                style: const TextStyle(fontSize: 14),
              ),
              const Spacer(),
              if (provider.newChapterCount > 0)
                Text(
                  '${provider.newChapterCount} 章未读',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.orange[700],
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
          // 显示最新章节标题
          if (widget.book.latestChapterTitle != null &&
              widget.book.latestChapterTitle!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '最新: ${widget.book.latestChapterTitle}',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildChapterItem({
    required BookChapter chapter,
    required int index,
    required bool isCurrent,
    bool? isCached,
  }) {
    // 卷标题：加粗，灰色背景，无缩进
    if (chapter.isVolume) {
      return Container(
        color: Colors.grey[100],
        child: Material(
          color: Colors.transparent,
          child: ListTile(
            dense: true,
            title: Text(
              chapter.title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => _onChapterTap(index),
          ),
        ),
      );
    }

    // 章标题：缩进显示
    return Container(
      color: isCurrent ? Theme.of(context).primaryColor.withOpacity(0.08) : null,
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          contentPadding: const EdgeInsets.only(left: 28, right: 16),
          leading: SizedBox(
            width: 40,
            child: Text(
              '${index + 1}',
              style: TextStyle(
                fontSize: 12,
                color: isCurrent ? Theme.of(context).primaryColor : Colors.grey,
                fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          title: Text(
            chapter.title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
              color: isCurrent ? Theme.of(context).primaryColor : null,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: _buildChapterTrailing(chapter, isCurrent, isCached),
          onTap: () => _onChapterTap(index),
        ),
      ),
    );
  }

  static const _vipTextStyle = TextStyle(fontSize: 10, color: Color(0xFFE65100), fontWeight: FontWeight.bold);
  static const _vipPadding = EdgeInsets.symmetric(horizontal: 6, vertical: 2);
  static final _vipDecoration = BoxDecoration(color: Colors.orange[100], borderRadius: BorderRadius.circular(4));
  static const _payTextStyle = TextStyle(fontSize: 10, color: Color(0xFFD32F2F), fontWeight: FontWeight.bold);
  static final _payDecoration = BoxDecoration(color: Colors.red[100], borderRadius: BorderRadius.circular(4));

  Widget _buildChapterTrailing(BookChapter chapter, bool isCurrent, bool? isCached) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (chapter.isVip)
          Container(
            padding: _vipPadding,
            decoration: _vipDecoration,
            child: const Text('VIP', style: _vipTextStyle),
          ),
        if (chapter.isPay)
          Container(
            padding: _vipPadding,
            decoration: _payDecoration,
            margin: const EdgeInsets.only(left: 4),
            child: const Text('付费', style: _payTextStyle),
          ),
        if (isCached == false)
          const Padding(
            padding: EdgeInsets.only(left: 4),
            child: Icon(Icons.cloud_outlined, size: 16, color: Colors.grey),
          ),
        if (isCurrent)
          Icon(
            Icons.play_circle_filled,
            color: Theme.of(context).primaryColor,
            size: 20,
          ),
      ],
    );
  }

  void _onChapterTap(int index) {
    Navigator.pop(context, index);
  }

  Future<void> _refreshChapters() async {
    await context.read<ChapterProvider>().refreshChapters(
          book: widget.book,
          source: widget.source,
        );
  }
}
