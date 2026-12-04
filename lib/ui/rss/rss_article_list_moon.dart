import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_constants.dart';
import '../../data/entities/rss_article.dart';
import '../../providers/rss_provider.dart';
import '../../utils/logger.dart';
import '../../utils/text_sanitizer.dart';
import '../theme/app_icons.dart';
import '../theme/moon_theme.dart';

class MoonRssArticleList extends StatefulWidget {
  const MoonRssArticleList({
    super.key,
    required this.provider,
    required this.sourceUrl,
    required this.sourceName,
    required this.onBack,
    required this.onRefresh,
    required this.onOpen,
  });

  final RssProvider provider;
  final String sourceUrl;
  final String sourceName;
  final VoidCallback onBack;
  final VoidCallback onRefresh;
  final Future<bool> Function(RssArticle) onOpen;

  @override
  State<MoonRssArticleList> createState() => _MoonRssArticleListState();
}

class _MoonRssArticleListState extends State<MoonRssArticleList> {
  late final Stream<Set<String>> _readLinks;
  final _stackKey = GlobalKey();
  final _scroll = ScrollController();
  final _menuFocus = FocusScopeNode();
  final _managementFocus = FocusNode();
  int _page = 0;
  String? _selectedLink;
  Rect? _menuBounds;
  List<_ArticleMenuAction> _menuActions = const [];
  FocusNode? _menuTrigger;
  bool _saving = false;
  Size? _viewport;

  @override
  void initState() {
    super.initState();
    _readLinks = widget.provider.watchReadLinks(widget.sourceUrl);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final viewport = MediaQuery.sizeOf(context);
    if (_viewport != viewport) {
      _menuBounds = null;
      _menuActions = const [];
      _menuTrigger = null;
      _viewport = viewport;
    }
  }

  @override
  void didUpdateWidget(MoonRssArticleList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final length = widget.provider.articles.length;
    if (!widget.provider.isLoadingArticles && length > 0) {
      _page = math.min(_page, (length - 1) ~/ RssArticleListLayout.pageSize);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _menuFocus.dispose();
    _managementFocus.dispose();
    super.dispose();
  }

  void _showMenu(
    BuildContext anchor,
    FocusNode trigger,
    List<_ArticleMenuAction> actions, {
    String? selectedLink,
  }) {
    final stack = _stackKey.currentContext!.findRenderObject()! as RenderBox;
    if (stack.size.width <= 16 || stack.size.height <= 16) return;
    final button = anchor.findRenderObject()! as RenderBox;
    final position = button.localToGlobal(Offset.zero, ancestor: stack);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final width = math.min(
      actions.any((action) => action.label.length > 5)
          ? 214 * scale
          : 185 * scale,
      stack.size.width - 16,
    );
    final height = math.min(
      2.0 * math.max(43.0, 34.0 * scale) + 14,
      stack.size.height - 16,
    );
    final below = position.dy + button.size.height + 6;
    final top = below + height <= stack.size.height - 8
        ? below
        : position.dy - height - 6;
    final left = (position.dx + button.size.width - width).clamp(
      8.0,
      stack.size.width - width - 8,
    );
    setState(() {
      if (selectedLink != null) _selectedLink = selectedLink;
      _menuActions = actions;
      _menuTrigger = trigger;
      _menuBounds = Rect.fromLTWH(
        left,
        top.clamp(8.0, stack.size.height - height - 8),
        width,
        height,
      );
    });
  }

  void _closeMenu() {
    if (_menuBounds == null) return;
    final trigger = _menuTrigger;
    setState(() {
      _menuBounds = null;
      _menuTrigger = null;
      _menuActions = const [];
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _menuBounds == null && trigger?.context != null) {
        if (ModalRoute.of(context)?.isCurrent == true) trigger!.requestFocus();
      }
    });
  }

