import 'package:flutter/material.dart';
import '../theme/moon_theme.dart';
import '../theme/optical_business.dart';
import '../theme/app_theme.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../providers/chapter_provider.dart';
import '../../data/database/app_database.dart' hide Book, BookSource;
import '../../data/dao/book_dao.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/book_chapter.dart';
import '../../utils/logger.dart';
import '../../utils/text_sanitizer.dart';

class ChapterListPage extends StatelessWidget {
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
  Widget build(BuildContext context) => OpticalBusinessPage(
    backdrop: true,
    child: _ChapterListBody(
      book: book,
      source: source,
      currentChapterIndex: currentChapterIndex,
    ),
  );
}

class _ChapterListBody extends StatefulWidget {
  const _ChapterListBody({
    required this.book,
    this.source,
    this.currentChapterIndex = -1,
  });
  final Book book;
  final BookSource? source;
  final int currentChapterIndex;
  @override
  State<_ChapterListBody> createState() => _ChapterListPageState();
}

class _ChapterListPageState extends State<_ChapterListBody> {
  LiquidStudyColors? get _optical =>
      OpticalBusiness.active(context) ? LiquidStudyColors.of(context) : null;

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
    LogHelper.debug(
      '[ChapterListPage] initState: bookUrl=${widget.book.bookUrl}, currentChapterIndex=$_currentChapterIndex',
    );

    // 章节数据已由 BookInfoPage 预加载，此处只刷新阅读进度
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshCurrentChapterIndex();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// 从数据库刷新当前阅读章节索引
  void _refreshCurrentChapterIndex() async {
    try {
      final db = context.read<AppDatabase>();
      final bookDao = BookDao(db);
      final dbBook = await bookDao.getBookByUrl(widget.book.bookUrl);
      if (dbBook != null && mounted) {
        final newIndex = dbBook.durChapterIndex;
        if (newIndex != _currentChapterIndex) {
          LogHelper.info(
            '[ChapterListPage] 刷新阅读进度: $_currentChapterIndex -> $newIndex',
          );
          setState(() {
            _currentChapterIndex = newIndex;
          });
          // 滚动到新的当前章节
          _scrollToCurrentChapter();
        }
      }
    } catch (e) {
      LogHelper.error('[ChapterListPage] 刷新阅读进度失败', error: e);
    }
  }

