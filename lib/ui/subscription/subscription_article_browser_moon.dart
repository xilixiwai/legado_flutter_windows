import 'package:flutter/material.dart';

import '../../data/database/app_database.dart';
import '../theme/app_icons.dart';
import '../theme/moon_theme.dart';
import '../widgets/source_decoded_image.dart';

enum _ArticleFilter { all, unread, starred }

/// Moon Hidden Sea article browser. All subscription actions stay supplied by
/// ArticleListPage so this view cannot change storage or navigation semantics.
class MoonSubscriptionArticleBrowser extends StatefulWidget {
  const MoonSubscriptionArticleBrowser({
    required this.sourceName,
    required this.categoryName,
    required this.categories,
    required this.selectedCategory,
    required this.articles,
    required this.source,
    required this.isLoading,
    required this.isRefreshing,
    required this.isLoadingMore,
    required this.hasMore,
    required this.errorMessage,
    required this.onBack,
    required this.onRefresh,
    required this.onOpenBrowser,
    required this.onToggleMode,
    required this.onOpenLogin,
    required this.onRetry,
    required this.onLoadMore,
    required this.onSelectCategory,
    required this.onOpenArticle,
    required this.onToggleRead,
    required this.onToggleStar,
    required this.onLongPressArticle,
    this.loginAvailable = false,
    this.webViewMode = false,
    this.categoryLoading = false,
    this.webViewContent,
    super.key,
  });

  final String sourceName;
  final String categoryName;
  final List<String> categories;
  final int selectedCategory;
  final List<SubscriptionArticle> articles;
  final SubscriptionSource? source;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final bool hasMore;
  final String? errorMessage;
  final VoidCallback onBack;
  final VoidCallback onRefresh;
  final VoidCallback onOpenBrowser;
  final VoidCallback onToggleMode;
  final VoidCallback onOpenLogin;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;
  final ValueChanged<int> onSelectCategory;
  final ValueChanged<SubscriptionArticle> onOpenArticle;
  final void Function(SubscriptionArticle article, bool read) onToggleRead;
  final void Function(SubscriptionArticle article, bool starred) onToggleStar;
  final ValueChanged<SubscriptionArticle> onLongPressArticle;
  final bool loginAvailable;
  final bool webViewMode;
  final bool categoryLoading;
  final Widget? webViewContent;

  @override
  State<MoonSubscriptionArticleBrowser> createState() =>
      _MoonSubscriptionArticleBrowserState();
}