  void _goToPage(int page) {
    setState(() {
      _page = page;
      _selectedLink = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _saveReadStatus(
    Future<void> Function() run, {
    String? notice,
  }) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await run();
      if (notice != null) _notice(notice);
    } catch (error) {
      LogHelper.warning('[RSS] 更新已读记录失败', error: error);
      _notice('更新已读记录失败，请重试');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openArticle(RssArticle article) async {
    setState(() => _selectedLink = article.link);
    final save = _saveReadStatus(
      () => widget.provider.markAsRead(article.origin, article.link),
    );
    try {
      if (!await widget.onOpen(article)) _notice('无法打开文章链接');
    } catch (error) {
      LogHelper.warning('[RSS] 打开文章失败', error: error);
      _notice('无法打开文章链接');
    } finally {
      await save;
    }
  }

  Future<void> _confirmClear({required bool all}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x1A142641),
      builder: (context) =>
          _ClearReadDialog(sourceName: widget.sourceName, all: all),
    );
    if (!mounted || confirmed != true) return;
    await _saveReadStatus(
      all
          ? widget.provider.clearAllReadRecords
          : () => widget.provider.clearReadRecordsByOrigin(widget.sourceUrl),
      notice: all ? '全部已读记录已清空' : '本源已读记录已清空',
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = MoonRssArticleColors.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): _closeMenu,
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
            final narrow = constraints.maxWidth < 640 * scale;
            final inset = constraints.maxWidth < 640 ? 12.0 : 28.0;
            final gutter = constraints.maxWidth >= 1120 ? 112.0 : inset;
            return Stack(
              key: _stackKey,
              fit: StackFit.expand,
              children: [
                ExcludeFocus(
                  excluding: _menuBounds != null,
                  child: ExcludeSemantics(
                    excluding: _menuBounds != null,
                    child: ClipPath(
                      clipper: _ArticleMenuClipper(_menuBounds),
                      child: StreamBuilder<Set<String>>(
                        stream: _readLinks,
                        builder: (context, snapshot) => _buildContent(
                          colors,
                          snapshot.data,
                          readError: snapshot.hasError,
                          narrow: narrow,
                          inset: inset,
                          gutter: gutter,
                        ),
                      ),
                    ),
                  ),
                ),
                if (_menuBounds case final bounds?) ...[
                  Positioned.fill(
                    child: ModalBarrier(
                      onDismiss: _closeMenu,
                      semanticsLabel: '关闭文章菜单',
                    ),
                  ),
                  Positioned.fromRect(rect: bounds, child: _buildMenu(colors)),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildContent(
    MoonRssArticleColors c,
    Set<String>? readLinks, {
    required bool readError,
    required bool narrow,
    required double inset,
    required double gutter,
  }) {
    final provider = widget.provider;
    final articles = provider.articles;
    const pageSize = RssArticleListLayout.pageSize;
    final pageCount = math.max(1, (articles.length + pageSize - 1) ~/ pageSize);
    final page = math.min(_page, pageCount - 1);
    final start = page * pageSize;
    final end = math.min(start + pageSize, articles.length);
    final unread = readLinks == null
        ? null
        : articles.where((article) => !readLinks.contains(article.link)).length;

    return CustomScrollView(
      controller: _scroll,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: inset, vertical: 10),
            child: _toolbar(c, narrow),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset + 12, 29, gutter, 18),
          sliver: SliverToBoxAdapter(
            child: _heading(c, articles.length, unread, readError),
          ),
        ),
        if (provider.isLoadingArticles ||
            provider.articleLoadFailed ||
            articles.isEmpty)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(inset, 0, gutter, 20),
            sliver: SliverToBoxAdapter(child: _status(c)),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(inset, 0, gutter, 20),
            sliver: DecoratedSliver(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: c.surface,
                ),
                borderRadius: BorderRadius.circular(
                  RssArticleListLayout.panelRadius,
                ),
              ),
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverList.separated(
                    itemCount: end - start,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: RssArticleListLayout.rowGap),
                    itemBuilder: (context, index) {
                      final article = articles[start + index];
                      return _ArticleRow(
                        key: ValueKey(article.link),
                        colors: c,
                        article: article,
                        isRead: readLinks?.contains(article.link),
                        selected: _selectedLink == null
                            ? index == 0
                            : article.link == _selectedLink,
                        narrow: narrow,
                        onOpen: _saving ? null : () => _openArticle(article),
                        onMore: _saving || readLinks == null
                            ? null
                            : (anchor, focus) =>
                                  _showArticleMenu(anchor, focus, article),
                      );
                    },
                  ),
                  if (pageCount > 1)
                    SliverToBoxAdapter(child: _pagination(c, page, pageCount)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _toolbar(MoonRssArticleColors c, bool narrow) {
    final buttons = [
      _ArticleButton(
        colors: c,
        icon: AppIcons.back,
        label: '返回源列表',
        tooltip: '返回',
        onPressed: widget.onBack,
      ),
      _ArticleButton(
        colors: c,
        icon: AppIcons.refresh,
        label: widget.provider.isLoading ? '正在刷新' : '刷新',
        background: c.toolbarBacking,
        onPressed:
            widget.provider.isLoading || widget.provider.isLoadingArticles
            ? null
            : widget.onRefresh,
      ),
      _ArticleButton(
        colors: c,
        icon: AppIcons.multiSelect,
        label: '已读记录管理',
        focusNode: _managementFocus,
        onAnchoredPressed: _saving ? null : _showManagementMenu,
      ),
    ];
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: RssArticleListLayout.toolbarHeight - 20,
      ),
      child: narrow
          ? Wrap(spacing: 8, runSpacing: 8, children: buttons)
          : Row(
              children: [
                buttons[0],
                const SizedBox(width: 12),
                Expanded(
                  child: Row(
                    children: [
                      Icon(AppIcons.subscriptions, size: 18, color: c.ink),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          widget.sourceName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.ink,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                buttons[1],
                const SizedBox(width: 12),
                buttons[2],
              ],
            ),
    );
  }

  Widget _heading(
    MoonRssArticleColors c,
    int total,
    int? unread,
    bool readError,
  ) {
    final counts = '共 $total 篇';
    return Padding(
      padding: const EdgeInsets.only(top: 1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(AppIcons.subscriptions, size: 31, color: c.ink),
              const SizedBox(width: 13),
              Expanded(
                child: Text(
                  widget.sourceName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.ink,
                    fontSize: 32,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
          if (widget.sourceName != widget.sourceUrl) ...[
            const SizedBox(height: 9),
            Text(
              widget.sourceUrl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.secondary, fontSize: 17),
            ),
          ],
          const SizedBox(height: 23),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.line)),
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 13),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  unread != null
                      ? '$counts · 未读 $unread 篇'
                      : readError
                      ? '$counts · 无法读取已读记录'
                      : counts,
                  style: TextStyle(
                    color: c.secondary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _status(MoonRssArticleColors c) {
    final provider = widget.provider;
    final error = provider.articleLoadFailed;
    return Container(
      alignment: Alignment.center,
      constraints: const BoxConstraints(minHeight: 165),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: c.surface,
        ),
        borderRadius: BorderRadius.circular(RssArticleListLayout.panelRadius),
        border: Border.all(color: c.edge),
      ),
      child: provider.isLoadingArticles || (provider.isLoading && !error)
          ? CircularProgressIndicator(color: c.ink, semanticsLabel: '正在加载文章')
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  error ? AppIcons.warning : AppIcons.file,
                  color: c.secondary,
                  size: 30,
                ),
                const SizedBox(height: 10),
                Text(
                  error ? '加载文章失败' : '暂无文章',
                  style: TextStyle(color: c.ink, fontSize: 17),
                ),
                const SizedBox(height: 10),
                _ArticleButton(
                  colors: c,
                  icon: AppIcons.refresh,
                  label: error ? '重试' : '刷新',
                  onPressed: error
                      ? () => provider.loadArticles(widget.sourceUrl)
                      : widget.onRefresh,
                ),
              ],
            ),
    );
  }

  Widget _pagination(MoonRssArticleColors c, int page, int count) {
    // Keep a small set of page targets when a feed contains many entries.
    final start = (page - 1).clamp(0, math.max(0, count - 3)).toInt();
    final end = math.min(start + 3, count);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          IconButton(
            tooltip: '上一页',
            color: c.ink,
            onPressed: page == 0 ? null : () => _goToPage(page - 1),
            icon: const Icon(AppIcons.readerPrevious, size: 18),
          ),
          for (var i = start; i < end; i++)
            Semantics(
              selected: i == page,
              child: TextButton(
                style: _articleButtonStyle(
                  c,
                  background: i == page ? c.selected : Colors.transparent,
                  border: i == page ? c.selectedEdge : Colors.transparent,
                  radius: 9,
                  minSize: const Size(36, 36),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                ),
                onPressed: () => _goToPage(i),
                child: Text('${i + 1}', semanticsLabel: '第 ${i + 1} 页'),
              ),
            ),
          IconButton(
            tooltip: '下一页',
            color: c.ink,
            onPressed: page == count - 1 ? null : () => _goToPage(page + 1),
            icon: const Icon(AppIcons.forward, size: 18),
          ),
          Text(
            '共 $count 页',
            style: TextStyle(color: c.secondary, fontSize: 15),
          ),
        ],
      ),
    );
  }

  void _showManagementMenu(BuildContext anchor) {
    _showMenu(anchor, _managementFocus, [
      _ArticleMenuAction(
        AppIcons.statsClearTime,
        '清空本源已读记录',
        () => _confirmClear(all: false),
      ),
      _ArticleMenuAction(
        AppIcons.statsPurge,
        '清空全部已读记录',
        () => _confirmClear(all: true),
      ),
    ]);
  }

  void _showArticleMenu(
    BuildContext anchor,
    FocusNode focus,
    RssArticle article,
  ) {
    final provider = widget.provider;
    _showMenu(anchor, focus, [
      _ArticleMenuAction(
        AppIcons.selected,
        '标记已读',
        () => _saveReadStatus(
          () => provider.markAsRead(article.origin, article.link),
          notice: '已标记为已读',
        ),
      ),
      _ArticleMenuAction(
        AppIcons.reset,
        '标记未读',
        () => _saveReadStatus(
          () => provider.markAsUnread(article.origin, article.link),
          notice: '已标记为未读',
        ),
      ),
    ], selectedLink: article.link);
  }

  Widget _buildMenu(MoonRssArticleColors c) {
    final radius = BorderRadius.circular(RssArticleListLayout.menuRadius);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: c.menu,
        ),
        border: Border.all(color: c.menuEdge),
        borderRadius: radius,
      ),
      child: FocusScope(
        node: _menuFocus,
        child: Material(
          color: Colors.transparent,
          clipBehavior: Clip.antiAlias,
          borderRadius: radius,
          child: ListView(
            primary: false,
            padding: const EdgeInsets.all(7),
            children: [
              for (final (index, action) in _menuActions.indexed)
                TextButton(
                  autofocus: index == 0,
                  style: TextButton.styleFrom(
                    foregroundColor: c.menuInk,
                    overlayColor: c.menuHover,
                    alignment: Alignment.centerLeft,
                    minimumSize: const Size(0, 43),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () {
                    _closeMenu();
                    action.run();
                  },
                  child: Row(
                    children: [
                      Icon(action.icon, size: 18),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          action.label,
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArticleRow extends StatefulWidget {
  const _ArticleRow({
    super.key,
    required this.colors,
    required this.article,
    required this.isRead,
    required this.selected,
    required this.narrow,
    required this.onOpen,
    required this.onMore,
  });

  final MoonRssArticleColors colors;
  final RssArticle article;
  final bool? isRead;
  final bool selected;
  final bool narrow;
  final VoidCallback? onOpen;
  final void Function(BuildContext, FocusNode)? onMore;

  @override
  State<_ArticleRow> createState() => _ArticleRowState();
}

class _ArticleRowState extends State<_ArticleRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final article = widget.article;
    final narrow = widget.narrow;
    final width = narrow ? 66.0 : RssArticleListLayout.thumbnailWidth;
    final height = narrow ? 48.0 : RssArticleListLayout.thumbnailHeight;
    final status = _ArticleMeta(
      colors: c,
      isRead: widget.isRead,
      pubDate: article.pubDate,
      narrow: narrow,
    );
    final fallback = ColoredBox(
      color: c.idle,
      child: Center(child: Icon(AppIcons.file, color: c.secondary, size: 25)),
    );
    final title = TextSanitizer.displayText(article.title);
    final summary = TextSanitizer.displayText(article.description ?? '');
    final radius = BorderRadius.circular(RssArticleListLayout.rowRadius);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            c.rowBacking,
            widget.selected
                ? (_hovered ? c.selectedHover : c.selected)
                : c.list,
          ),
          borderRadius: radius,
          border: Border.all(
            color: widget.selected
                ? c.selectedEdge
                : (_hovered ? c.line : Colors.transparent),
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  selected: widget.selected,
                  child: InkWell(
                    borderRadius: radius,
                    focusColor: c.focus.withValues(alpha: .25),
                    hoverColor: Colors.transparent,
                    onTap: widget.onOpen,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: RssArticleListLayout.rowHeight,
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(narrow ? 8 : 16, 8, 0, 8),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: width,
                                height: height,
                                child: article.image?.trim().isNotEmpty == true
                                    ? CachedNetworkImage(
                                        imageUrl: article.image!.trim(),
                                        fit: BoxFit.cover,
                                        placeholder: (_, _) => fallback,
                                        errorWidget: (_, _, _) => fallback,
                                      )
                                    : fallback,
                              ),
                            ),
                            SizedBox(width: narrow ? 8 : 20),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Tooltip(
                                    message: title,
                                    child: Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: widget.isRead == true
                                            ? c.secondary
                                            : c.ink,
                                        fontSize: narrow ? 16 : 19,
                                        fontWeight: widget.isRead == true
                                            ? FontWeight.w500
                                            : FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (summary.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      summary,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.secondary,
                                        fontSize: narrow ? 13 : 15,
                                      ),
                                    ),
                                  ],
                                  if (narrow) ...[
                                    const SizedBox(height: 4),
                                    status,
                                  ],
                                ],
                              ),
                            ),
                            if (!narrow) ...[
                              const SizedBox(width: 12),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 110,
                                ),
                                child: status,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(
                  left: narrow ? 3 : 12,
                  right: narrow ? 5 : 13,
                ),
                child: _ArticleMenuButton(
                  colors: c,
                  title: title,
                  onPressed: widget.onMore,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArticleMeta extends StatelessWidget {
  const _ArticleMeta({
    required this.colors,
    required this.isRead,
    required this.pubDate,
    required this.narrow,
  });

  final MoonRssArticleColors colors;
  final bool? isRead;
  final int pubDate;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      direction: narrow ? Axis.horizontal : Axis.vertical,
      crossAxisAlignment: narrow
          ? WrapCrossAlignment.center
          : WrapCrossAlignment.start,
      spacing: 7,
      runSpacing: 4,
      children: [
        if (isRead case final read?)
          Container(
            constraints: const BoxConstraints(minWidth: 54),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: read ? colors.idle : colors.unread,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                read ? '已读' : '未读',
                style: TextStyle(
                  color: read ? colors.ink : colors.onUnread,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        if (pubDate > 0 && pubDate <= 8640000000000000)
          Text(
            _dateLabel(pubDate),
            style: TextStyle(color: colors.secondary, fontSize: 14),
          ),
      ],
    );
  }

  String _dateLabel(int milliseconds) {
    final date = DateTime.fromMillisecondsSinceEpoch(milliseconds);
    final today = DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    String pad(int n) => n.toString().padLeft(2, '0');
    final time = '${pad(date.hour)}:${pad(date.minute)}';
    if (DateUtils.isSameDay(date, today)) return '今天 $time';
    if (DateUtils.isSameDay(date, yesterday)) return '昨天 $time';
    return '${pad(date.month)}-${pad(date.day)} $time';
  }
}

class _ArticleMenuButton extends StatefulWidget {
  const _ArticleMenuButton({
    required this.colors,
    required this.title,
    required this.onPressed,
  });

  final MoonRssArticleColors colors;
  final String title;
  final void Function(BuildContext, FocusNode)? onPressed;

  @override
  State<_ArticleMenuButton> createState() => _ArticleMenuButtonState();
}

class _ArticleMenuButtonState extends State<_ArticleMenuButton> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    focusNode: _focus,
    tooltip: '文章操作',
    style: _articleButtonStyle(
      widget.colors,
      background: Colors.transparent,
      border: Colors.transparent,
      radius: 9,
      minSize: const Size.square(RssArticleListLayout.actionSize),
      padding: EdgeInsets.zero,
    ),
    onPressed: widget.onPressed == null
        ? null
        : () => widget.onPressed!(context, _focus),
    icon: Icon(AppIcons.readerMore, size: 21, semanticLabel: widget.title),
  );
}

class _ArticleButton extends StatelessWidget {
  const _ArticleButton({
    required this.colors,
    required this.icon,
    required this.label,
    this.onPressed,
    this.tooltip,
    this.background,
    this.focusNode,
    this.onAnchoredPressed,
  });

  final MoonRssArticleColors colors;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? background;
  final FocusNode? focusNode;
  final ValueChanged<BuildContext>? onAnchoredPressed;

  @override
  Widget build(BuildContext context) {
    final button = TextButton.icon(
      focusNode: focusNode,
      style: _articleButtonStyle(
        colors,
        background: background ?? colors.idle,
        border: colors.line,
        radius: 22,
        minSize: const Size(0, RssArticleListLayout.actionSize),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      ),
      onPressed: onAnchoredPressed == null
          ? onPressed
          : () => onAnchoredPressed!(context),
      icon: Icon(icon, size: 17),
      label: Text(
        label,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

ButtonStyle _articleButtonStyle(
  MoonRssArticleColors c, {
  required Color background,
  required Color border,
  required double radius,
  required Size minSize,
  required EdgeInsets padding,
}) =>
    TextButton.styleFrom(
      foregroundColor: c.ink,
      disabledForegroundColor: c.secondary.withValues(alpha: .55),
      backgroundColor: background,
      overlayColor: c.hover,
      minimumSize: minSize,
      padding: padding,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
      ),
    ).copyWith(
      side: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? BorderSide(color: c.focus, width: 2)
            : BorderSide(
                color: states.contains(WidgetState.hovered) ? c.edge : border,
              ),
      ),
    );

class _ArticleMenuAction {
  const _ArticleMenuAction(this.icon, this.label, this.run);

  final IconData icon;
  final String label;
  final VoidCallback run;
}

class _ArticleMenuClipper extends CustomClipper<Path> {
  const _ArticleMenuClipper(this.bounds);

  final Rect? bounds;

  @override
  Path getClip(Size size) {
    final path = Path()..addRect(Offset.zero & size);
    final cutout = bounds;
    if (cutout == null) return path;
    return Path.combine(
      PathOperation.difference,
      path,
      Path()..addRRect(
        RRect.fromRectAndRadius(
          cutout,
          const Radius.circular(RssArticleListLayout.menuRadius),
        ),
      ),
    );
  }

  @override
  bool shouldReclip(_ArticleMenuClipper oldClipper) =>
      oldClipper.bounds != bounds;
}

class _ClearReadDialog extends StatelessWidget {
  const _ClearReadDialog({required this.sourceName, required this.all});

  final String sourceName;
  final bool all;

  @override
  Widget build(BuildContext context) {
    final title = all ? '清空全部已读记录' : '清空本源已读记录';
    final message = all ? '确定要清空所有 RSS 源的已读记录吗？' : '确定要清空「$sourceName」的已读记录吗？';
    return Dialog(
      alignment: Alignment.bottomRight,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.fromLTRB(16, 16, 31, 32),
      constraints: const BoxConstraints(
        maxWidth: RssArticleListLayout.confirmationWidth,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: MoonRssArticleColors.confirmSurface,
          ),
          border: Border.all(color: Colors.white),
          borderRadius: BorderRadius.circular(
            RssArticleListLayout.confirmationRadius,
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(17, 17, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 29,
                    height: 29,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: MoonRssArticleColors.confirmWarning,
                    ),
                    child: const Text(
                      '!',
                      style: TextStyle(
                        color: MoonRssArticleColors.onConfirmWarning,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: MoonRssArticleColors.confirmInk,
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(39, 10, 0, 15),
                child: Text(
                  '$message\n此操作不可撤销。',
                  style: const TextStyle(
                    color: MoonRssArticleColors.confirmInk,
                    fontSize: 15,
                    height: 1.55,
                  ),
                ),
              ),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 10,
                overflowSpacing: 8,
                children: [
                  _action(context, '取消', confirm: false),
                  _action(context, '确定', confirm: true),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _action(BuildContext context, String label, {required bool confirm}) {
    return TextButton(
      autofocus: !confirm,
      onPressed: () => Navigator.pop(context, confirm),
      style: TextButton.styleFrom(
        foregroundColor: confirm
            ? Colors.white
            : MoonRssArticleColors.confirmInk,
        backgroundColor: confirm
            ? MoonRssArticleColors.confirmAction
            : MoonRssArticleColors.confirmCancel,
        minimumSize: const Size(117, 42),
        side: BorderSide(
          color: confirm
              ? MoonRssArticleColors.confirmAction
              : MoonRssArticleColors.confirmLine,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    );
  }
}