  /// 尝试滚动到当前章节（带重试机制）
  void _scrollToCurrentChapter({int retryCount = 0}) {
    if (_currentChapterIndex < 0) {
      LogHelper.debug(
        '[ChapterListPage] _scrollToCurrentChapter: _currentChapterIndex=$_currentChapterIndex, 跳过',
      );
      return;
    }

    LogHelper.debug(
      '[ChapterListPage] _scrollToCurrentChapter: _currentChapterIndex=$_currentChapterIndex, retry=$retryCount',
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      if (!_scrollController.hasClients) {
        // ListView 尚未就绪，重试
        if (retryCount < 5) {
          LogHelper.debug(
            '[ChapterListPage] _scrollToCurrentChapter: ListView 未就绪, 重试 ${retryCount + 1}/5',
          );
          _scrollToCurrentChapter(retryCount: retryCount + 1);
        } else {
          LogHelper.warning(
            '[ChapterListPage] _scrollToCurrentChapter: ListView 未就绪, 已达最大重试次数',
          );
        }
        return;
      }

      final provider = context.read<ChapterProvider>();
      if (provider.totalChapters == 0) {
        LogHelper.debug('[ChapterListPage] _scrollToCurrentChapter: 章节数为0, 跳过');
        return;
      }
      final index = provider.isAscending
          ? _currentChapterIndex
          : provider.totalChapters - 1 - _currentChapterIndex;

      LogHelper.debug(
        '[ChapterListPage] _scrollToCurrentChapter: 计算索引=$index (isAscending=${provider.isAscending}, total=${provider.totalChapters})',
      );

      if (index >= 0 && index < provider.totalChapters) {
        final targetOffset = (index * _chapterTileHeight).clamp(
          0.0,
          _scrollController.position.maxScrollExtent,
        );
        LogHelper.debug(
          '[ChapterListPage] _scrollToCurrentChapter: 滚动到 offset=$targetOffset',
        );
        _scrollController.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      } else {
        LogHelper.warning(
          '[ChapterListPage] _scrollToCurrentChapter: 索引越界 index=$index, total=${provider.totalChapters}',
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
      LogHelper.debug(
        '[ChapterListPage] _checkAndAutoScroll: 章节加载完成, 总数=${provider.totalChapters}, _currentChapterIndex=$_currentChapterIndex, 准备滚动',
      );
      _scrollToCurrentChapter();
      // 异步查询缓存状态
      _loadCacheStatus();
    }
  }

  /// 查询章节缓存状态（云图标）
  void _loadCacheStatus() async {
    try {
      await context.read<ChapterProvider>().checkCacheStatus();
    } catch (e) {
      LogHelper.error('[ChapterListPage] 查询缓存状态失败', error: e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('目录 - ${TextSanitizer.displayText(widget.book.name)}'),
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
                  Icon(
                    Icons.error_outline,
                    size: 64,
                    color: OpticalBusiness.danger(context, Colors.red),
                  ),
                  const SizedBox(height: 16),
                  Text(TextSanitizer.displayText(provider.errorMessage)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _refreshChapters,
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
                  Icon(
                    Icons.menu_book,
                    size: 64,
                    color:
                        MoonThemeTokens.maybeOf(context)?.muted ??
                        _optical?.muted ??
                        Colors.grey,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '暂无章节',
                    style: TextStyle(
                      color:
                          MoonThemeTokens.maybeOf(context)?.muted ??
                          _optical?.muted ??
                          Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: _refreshChapters,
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
        tooltip: '跳转到当前章节',
        child: const Icon(Icons.my_location),
      ),
    );
  }

  Widget _buildChapterList(ChapterProvider provider) {
    LogHelper.debug(
      '[ChapterListPage] _buildChapterList: _currentChapterIndex=$_currentChapterIndex, 章节数=${provider.totalChapters}, 排序=${provider.isAscending ? "正序" : "倒序"}',
    );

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

              // 只在第一次找到当前章节时打印日志（避免刷屏）
              if (isCurrent && index < 3) {
                LogHelper.debug(
                  '[ChapterListPage] 高亮章节: originalIndex=$originalIndex, title=${chapter.title}',
                );
              }

              return _buildChapterItem(
                chapter: chapter,
                index: originalIndex,
                isCurrent: isCurrent,
                isCached: provider.isChapterCached(chapter.url),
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
        color:
            MoonThemeTokens.maybeOf(context)?.panel ??
            _optical?.information ??
            Colors.grey[100],
        border: Border(
          bottom: BorderSide(
            color:
                MoonThemeTokens.maybeOf(context)?.edge ??
                _optical?.track ??
                Colors.grey[300]!,
          ),
        ),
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
                    color: OpticalBusiness.warning(
                      context,
                      Colors.orange[700]!,
                    ),
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
          // 显示最新章节标题
          if (TextSanitizer.hasDisplayText(widget.book.latestChapterTitle))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '最新: ${TextSanitizer.displayText(widget.book.latestChapterTitle)}',
                style: TextStyle(
                  fontSize: 12,
                  color:
                      MoonThemeTokens.maybeOf(context)?.muted ??
                      _optical?.muted ??
                      Colors.grey[600],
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
    final title = TextSanitizer.displayText(chapter.title);

    // 卷标题：加粗，灰色背景，无缩进
    if (chapter.isVolume) {
      return Container(
        color:
            MoonThemeTokens.maybeOf(context)?.panel ??
            _optical?.information ??
            Colors.grey[100],
        child: Material(
          color: Colors.transparent,
          child: ListTile(
            dense: true,
            title: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color:
                    MoonThemeTokens.maybeOf(context)?.ink ??
                    _optical?.ink ??
                    Colors.black87,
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
      color: isCurrent
          ? (_optical?.selected ??
                Theme.of(context).primaryColor.withValues(alpha: 0.08))
          : null,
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
                color: isCurrent
                    ? (_optical?.accent ?? Theme.of(context).primaryColor)
                    : (MoonThemeTokens.maybeOf(context)?.muted ??
                          _optical?.muted ??
                          Colors.grey),
                fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
              color: isCurrent
                  ? (_optical?.accent ?? Theme.of(context).primaryColor)
                  : null,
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

  static const _vipTextStyle = TextStyle(
    fontSize: 10,
    color: Color(0xFFE65100),
    fontWeight: FontWeight.bold,
  );
  static const _vipPadding = EdgeInsets.symmetric(horizontal: 6, vertical: 2);
  static final _vipDecoration = BoxDecoration(
    color: Colors.orange[100],
    borderRadius: BorderRadius.circular(4),
  );
  static const _payTextStyle = TextStyle(
    fontSize: 10,
    color: Color(0xFFD32F2F),
    fontWeight: FontWeight.bold,
  );
  static final _payDecoration = BoxDecoration(
    color: Colors.red[100],
    borderRadius: BorderRadius.circular(4),
  );

  Widget _buildChapterTrailing(
    BookChapter chapter,
    bool isCurrent,
    bool? isCached,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (chapter.isVip)
          Container(
            padding: _vipPadding,
            decoration: _optical == null
                ? _vipDecoration
                : _vipDecoration.copyWith(color: _optical!.information),
            child: Text(
              'VIP',
              style: _vipTextStyle.copyWith(color: _optical?.accent),
            ),
          ),
        if (chapter.isPay)
          Container(
            padding: _vipPadding,
            decoration: _optical == null
                ? _payDecoration
                : _payDecoration.copyWith(color: _optical!.information),
            margin: const EdgeInsets.only(left: 4),
            child: Text(
              '付费',
              style: _payTextStyle.copyWith(
                color: _optical == null
                    ? null
                    : Theme.of(context).colorScheme.error,
              ),
            ),
          ),
        if (isCached == false)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Icon(
              Icons.cloud_outlined,
              size: 16,
              color:
                  MoonThemeTokens.maybeOf(context)?.muted ??
                  _optical?.muted ??
                  Colors.grey,
            ),
          ),
        if (isCurrent)
          Icon(
            Icons.play_circle_filled,
            color: _optical?.accent ?? Theme.of(context).primaryColor,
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