class _MoonSubscriptionArticleBrowserState
    extends State<MoonSubscriptionArticleBrowser> {
  final _searchController = TextEditingController();
  String _query = '';
  _ArticleFilter _filter = _ArticleFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<SubscriptionArticle> get _visibleArticles {
    final query = _query.trim().toLowerCase();
    return widget.articles
        .where((article) {
          final matchesFilter = switch (_filter) {
            _ArticleFilter.all => true,
            _ArticleFilter.unread => !article.isRead,
            _ArticleFilter.starred => article.isStarred,
          };
          if (!matchesFilter) return false;
          if (query.isEmpty) return true;
          return article.title.toLowerCase().contains(query) ||
              (article.description?.toLowerCase().contains(query) ?? false);
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = MoonSubscriptionColors.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
            final narrow = constraints.maxWidth < 1040 * textScale;
            final compact = constraints.maxWidth < 700 * textScale;
            final inset = compact ? 16.0 : (narrow ? 22.0 : 30.0);
            final unreadCount = widget.articles.where((a) => !a.isRead).length;
            final starredCount = widget.articles
                .where((a) => a.isStarred)
                .length;

            return Padding(
              padding: EdgeInsets.fromLTRB(inset, 12, inset, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildTopBar(colors, compact),
                  SizedBox(height: compact ? 18 : 24),
                  _buildTitle(colors, unreadCount, narrow),
                  SizedBox(height: compact ? 16 : 21),
                  _buildControls(colors, compact),
                  SizedBox(height: compact ? 14 : 18),
                  if (narrow && !widget.webViewMode)
                    _buildCompactCategories(colors, unreadCount, starredCount),
                  if (narrow && !widget.webViewMode) const SizedBox(height: 12),
                  Expanded(
                    child: widget.webViewMode
                        ? _contentPanel(colors, child: widget.webViewContent!)
                        : narrow
                        ? _articlePanel(
                            colors,
                            unreadCount,
                            starredCount,
                            compact: compact,
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                width: 194,
                                child: _categoryPanel(
                                  colors,
                                  unreadCount,
                                  starredCount,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: _articlePanel(
                                  colors,
                                  unreadCount,
                                  starredCount,
                                  compact: false,
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopBar(MoonSubscriptionColors c, bool compact) {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          _outlinedButton(
            c,
            onPressed: widget.onBack,
            icon: AppIcons.back,
            label: compact ? '返回' : '返回订阅源',
            tooltip: '返回订阅源',
          ),
          const SizedBox(width: 14),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: c.idle,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.edge),
            ),
            child: Icon(AppIcons.subscriptions, size: 19, color: c.ink),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.sourceName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.ink,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (widget.loginAvailable)
            _topIconButton(c, AppIcons.lock, '登录', widget.onOpenLogin),
          _topIconButton(
            c,
            widget.webViewMode ? AppIcons.read : AppIcons.webService,
            widget.webViewMode ? '切换到解析模式' : '切换到网页模式',
            widget.onToggleMode,
          ),
          _topIconButton(
            c,
            AppIcons.refresh,
            widget.isRefreshing ? '正在刷新' : '刷新',
            widget.isRefreshing ? null : widget.onRefresh,
            busy: widget.isRefreshing,
          ),
          if (!compact)
            _topIconButton(
              c,
              AppIcons.forward,
              '在浏览器中打开',
              widget.onOpenBrowser,
            ),
        ],
      ),
    );
  }

  Widget _buildTitle(MoonSubscriptionColors c, int unreadCount, bool narrow) {
    final title = widget.webViewMode ? '订阅内容' : '内容订阅';
    final details = widget.webViewMode
        ? widget.categoryName
        : '${widget.articles.length} 篇文章  ·  $unreadCount 篇未读';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: c.ink,
                  fontSize: narrow ? 24 : 28,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  letterSpacing: .2,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                widget.webViewMode
                    ? '浏览订阅源网页，或切换回解析后的文章列表。'
                    : '按分类浏览关注的文章，打开一篇内容继续阅读。',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.secondary,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        if (!narrow && !widget.webViewMode) ...[
          const SizedBox(width: 16),
          Text(details, style: TextStyle(color: c.secondary, fontSize: 12)),
        ],
      ],
    );
  }

  Widget _buildControls(MoonSubscriptionColors c, bool compact) {
    final search = Container(
      height: 42,
      constraints: const BoxConstraints(minWidth: 180),
      decoration: BoxDecoration(
        color: c.palette.lightScene
            ? const Color(0x3385A7D6)
            : const Color(0x3393B5FF),
        border: Border.all(color: c.edge),
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _query = value),
        style: TextStyle(color: c.ink, fontSize: 13),
        cursorColor: c.ink,
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: '搜索文章标题或摘要',
          hintStyle: TextStyle(color: c.secondary.withValues(alpha: .78)),
          prefixIcon: Icon(AppIcons.search, size: 18, color: c.secondary),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: '清除搜索',
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                  icon: Icon(Icons.close, size: 17, color: c.secondary),
                ),
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          isDense: true,
        ),
      ),
    );
    final refresh = _actionButton(
      c,
      label: '刷新内容',
      icon: AppIcons.refresh,
      onPressed: widget.isRefreshing ? null : widget.onRefresh,
      compact: compact,
      busy: widget.isRefreshing,
    );
    final browser = _actionButton(
      c,
      label: '浏览器打开',
      icon: AppIcons.webService,
      onPressed: widget.onOpenBrowser,
      compact: compact,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 720) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              search,
              const SizedBox(height: 9),
              Wrap(spacing: 8, runSpacing: 8, children: [refresh, browser]),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: search),
            const SizedBox(width: 10),
            refresh,
            const SizedBox(width: 8),
            browser,
          ],
        );
      },
    );
  }

  Widget _categoryPanel(MoonSubscriptionColors c, int unread, int starred) =>
      _contentPanel(
        c,
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sectionLabel(c, '文章筛选'),
            const SizedBox(height: 7),
            _filterButton(
              c,
              _ArticleFilter.all,
              '全部文章',
              widget.articles.length,
            ),
            _filterButton(c, _ArticleFilter.unread, '未读文章', unread),
            _filterButton(c, _ArticleFilter.starred, '我的收藏', starred),
            const SizedBox(height: 14),
            Container(height: 1, color: c.line),
            const SizedBox(height: 14),
            _sectionLabel(c, '订阅分类'),
            const SizedBox(height: 7),
            Expanded(child: _categoryList(c, compact: false)),
            if (widget.categoryLoading)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: c.palette.progress,
                  backgroundColor: c.idle,
                ),
              ),
          ],
        ),
      );

  Widget _buildCompactCategories(
    MoonSubscriptionColors c,
    int unread,
    int starred,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _filterChip(c, _ArticleFilter.all, '全部 ${widget.articles.length}'),
            const SizedBox(width: 7),
            _filterChip(c, _ArticleFilter.unread, '未读 $unread'),
            const SizedBox(width: 7),
            _filterChip(c, _ArticleFilter.starred, '收藏 $starred'),
          ],
        ),
      ),
      if (widget.categories.length > 1) ...[
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: _categoryList(c, compact: true),
        ),
      ],
    ],
  );

  Widget _categoryList(MoonSubscriptionColors c, {required bool compact}) {
    final children = <Widget>[];
    for (var index = 0; index < widget.categories.length; index++) {
      if (compact && index > 0) children.add(const SizedBox(width: 7));
      children.add(compact ? _categoryChip(c, index) : _categoryRow(c, index));
    }
    return compact ? Row(children: children) : ListView(children: children);
  }

  Widget _filterButton(
    MoonSubscriptionColors c,
    _ArticleFilter filter,
    String label,
    int count,
  ) {
    final selected = _filter == filter;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => setState(() => _filter = filter),
          borderRadius: BorderRadius.circular(9),
          child: Container(
            constraints: const BoxConstraints(minHeight: 38),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? c.selected : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: selected ? Border.all(color: c.selectedEdge) : null,
            ),
            child: Row(
              children: [
                Icon(
                  switch (filter) {
                    _ArticleFilter.all => AppIcons.file,
                    _ArticleFilter.unread => AppIcons.read,
                    _ArticleFilter.starred => AppIcons.bookmarked,
                  },
                  size: 16,
                  color: c.ink,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(color: c.ink, fontSize: 12),
                  ),
                ),
                Text(
                  '$count',
                  style: TextStyle(color: c.secondary, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _filterChip(
    MoonSubscriptionColors c,
    _ArticleFilter filter,
    String label,
  ) {
    final selected = _filter == filter;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => setState(() => _filter = filter),
        borderRadius: BorderRadius.circular(9),
        child: Container(
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? c.selected : c.palette.track,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: selected ? c.selectedEdge : c.edge),
          ),
          child: Text(label, style: TextStyle(color: c.ink, fontSize: 12)),
        ),
      ),
    );
  }

  Widget _categoryRow(MoonSubscriptionColors c, int index) {
    final selected = widget.selectedCategory == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => widget.onSelectCategory(index),
          borderRadius: BorderRadius.circular(9),
          child: Container(
            key: ValueKey('moon-category-$index'),
            constraints: const BoxConstraints(minHeight: 39),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? c.selected : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: selected ? Border.all(color: c.selectedEdge) : null,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.categories[index],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? c.ink : c.secondary,
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                if (selected) Icon(Icons.check, size: 15, color: c.ink),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _categoryChip(MoonSubscriptionColors c, int index) {
    final selected = widget.selectedCategory == index;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => widget.onSelectCategory(index),
        borderRadius: BorderRadius.circular(9),
        child: Container(
          key: ValueKey('moon-category-$index'),
          constraints: const BoxConstraints(minHeight: 38, maxWidth: 220),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? c.selected : c.palette.track,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: selected ? c.selectedEdge : c.edge),
          ),
          child: Text(
            widget.categories[index],
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: c.ink, fontSize: 12),
          ),
        ),
      ),
    );
  }

  Widget _articlePanel(
    MoonSubscriptionColors c,
    int unread,
    int starred, {
    required bool compact,
  }) {
    final articles = _visibleArticles;
    return _contentPanel(
      c,
      padding: EdgeInsets.fromLTRB(compact ? 10 : 14, 12, compact ? 10 : 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(3, 2, 2, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.categoryName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '${articles.length} 篇',
                  style: TextStyle(color: c.secondary, fontSize: 11),
                ),
              ],
            ),
          ),
          Container(height: 1, color: c.line),
          if (widget.isLoading && widget.articles.isEmpty)
            Expanded(child: _status(c, '正在加载文章…', loading: true))
          else if (widget.errorMessage != null && widget.articles.isEmpty)
            Expanded(child: _errorState(c))
          else if (articles.isEmpty)
            Expanded(child: _emptyState(c))
          else
            Expanded(
              child: RefreshIndicator(
                color: c.ink,
                backgroundColor: c.menu.first,
                onRefresh: () async => widget.onRefresh(),
                child: ListView.builder(
                  padding: const EdgeInsets.only(top: 9, bottom: 5),
                  itemCount: articles.length + (widget.hasMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == articles.length) return _loadMore(c);
                    return _articleRow(c, articles[index], compact: compact);
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _articleRow(
    MoonSubscriptionColors c,
    SubscriptionArticle article, {
    required bool compact,
  }) {
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final showImage = !compact && article.imageUrl?.trim().isNotEmpty == true;
    final timestamp = _formatTime(article.publishTime);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => widget.onOpenArticle(article),
          onLongPress: () => widget.onLongPressArticle(article),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: BoxConstraints(
              minHeight: compact ? 96 * scale : 86 * scale,
            ),
            padding: EdgeInsets.all(compact ? 10 : 11),
            decoration: BoxDecoration(
              color: article.isRead ? c.list : c.idle,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: article.isRead ? c.line : c.selectedEdge,
              ),
            ),
            child: compact
                ? _compactArticleContents(c, article, timestamp)
                : _wideArticleContents(c, article, timestamp, showImage),
          ),
        ),
      ),
    );
  }

  Widget _wideArticleContents(
    MoonSubscriptionColors c,
    SubscriptionArticle article,
    String timestamp,
    bool showImage,
  ) => Row(
    children: [
      if (showImage) ...[_thumbnail(c, article), const SizedBox(width: 12)],
      if (!article.isRead) ...[
        Container(
          width: 7,
          height: 7,
          margin: const EdgeInsets.only(right: 9),
          decoration: BoxDecoration(
            color: c.palette.progress,
            shape: BoxShape.circle,
          ),
        ),
      ],
      Expanded(child: _articleText(c, article, compact: false)),
      if (timestamp.isNotEmpty) ...[
        const SizedBox(width: 12),
        SizedBox(
          width: 94,
          child: Text(
            timestamp,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: c.secondary, fontSize: 11),
          ),
        ),
      ],
      const SizedBox(width: 6),
      _articleActions(c, article, compact: false),
    ],
  );

  Widget _compactArticleContents(
    MoonSubscriptionColors c,
    SubscriptionArticle article,
    String timestamp,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _articleText(c, article, compact: true),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: Text(
              timestamp,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.secondary, fontSize: 11),
            ),
          ),
          _articleActions(c, article, compact: true),
        ],
      ),
    ],
  );

  Widget _articleText(
    MoonSubscriptionColors c,
    SubscriptionArticle article, {
    required bool compact,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              article.title,
              maxLines: compact ? 3 : 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.ink,
                fontSize: 14,
                height: 1.35,
                fontWeight: article.isRead ? FontWeight.w400 : FontWeight.w600,
              ),
            ),
          ),
          if (article.isStarred) ...[
            const SizedBox(width: 7),
            Icon(AppIcons.bookmarked, size: 16, color: c.palette.progress),
          ],
        ],
      ),
      if (article.description?.trim().isNotEmpty == true) ...[
        const SizedBox(height: 5),
        Text(
          article.description!,
          maxLines: compact ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: c.secondary, fontSize: 12, height: 1.35),
        ),
      ],
    ],
  );

  Widget _thumbnail(MoonSubscriptionColors c, SubscriptionArticle article) =>
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SubscriptionDecodedImage(
          imageUrl: article.imageUrl!,
          article: article,
          source: widget.source,
          width: 104,
          height: 60,
          errorWidget: (_, _) => Container(
            width: 104,
            height: 60,
            color: c.palette.track,
            alignment: Alignment.center,
            child: Icon(AppIcons.book, color: c.secondary, size: 22),
          ),
        ),
      );

  Widget _articleActions(
    MoonSubscriptionColors c,
    SubscriptionArticle article, {
    required bool compact,
  }) {
    final readLabel = article.isRead ? '标记未读' : '标记已读';
    final starLabel = article.isStarred ? '取消收藏' : '收藏';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _smallAction(
          c,
          icon: article.isRead ? AppIcons.read : AppIcons.book,
          tooltip: readLabel,
          label: compact
              ? null
              : article.isRead
              ? '已读'
              : '标记已读',
          onPressed: () => widget.onToggleRead(article, !article.isRead),
        ),
        _smallAction(
          c,
          icon: article.isStarred ? AppIcons.bookmarked : AppIcons.bookmark,
          tooltip: starLabel,
          label: compact
              ? null
              : article.isStarred
              ? '已收藏'
              : '收藏',
          selected: article.isStarred,
          onPressed: () => widget.onToggleStar(article, !article.isStarred),
        ),
      ],
    );
  }

  Widget _loadMore(MoonSubscriptionColors c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Center(
      child: widget.isLoadingMore
          ? SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: c.palette.progress,
              ),
            )
          : OutlinedButton.icon(
              onPressed: widget.onLoadMore,
              icon: const Icon(Icons.expand_more, size: 18),
              label: const Text('加载更多'),
              style: OutlinedButton.styleFrom(
                foregroundColor: c.ink,
                side: BorderSide(color: c.edge),
              ),
            ),
    ),
  );

  Widget _emptyState(MoonSubscriptionColors c) {
    final searched = _query.trim().isNotEmpty || _filter != _ArticleFilter.all;
    return _status(
      c,
      searched ? '没有符合条件的文章' : '该分类暂时没有文章',
      detail: searched ? '调整搜索词或筛选条件后再试。' : '刷新订阅源获取最新内容。',
      actionLabel: searched ? null : '刷新内容',
      onAction: searched ? null : widget.onRefresh,
    );
  }

  Widget _errorState(MoonSubscriptionColors c) => _status(
    c,
    '文章加载失败',
    detail: widget.errorMessage,
    actionLabel: '重试',
    onAction: widget.onRetry,
    icon: Icons.error_outline,
  );

  Widget _status(
    MoonSubscriptionColors c,
    String title, {
    String? detail,
    String? actionLabel,
    VoidCallback? onAction,
    IconData? icon,
    bool loading = false,
  }) => Center(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              CircularProgressIndicator(color: c.palette.progress)
            else
              Icon(icon ?? AppIcons.file, size: 38, color: c.secondary),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.ink,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (detail?.isNotEmpty == true) ...[
              const SizedBox(height: 6),
              Text(
                detail!,
                textAlign: TextAlign.center,
                style: TextStyle(color: c.secondary, fontSize: 12),
              ),
            ],
            if (onAction != null && actionLabel != null) ...[
              const SizedBox(height: 12),
              _outlinedButton(
                c,
                key: const ValueKey('moon-status-action'),
                onPressed: onAction,
                icon: AppIcons.refresh,
                label: actionLabel,
              ),
            ],
          ],
        ),
      ),
    ),
  );

  Widget _contentPanel(
    MoonSubscriptionColors c, {
    required Widget child,
    EdgeInsets padding = EdgeInsets.zero,
  }) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: c.surface,
      ),
      border: Border.all(color: c.edge),
      borderRadius: BorderRadius.circular(16),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Padding(padding: padding, child: child),
    ),
  );

  Widget _sectionLabel(MoonSubscriptionColors c, String label) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 7),
    child: Text(
      label,
      style: TextStyle(
        color: c.secondary,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _outlinedButton(
    MoonSubscriptionColors c, {
    Key? key,
    required VoidCallback onPressed,
    required IconData icon,
    required String label,
    String? tooltip,
  }) => Tooltip(
    message: tooltip ?? label,
    child: OutlinedButton.icon(
      key: key,
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        foregroundColor: c.ink,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        minimumSize: const Size(0, 38),
        side: BorderSide(color: c.edge),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
  );

  Widget _topIconButton(
    MoonSubscriptionColors c,
    IconData icon,
    String tooltip,
    VoidCallback? onPressed, {
    bool busy = false,
  }) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    icon: busy
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: c.ink),
          )
        : Icon(icon, size: 19),
    color: c.ink,
    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
  );

  Widget _actionButton(
    MoonSubscriptionColors c, {
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    required bool compact,
    bool busy = false,
  }) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: busy
        ? SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: c.ink),
          )
        : Icon(icon, size: 17),
    label: Text(label),
    style: OutlinedButton.styleFrom(
      foregroundColor: c.ink,
      minimumSize: const Size(0, 42),
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14),
      side: BorderSide(color: c.edge),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
    ),
  );

  Widget _smallAction(
    MoonSubscriptionColors c, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    String? label,
    bool selected = false,
  }) => Tooltip(
    message: tooltip,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: BoxConstraints(
            minWidth: label == null ? 35 : 0,
            minHeight: 34,
          ),
          padding: EdgeInsets.symmetric(horizontal: label == null ? 7 : 8),
          decoration: BoxDecoration(
            color: selected ? c.selected : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: selected ? c.selectedEdge : c.edge),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: c.ink),
              if (label != null) ...[
                const SizedBox(width: 5),
                Text(label, style: TextStyle(color: c.ink, fontSize: 10)),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  String _formatTime(int timestamp) {
    if (timestamp <= 0) return '';
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final now = DateTime.now();
    final difference = now.difference(date);
    if (difference.isNegative) return '${date.month}-${date.day}';
    if (difference.inMinutes < 1) return '刚刚';
    if (difference.inHours < 1) return '${difference.inMinutes} 分钟前';
    if (difference.inDays < 1) return '${difference.inHours} 小时前';
    if (difference.inDays < 30) return '${difference.inDays} 天前';
    return '${date.month}-${date.day}';
  }
}
