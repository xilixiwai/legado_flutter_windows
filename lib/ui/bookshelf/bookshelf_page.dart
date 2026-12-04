import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../providers/bookshelf_provider.dart';
import '../../providers/read_config_provider.dart';
import '../../providers/book_source_provider.dart';
import '../../data/dao/book_dao.dart';
import '../../data/dao/book_group_dao.dart';
import '../../data/database/app_database.dart' hide Book, BookGroup, BookSource;
import '../../data/entities/book.dart';
import '../../data/entities/book_group.dart';
import '../../data/entities/book_source.dart';
import '../../utils/logger.dart';
import '../../utils/source_url_utils.dart';
import '../../utils/source_type_utils.dart';
import '../book_info/book_info_page.dart';
import '../book_info/chapter_list_page.dart';
import '../reader/manga_reader_page.dart';
import '../reader/read_page.dart';
import '../reader/video_player_page.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../widgets/source_decoded_image.dart';
import 'book_card_surface.dart';
import 'liquid_study_book_card.dart';
import '../theme/optical_chrome.dart';
import '../theme/moon_theme.dart';
import '../theme/moon_shelf_search.dart';
import 'moon_book_card.dart';
import 'moon_reading_summary.dart';

class BookshelfPage extends StatefulWidget {
  const BookshelfPage({super.key, this.searchController});
  final TextEditingController? searchController;

  @override
  State<BookshelfPage> createState() => _BookshelfPageState();
}

class _BookshelfPageState extends State<BookshelfPage> {
  // 多选模式状态
  bool _isSelectionMode = false;
  final _scroll = ScrollController();
  final _ownSearchFocus = FocusNode();
  MoonShelfSearchState? _moonSearch;
  FocusNode get _searchFocus => _moonSearch?.focus ?? _ownSearchFocus;
  late final _ownSearch = TextEditingController();
  TextEditingController get _search =>
      _moonSearch?.controller ?? widget.searchController ?? _ownSearch;
  final Set<String> _selectedUrls = {};
  BookshelfProvider? _bookshelfProvider;
  bool? _wasActive;
  String? _previousShelfLayout;

  void _scheduleVisibilityChange(BookshelfProvider provider, bool isActive) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !identical(_bookshelfProvider, provider) ||
          TickerMode.valuesOf(context).enabled != isActive) {
        return;
      }
      if (isActive) {
        provider.onBookshelfVisible();
      } else {
        provider.onBookshelfHidden();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final search = MoonShelfSearchScope.maybeOf(context)?.search;
    if (!identical(_moonSearch, search)) {
      if (_moonSearch?.onEscape == _escapeMoonSearch) {
        _moonSearch?.onEscape = null;
      }
      _moonSearch = search;
      search?.onEscape = _escapeMoonSearch;
    }
    final shelfLayout = MoonThemeTokens.maybeOf(context) != null
        ? 'moon'
        : Theme.of(context).extension<LiquidStudyColors>() != null
        ? 'optical'
        : 'standard';
    if (_previousShelfLayout != null &&
        shelfLayout != _previousShelfLayout &&
        _scroll.hasClients) {
      final offset = _scroll.offset;
      // The two themes use different chrome; restore after the new viewport lays out.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.jumpTo(offset.clamp(0.0, _scroll.position.maxScrollExtent));
        }
      });
    }
    _previousShelfLayout = shelfLayout;
    final provider = context.read<BookshelfProvider>();
    if (!identical(_bookshelfProvider, provider)) {
      _bookshelfProvider?.onBookshelfHidden();
      _bookshelfProvider = provider;
      _wasActive = null;
    }

    final isActive = TickerMode.valuesOf(context).enabled;
    if (_wasActive == isActive) return;

    _wasActive = isActive;
    // Provider 刷新会通知依赖者，不能在依赖变更导致的 build 阶段同步触发。
    _scheduleVisibilityChange(provider, isActive);
  }

  @override
  void dispose() {
    _bookshelfProvider?.onBookshelfHidden();
    _scroll.dispose();
    if (_moonSearch?.onEscape == _escapeMoonSearch) {
      _moonSearch?.onEscape = null;
    }
    _ownSearchFocus.dispose();
    _ownSearch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<BookshelfProvider>(
      key: const PageStorageKey('bookshelf-scroll'),
      builder: (context, provider, child) {
        final background = context.watch<ReadConfigProvider>().appBackground;
        final copyBacking =
            background.userImagePath != null || background.dim < 0;
        if (provider.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (MoonThemeTokens.maybeOf(context) != null) {
          return _buildMoonShelf(provider, copyBacking: copyBacking);
        }
        if (Theme.of(context).extension<LiquidStudyColors>() != null) {
          return _buildOpticalShelf(provider);
        }
        return Column(
          children: [
            _buildGroupBar(provider),
            SizedBox(
              height: 2,
              child: provider.isRefreshing
                  ? const LinearProgressIndicator(minHeight: 2)
                  : const SizedBox.shrink(),
            ),
            Expanded(
              child: provider.books.isEmpty
                  ? _buildEmptyView()
                  : _buildBookList(provider),
            ),
            if (_isSelectionMode) _buildSelectionInfoBar(provider),
          ],
        );
      },
    );
  }

  Widget _buildMoonShelf(
    BookshelfProvider provider, {
    required bool copyBacking,
  }) {
    final c = MoonThemeTokens.of(context);
    final captionSearch =
        MoonShelfSearchScope.maybeOf(context)?.inCaption ?? false;
    final candidates =
        provider.books.where((book) => book.durChapterTime > 0).toList()
          ..sort((a, b) => b.durChapterTime.compareTo(a.durChapterTime));
    final continuing = candidates.firstOrNull;
    void search(String value) {
      provider.setSearchKeyword(value.trim());
      setState(() {});
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            _searchFocus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.escape): _escapeMoonSearch,
      },
      child: Focus(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < 650;
            final padding = narrow ? 16.0 : 28.0;
            final columns = ((constraints.maxWidth - padding * 2 + 22) / 158)
                .floor()
                .clamp(1, provider.gridColumnCount)
                .toInt();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!captionSearch)
                  Padding(
                    padding: EdgeInsets.fromLTRB(padding, 18, padding, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: _moonSearch != null
                              ? MoonShelfSearch(search: _moonSearch!)
                              : TextField(
                                  controller: _search,
                                  focusNode: _searchFocus,
                                  decoration: InputDecoration(
                                    hintText: '搜索书名或作者…',
                                    fillColor: c.searchGlass(context),
                                    prefixIcon: const Icon(
                                      AppIcons.search,
                                      size: 21,
                                    ),
                                    suffixIcon: _search.text.isEmpty
                                        ? null
                                        : IconButton(
                                            tooltip: '清空搜索',
                                            icon: const Icon(AppIcons.close),
                                            onPressed: () {
                                              _search.clear();
                                              search('');
                                            },
                                          ),
                                  ),
                                  onChanged: search,
                                ),
                        ),
                        const SizedBox(width: 8),
                        const MoonShelfActions(),
                      ],
                    ),
                  ),
                SizedBox(
                  height: 3,
                  child: provider.isRefreshing
                      ? const LinearProgressIndicator(minHeight: 2)
                      : null,
                ),
                Expanded(
                  child: CustomScrollView(
                    key: const ValueKey('moon-shelf-scroll'),
                    controller: _scroll,
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            padding,
                            narrow ? 28 : 44,
                            padding,
                            26,
                          ),
                          child: MoonCopyScrim(
                            key: const ValueKey('moon-hero-copy'),
                            enabled: copyBacking,
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '在书中，\n遇见更大的世界',
                                  style: TextStyle(
                                    fontSize: narrow ? 27 : 36,
                                    height: 1.4,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.4,
                                    color: c.ink,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  '阅读，是一场永不落幕的旅行',
                                  style: TextStyle(
                                    fontSize: narrow ? 13 : 16,
                                    color: c.muted,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 14,
                                  runSpacing: 10,
                                  children: [
                                    FilledButton.icon(
                                      key: const ValueKey('moon-continue'),
                                      onPressed: continuing == null
                                          ? null
                                          : () => _openBook(continuing),
                                      icon: const Icon(AppIcons.play, size: 22),
                                      label: const Text('继续阅读'),
                                    ),
                                    Text(
                                      continuing == null
                                          ? '选择一本书，开启新的旅程'
                                          : '《${continuing.name}》${continuing.durChapterTitle?.isNotEmpty == true ? ' · ${continuing.durChapterTitle}' : ''}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: c.muted),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: padding),
                          child: MoonCopyScrim(
                            key: const ValueKey('moon-shelf-heading'),
                            enabled: copyBacking,
                            fadeToScene: false,
                            padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                            child: Row(
                              children: [
                                Container(
                                  width: 3,
                                  height: 18,
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    color: c.accent,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    _isSelectionMode
                                        ? '已选择 ${_selectedUrls.length} 本'
                                        : '我的书架',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: c.ink,
                                    ),
                                  ),
                                ),
                                Text(
                                  '共 ${provider.books.length} 本',
                                  style: TextStyle(
                                    color: c.muted,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                PopupMenuButton<BookshelfSort>(
                                  tooltip: '书架排序',
                                  icon: const Icon(AppIcons.sort, size: 20),
                                  onSelected: provider.setSortBy,
                                  itemBuilder: (_) => appPopupMenuEntries([
                                    for (final sort in BookshelfSort.values)
                                      CheckedPopupMenuItem(
                                        value: sort,
                                        checked: provider.sortBy == sort,
                                        child: Text(_sortLabel(sort)),
                                      ),
                                  ]),
                                ),
                                IconButton(
                                  tooltip:
                                      provider.viewMode == BookshelfView.grid
                                      ? '列表视图'
                                      : '网格视图',
                                  icon: Icon(
                                    provider.viewMode == BookshelfView.grid
                                        ? AppIcons.listView
                                        : AppIcons.gridView,
                                    size: 20,
                                  ),
                                  onPressed: () => provider.setViewMode(
                                    provider.viewMode == BookshelfView.grid
                                        ? BookshelfView.list
                                        : BookshelfView.grid,
                                  ),
                                ),
                                IconButton(
                                  key: const ValueKey('moon-multiselect'),
                                  tooltip: _isSelectionMode ? '退出多选' : '多选书籍',
                                  icon: Icon(
                                    _isSelectionMode
                                        ? AppIcons.close
                                        : AppIcons.multiSelect,
                                    size: 20,
                                  ),
                                  onPressed: () => setState(() {
                                    _isSelectionMode = !_isSelectionMode;
                                    if (!_isSelectionMode) {
                                      _selectedUrls.clear();
                                    }
                                  }),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(child: _buildGroupBar(provider)),
                      if (provider.books.isEmpty)
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: 210,
                            child: _buildEmptyView(),
                          ),
                        )
                      else if (provider.viewMode == BookshelfView.list)
                        SliverPadding(
                          padding: EdgeInsets.symmetric(horizontal: padding),
                          sliver: SliverList.builder(
                            itemCount: provider.books.length,
                            itemBuilder: (_, index) =>
                                _buildBookListItem(provider.books[index]),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(padding, 6, padding, 20),
                          sliver: SliverGrid.builder(
                            itemCount: provider.books.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisSpacing: 20,
                                  crossAxisSpacing: 22,
                                  childAspectRatio: .64,
                                ),
                            itemBuilder: (_, index) =>
                                _buildBookGridItem(provider.books[index]),
                          ),
                        ),
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(padding, 12, padding, 24),
                        sliver: const SliverToBoxAdapter(
                          child: MoonReadingSummary(),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isSelectionMode) _buildSelectionInfoBar(provider),
              ],
            );
          },
        ),
      ),
    );
  }

  void _escapeMoonSearch() {
    if (!mounted) return;
    if (_isSelectionMode) {
      _exitSelectionMode();
    } else {
      _search.clear();
      context.read<BookshelfProvider>().setSearchKeyword('');
      setState(() {});
    }
  }

  Widget _buildOpticalShelf(BookshelfProvider provider) {
    final c = LiquidStudyColors.of(context);
    final narrow = MediaQuery.sizeOf(context).width < 760;
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    void search(String value) {
      provider.setSearchKeyword(value.trim());
      setState(() {});
    }

    final selectedGroup = provider.selectedGroupId;
    final extraGroupSelected =
        selectedGroup != BookGroup.idAll && selectedGroup != BookGroup.idLocal;
    final filters = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (id, label, icon) in [
          (BookGroup.idAll, '全部', AppIcons.library),
          (BookGroup.idLocal, '本地', AppIcons.localBook),
        ])
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: OpticalFilterChip(
              key: ValueKey('optical-group-$id'),
              label: label,
              icon: icon,
              selected: selectedGroup == id,
              onTap: () => provider.selectGroup(id),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(left: 6),
          child: Builder(
            builder: (anchor) => OpticalFilterChip(
              key: const ValueKey('optical-groups'),
              label: '分组',
              icon: AppIcons.folder,
              selected: extraGroupSelected,
              onTap: () async {
                final overlay =
                    Overlay.of(anchor).context.findRenderObject()! as RenderBox;
                final box = anchor.findRenderObject()! as RenderBox;
                final result = await showMenu<int>(
                  context: anchor,
                  position: RelativeRect.fromRect(
                    box.localToGlobal(Offset.zero, ancestor: overlay) &
                        box.size,
                    Offset.zero & overlay.size,
                  ),
                  items: appPopupMenuEntries([
                    for (final group in provider.topGroups)
                      CheckedPopupMenuItem(
                        value: group.groupId,
                        checked: selectedGroup == group.groupId,
                        child: Text(group.groupName),
                      ),
                  ]),
                );
                if (result != null && mounted) {
                  await provider.selectGroup(result);
                }
              },
            ),
          ),
        ),
      ],
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            _searchFocus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_isSelectionMode) {
            _exitSelectionMode();
          } else {
            _search.clear();
            search('');
          }
        },
      },
      child: Focus(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OpticalHeader(
              compact: narrow,
              itemCount: provider.books.length,
              selectionMode: _isSelectionMode,
              onToggleBrightness: () {
                final config = context.read<ReadConfigProvider>();
                config.setAppDarkMode(!config.isAppDarkMode);
              },
              onToggleSelection: () => setState(() {
                _isSelectionMode = !_isSelectionMode;
                if (!_isSelectionMode) _selectedUrls.clear();
              }),
            ),
            const SizedBox(height: 12),
            OpticalToolbar(
              narrow: narrow,
              controller: _search,
              focusNode: _searchFocus,
              onChanged: search,
              filters: filters,
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: LiquidStudyLayout.sectionControlHeight * scale,
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            _isSelectionMode
                                ? '已选择 ${_selectedUrls.length} 本'
                                : selectedGroup == BookGroup.idAll
                                ? '全部书籍'
                                : provider.topGroups
                                          .where(
                                            (g) => g.groupId == selectedGroup,
                                          )
                                          .firstOrNull
                                          ?.groupName ??
                                      '全部书籍',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppFontSize.bodySmall,
                              fontWeight: FontWeight.w600,
                              color: c.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${provider.books.length}',
                          style: TextStyle(
                            fontSize: AppFontSize.small,
                            color: c.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_isSelectionMode) ...[
                    IconButton(
                      tooltip: '批量移动到分组',
                      icon: const Icon(AppIcons.folder, size: 16),
                      onPressed: _batchMoveToGroup,
                    ),
                    IconButton(
                      tooltip: '批量删除',
                      icon: const Icon(AppIcons.delete, size: 16),
                      onPressed: () => _batchDelete(provider),
                    ),
                    TextButton(
                      onPressed: () => _toggleSelectAll(provider),
                      child: const Text('全选'),
                    ),
                    TextButton(
                      onPressed: _exitSelectionMode,
                      child: const Text('完成'),
                    ),
                  ] else
                    Builder(
                      builder: (anchor) => TextButton.icon(
                        key: const ValueKey('optical-sort'),
                        onPressed: () async {
                          final overlay =
                              Overlay.of(anchor).context.findRenderObject()!
                                  as RenderBox;
                          final box = anchor.findRenderObject()! as RenderBox;
                          final result = await showMenu<BookshelfSort>(
                            context: anchor,
                            position: RelativeRect.fromRect(
                              box.localToGlobal(
                                    Offset.zero,
                                    ancestor: overlay,
                                  ) &
                                  box.size,
                              Offset.zero & overlay.size,
                            ),
                            items: appPopupMenuEntries([
                              for (final sort in BookshelfSort.values)
                                CheckedPopupMenuItem(
                                  value: sort,
                                  checked: provider.sortBy == sort,
                                  child: Text(_sortLabel(sort)),
                                ),
                            ]),
                          );
                          if (result != null && mounted) {
                            await provider.setSortBy(result);
                          }
                        },
                        icon: const Icon(AppIcons.chapters, size: 14),
                        label: Text(
                          _sortLabel(provider.sortBy),
                          style: const TextStyle(fontSize: AppFontSize.small),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: provider.books.isEmpty
                        ? _buildEmptyView()
                        : provider.viewMode == BookshelfView.list
                        ? _buildBookList(provider)
                        : OpticalBookGrid(
                            gridKey: const ValueKey('shelf-grid'),
                            controller: _scroll,
                            maxColumns: provider.gridColumnCount,
                            itemCount: provider.books.length,
                            itemBuilder: (context, index) =>
                                _buildBookGridItem(provider.books[index]),
                          ),
                  ),
                  if (provider.isRefreshing)
                    const Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: LinearProgressIndicator(minHeight: 2),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _sortLabel(BookshelfSort sort) => switch (sort) {
    BookshelfSort.manual => '手动排序',
    BookshelfSort.lastRead => '最近阅读',
    BookshelfSort.lastAdded => '最近添加',
    BookshelfSort.name => '按书名',
  };

  Widget _buildOpticalCard(Book book) {
    final online = _isOnlineBook(book);
    final status = online
        ? book.latestChapterTitle ?? ''
        : book.totalChapterNum > 0
        ? '已读 ${(book.durChapterIndex / book.totalChapterNum * 100).round()}%'
        : '';
    final item = LiquidStudyItem(book: book, status: status, isOnline: online);
    final fallback = LiquidStudyCover(item: item);
    return LiquidStudyBookCard(
      key: ValueKey('shelf-card-${book.bookUrl}'),
      item: item,
      selected: _selectedUrls.contains(book.bookUrl),
      selectionMode: _isSelectionMode,
      coverWidget: book.coverUrl == null || book.coverUrl!.isEmpty
          ? fallback
          : SourceDecodedImage(
              imageUrl: book.coverUrl!,
              book: book,
              source: _findSourceForBook(book),
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              placeholder: (_) => fallback,
              errorWidget: (_, _) => fallback,
            ),
      onTap: () => _openBook(book),
      onSelect: () => _toggleSelect(book.bookUrl),
      onLongPress: () => _isSelectionMode
          ? _toggleSelect(book.bookUrl)
          : _showBookContextMenu(book),
      onSecondaryTap: () {
        if (!_isSelectionMode) _showBookContextMenu(book);
      },
    );
  }

  // ═══════════════════════════════════════════════════
  // 顶部分组标签栏
  // ═══════════════════════════════════════════════════

  Widget _buildGroupBar(BookshelfProvider provider) {
    final groups = provider.topGroups;
    final selectedId = provider.selectedGroupId;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final layout = AppTheme.layoutOf(context);
    // Liquid 外观下分组条本身透明，筛选 chips 为薄玻璃药丸直接浮在水光背景上；
    // 尺寸、位置与选择行为不变。其他外观保持实底分组条。
    final liquid = theme.extension<AppLiquidTokens>();
    final dark = theme.brightness == Brightness.dark;

    return Container(
      height: 48,
      decoration: liquid == null
          ? BoxDecoration(
              border: Border(
                bottom: BorderSide(color: colorScheme.outlineVariant),
              ),
            )
          : null,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(
          horizontal: layout.pagePadding,
          vertical: 7,
        ),
        itemCount: groups.length,
        separatorBuilder: (_, _) => SizedBox(width: layout.bookGridGap / 2),
        itemBuilder: (context, index) {
          final group = groups[index];
          final isSelected = selectedId == group.groupId;
          return ChoiceChip(
            label: Text(
              group.groupName,
              style: TextStyle(
                fontSize: 13,
                color: liquid == null
                    ? null
                    : isSelected
                    ? (dark ? const Color(0xFFA9DFEC) : const Color(0xFF0A4E66))
                    : colorScheme.onSurfaceVariant,
              ),
            ),
            selected: isSelected,
            onSelected: (selected) {
              if (!isSelected) {
                provider.selectGroup(group.groupId);
              }
            },
            avatar: liquid == null
                ? Icon(_getGroupIcon(group), size: 16)
                : Icon(
                    _getGroupIcon(group),
                    size: 16,
                    color: isSelected
                        ? (dark
                              ? const Color(0xFFA9DFEC)
                              : const Color(0xFF0A4E66))
                        : colorScheme.onSurfaceVariant,
                  ),
            visualDensity: VisualDensity.compact,
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            backgroundColor: liquid?.chipIdleFill,
            selectedColor: liquid?.chipSelectedFill,
            side: liquid == null
                ? null
                : BorderSide(
                    color: isSelected
                        ? colorScheme.primary.withValues(alpha: .45)
                        : liquid.chipIdleBorder,
                  ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(layout.controlRadius),
            ),
          );
        },
      ),
    );
  }

  IconData _getGroupIcon(BookGroup group) {
    if (group.groupId == BookGroup.idAll) {
      return AppIcons.library;
    }
    if (group.groupId == BookGroup.idLocal) {
      return AppIcons.localBook;
    }
    if (group.groupId == BookGroup.idAudio) {
      return AppIcons.audioBook;
    }
    if (group.groupId == BookGroup.idOnlineUngrouped) {
      return AppIcons.onlineBook;
    }
    if (group.groupId == BookGroup.idLocalUngrouped) {
      return AppIcons.missingFolder;
    }
    if (group.groupId == BookGroup.idUpdateFailed) {
      return AppIcons.warning;
    }
    return AppIcons.folder;
  }

  // ═══════════════════════════════════════════════════
  // 右侧书籍列表
  // ═══════════════════════════════════════════════════

  Widget _buildEmptyView() {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(AppIcons.library, size: 64, color: colorScheme.onSurfaceVariant),
          const SizedBox(height: 16),
          Text(
            '书架空空如也',
            style: TextStyle(fontSize: 18, color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Text(
            '使用“导入书籍”添加本地书籍',
            style: TextStyle(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildBookList(BookshelfProvider provider) {
    final layout = AppTheme.layoutOf(context);
    if (provider.viewMode == BookshelfView.grid) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final contentWidth = (constraints.maxWidth - layout.pagePadding * 2)
              .clamp(0.0, double.infinity);
          final maxColumnsByWidth =
              ((contentWidth + layout.bookGridGap) /
                      (BookshelfGrid.minItemWidth + layout.bookGridGap))
                  .floor()
                  .clamp(1, provider.gridColumnCount)
                  .toInt();

          return GridView.builder(
            controller: _scroll,
            padding: EdgeInsets.all(layout.pagePadding),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: maxColumnsByWidth,
              childAspectRatio: BookshelfGrid.aspectRatio,
              crossAxisSpacing: layout.bookGridGap,
              mainAxisSpacing: layout.bookGridGap,
            ),
            itemCount: provider.books.length,
            itemBuilder: (context, index) {
              final book = provider.books[index];
              return _buildBookGridItem(book);
            },
          );
        },
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: EdgeInsets.symmetric(
        horizontal: layout.pagePadding,
        vertical: layout.bookGridGap / 2,
      ),
      itemCount: provider.books.length,
      itemBuilder: (context, index) {
        return _buildBookListItem(provider.books[index]);
      },
    );
  }

  Widget _buildBookListItem(Book book) {
    final isSelected = _selectedUrls.contains(book.bookUrl);
    final isOnline = _isOnlineBook(book);
    final colorScheme = Theme.of(context).colorScheme;
    final layout = AppTheme.layoutOf(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 0),
      color: isSelected ? colorScheme.secondaryContainer : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(layout.bookCardRadius),
        side: BorderSide(
          color: isSelected ? colorScheme.primary : colorScheme.outlineVariant,
          width: isSelected ? 2 : 1,
        ),
      ),
      child: GestureDetector(
        onSecondaryTap: () {
          if (!_isSelectionMode) {
            _showBookContextMenu(book);
          }
        },
        child: ListTile(
          leading: Stack(
            children: [
              _buildBookCover(book),
              if (_isSelectionMode)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Icon(
                    isSelected ? AppIcons.selected : AppIcons.unselected,
                    size: 18,
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  book.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              if (_isMangaBook(book))
                Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(layout.controlRadius),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        AppIcons.imageBook,
                        size: 12,
                        color: colorScheme.onTertiaryContainer,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '漫画',
                        style: TextStyle(
                          fontSize: 10,
                          color: colorScheme.onTertiaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              if (isOnline)
                Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(layout.controlRadius),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        AppIcons.onlineBook,
                        size: 12,
                        color: colorScheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '在线',
                        style: TextStyle(
                          fontSize: 10,
                          color: colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                book.author.isNotEmpty ? book.author : '未知作者',
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
              if (book.latestChapterTitle != null)
                Text(
                  '最新: ${book.latestChapterTitle}',
                  style: TextStyle(color: colorScheme.secondary, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              if (book.durChapterTitle != null)
                Text(
                  '读到: ${book.durChapterTitle}',
                  style: TextStyle(color: colorScheme.tertiary, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
          trailing: PopupMenuButton<String>(
            icon: const Icon(AppIcons.more),
            tooltip: '更多选项',
            onSelected: (action) => _handleBookAction(action, book),
            itemBuilder: (context) => appPopupMenuEntries([
              const PopupMenuItem(value: 'detail', child: Text('书籍详情')),
              const PopupMenuItem(value: 'chapters', child: Text('目录')),
              const PopupMenuItem(value: 'group', child: Text('管理分组')),
              const PopupMenuItem(value: 'delete', child: Text('删除')),
            ]),
          ),
          onTap: () {
            if (_isSelectionMode) {
              _toggleSelect(book.bookUrl);
            } else {
              _openBook(book);
            }
          },
          onLongPress: () {
            if (!_isSelectionMode) {
              _showBookContextMenu(book);
            }
          },
        ),
      ),
    );
  }

  Widget _buildBookCover(
    Book book, {
    double width = 45,
    double height = 65,
    BorderRadius borderRadius = const BorderRadius.all(Radius.circular(4)),
  }) {
    final hasCover = book.coverUrl != null && book.coverUrl!.isNotEmpty;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: borderRadius,
      ),
      clipBehavior: Clip.antiAlias,
      child: hasCover
          ? SourceDecodedImage(
              imageUrl: book.coverUrl!,
              book: book,
              source: _findSourceForBook(book),
              fit: BoxFit.cover,
              placeholder: (context) => _buildCoverPlaceholder(book),
              errorWidget: (context, error) => _buildCoverPlaceholder(book),
            )
          : _buildCoverPlaceholder(book),
    );
  }

  Widget _buildCoverPlaceholder(Book book) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      color: colorScheme.surfaceContainerHighest,
      child: Center(
        child: Text(
          book.name.isNotEmpty ? book.name[0] : '?',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  /// 网格卡片底部状态信息
  Widget _buildGridStatusInfo(Book book, bool isOnline) {
    String? text;
    if (isOnline) {
      // 在线书籍：显示最新章节
      if (book.latestChapterTitle != null &&
          book.latestChapterTitle!.isNotEmpty) {
        text = book.latestChapterTitle!;
      }
    } else {
      // 本地书籍：显示阅读进度
      if (book.totalChapterNum > 0) {
        final progress = (book.durChapterIndex / book.totalChapterNum * 100)
            .round();
        text = '已读 $progress%';
      }
    }

    if (text == null) return const SizedBox.shrink();
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 10, color: colorScheme.onSurfaceVariant),
      ),
    );
  }

  /// 判断是否为在线书籍（bookUrl 以 http:// 或 https:// 开头）
  bool _isOnlineBook(Book book) {
    return book.bookUrl.startsWith('http://') ||
        book.bookUrl.startsWith('https://');
  }

  /// 判断是否为漫画书籍（type == 64 表示图片类型）
  bool _isMangaBook(Book book) {
    return book.type == 64; // BookType.image = 64
  }

  BookSource? _findSourceForBook(Book book) {
    if (book.origin == AppConstants.localOrigin ||
        book.origin == AppConstants.localBookOrigin) {
      return null;
    }
    final sourceProvider = context.read<BookSourceProvider>();
    return SourceUrlUtils.findByOrigin(
      sourceProvider.sources,
      book.origin,
      (s) => s.bookSourceUrl,
    );
  }

  Widget _buildBookGridItem(Book book) {
    if (MoonThemeTokens.maybeOf(context) != null) {
      return MoonBookCard(
        key: ValueKey('shelf-card-${book.bookUrl}'),
        book: book,
        cover: _buildBookCover(
          book,
          width: double.infinity,
          height: double.infinity,
          borderRadius: BorderRadius.circular(12),
        ),
        selected: _selectedUrls.contains(book.bookUrl),
        selectionMode: _isSelectionMode,
        online: _isOnlineBook(book),
        manga: _isMangaBook(book),
        onTap: () =>
            _isSelectionMode ? _toggleSelect(book.bookUrl) : _openBook(book),
        onSelect: () => _isSelectionMode
            ? _toggleSelect(book.bookUrl)
            : _enterSelectionMode(book.bookUrl),
        onLongPress: () => _isSelectionMode
            ? _toggleSelect(book.bookUrl)
            : _showBookContextMenu(book),
        onSecondaryTap: () {
          if (!_isSelectionMode) _showBookContextMenu(book);
        },
      );
    }
    if (Theme.of(context).extension<LiquidStudyColors>() != null) {
      return _buildOpticalCard(book);
    }
    final isSelected = _selectedUrls.contains(book.bookUrl);
    final isOnline = _isOnlineBook(book);
    final colorScheme = Theme.of(context).colorScheme;
    final layout = AppTheme.layoutOf(context);
    return BookCardSurface(
      key: ValueKey('shelf-card-${book.bookUrl}'),
      selected: isSelected,
      onTap: () {
        if (_isSelectionMode) {
          _toggleSelect(book.bookUrl);
        } else {
          _openBook(book);
        }
      },
      onLongPress: () {
        if (_isSelectionMode) {
          _toggleSelect(book.bookUrl);
        } else {
          _showBookContextMenu(book);
        }
      },
      onSecondaryTap: () {
        if (!_isSelectionMode) {
          _showBookContextMenu(book);
        }
      },
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildBookCover(
                  book,
                  width: double.infinity,
                  height: double.infinity,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(layout.bookCardRadius),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Tooltip(
                      message: book.name,
                      triggerMode: TooltipTriggerMode.manual,
                      child: Text(
                        book.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    if (book.author.isNotEmpty)
                      Text(
                        book.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    _buildGridStatusInfo(book, isOnline),
                  ],
                ),
              ),
            ],
          ),
          // 在线书籍显示云图标标识
          if (isOnline && !_isSelectionMode)
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: colorScheme.inverseSurface.withValues(alpha: 0.84),
                  borderRadius: BorderRadius.circular(layout.controlRadius),
                ),
                child: Icon(
                  AppIcons.onlineBook,
                  size: 14,
                  color: colorScheme.onInverseSurface,
                ),
              ),
            ),
          // 漫画书籍显示图片图标标识
          if (_isMangaBook(book) && !_isSelectionMode)
            Positioned(
              top: 4,
              right: isOnline ? 28 : 4,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: colorScheme.tertiaryContainer.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(layout.controlRadius),
                ),
                child: Icon(
                  AppIcons.imageBook,
                  size: 14,
                  color: colorScheme.onTertiaryContainer,
                ),
              ),
            ),
          if (_isSelectionMode)
            Positioned(
              top: 4,
              right: 4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isSelected ? AppIcons.selected : AppIcons.unselected,
                  size: 22,
                  color: isSelected
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════
  // 多选模式
  // ═══════════════════════════════════════════════════

  void _enterSelectionMode(String url) {
    setState(() {
      _isSelectionMode = true;
      _selectedUrls.add(url);
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedUrls.clear();
    });
  }

  void _toggleSelect(String url) {
    setState(() {
      if (_selectedUrls.contains(url)) {
        _selectedUrls.remove(url);
        if (_selectedUrls.isEmpty) _isSelectionMode = false;
      } else {
        _selectedUrls.add(url);
      }
    });
  }

  Widget _buildSelectionInfoBar(BookshelfProvider provider) {
    final allSelected = _selectedUrls.length == provider.books.length;
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      color: colorScheme.secondaryContainer,
      child: Row(
        children: [
          TextButton.icon(
            icon: Icon(
              allSelected ? AppIcons.selectAll : AppIcons.selectNone,
              size: 18,
              color: allSelected
                  ? colorScheme.primary
                  : colorScheme.onSecondaryContainer,
            ),
            label: Text(
              allSelected ? '取消全选' : '全选',
              style: TextStyle(
                fontSize: 13,
                color: colorScheme.onSecondaryContainer,
              ),
            ),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () => _toggleSelectAll(provider),
          ),
          Text(
            '已选择 ${_selectedUrls.length} 本',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const Spacer(),
          IconButton(
            icon: const Icon(AppIcons.folder, size: 20),
            tooltip: '批量移动到分组',
            onPressed: () => _batchMoveToGroup(),
          ),
          IconButton(
            icon: const Icon(AppIcons.delete, size: 20),
            tooltip: '批量删除',
            onPressed: () => _batchDelete(provider),
          ),
          IconButton(
            icon: const Icon(AppIcons.close, size: 20),
            tooltip: '退出多选',
            onPressed: _exitSelectionMode,
          ),
        ],
      ),
    );
  }

  void _toggleSelectAll(BookshelfProvider provider) {
    setState(() {
      if (_selectedUrls.length == provider.books.length) {
        _selectedUrls.clear();
      } else {
        _selectedUrls.addAll(provider.books.map((b) => b.bookUrl));
      }
    });
  }

  Future<void> _batchMoveToGroup() async {
    final db = context.read<AppDatabase>();
    final provider = context.read<BookshelfProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final groupDao = BookGroupDao(db);
    final userGroups = await groupDao.getUserGroups();

    if (!mounted) return;
    final colorScheme = Theme.of(context).colorScheme;

    // 过滤掉系统分组，只显示用户自定义分组
    final customGroups = userGroups
        .where(
          (g) =>
              g.groupId != BookGroup.idAll &&
              g.groupId != BookGroup.idLocal &&
              g.groupId != BookGroup.idAudio &&
              g.groupId != BookGroup.idOnlineUngrouped &&
              g.groupId != BookGroup.idLocalUngrouped &&
              g.groupId != BookGroup.idUpdateFailed,
        )
        .toList();

    final action = await showDialog<_GroupAction>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('批量操作 ${_selectedUrls.length} 本书'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, _GroupAction.removeFromAll),
            child: Row(
              children: [
                Icon(
                  AppIcons.removeFromGroup,
                  color: colorScheme.error,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Text('移出所有分组', style: TextStyle(color: colorScheme.error)),
              ],
            ),
          ),
          if (customGroups.isNotEmpty) const Divider(),
          ...customGroups.map(
            (group) => SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, _GroupAction.moveTo(group)),
              child: ListTile(
                leading: const Icon(AppIcons.folder, size: 20),
                title: Text(group.groupName),
                dense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (customGroups.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Text(
                '暂无自定义分组',
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );

    if (action == null) return;

    final count = _selectedUrls.length;
    try {
      if (action == _GroupAction.removeFromAll) {
        LogHelper.info('[批量操作] 移出所有分组，书籍数: $count');
        for (final url in _selectedUrls) {
          await groupDao.setBookGroups(url, []);
        }
      } else if (action.group != null) {
        LogHelper.info(
          '[批量操作] 移动 $count 本书到「${action.group!.groupName}」(${action.group!.groupId})',
        );
        for (final url in _selectedUrls) {
          await groupDao.setBookGroups(url, [action.group!.groupId]);
        }
      }
      LogHelper.info('[批量操作] 完成');
      await provider.refreshBooks();
      if (!mounted) return;
      _exitSelectionMode();
      final msg = action == _GroupAction.removeFromAll
          ? '已将 $count 本书移出所有分组'
          : '已移动 $count 本书到「${action.group!.groupName}」';
      messenger.showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      LogHelper.error('[批量操作] 失败', error: e);
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('操作失败: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _batchDelete(BookshelfProvider provider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('批量删除'),
        content: Text('确定删除选中的 ${_selectedUrls.length} 本书？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      for (final url in _selectedUrls.toList()) {
        await provider.deleteBook(url);
      }
      _exitSelectionMode();
    }
  }

  // ═══════════════════════════════════════════════════
  // 书籍操作
  // ═══════════════════════════════════════════════════

  void _openBook(Book book) async {
    final db = context.read<AppDatabase>();
    final sourceProvider = context.read<BookSourceProvider>();
    final bookshelfProvider = context.read<BookshelfProvider>();
    final navigator = Navigator.of(context);
    // 从数据库重新读取最新数据（不直接使用传递的 book 对象）
    Book bookToUse = book;
    try {
      final bookDao = BookDao(db);
      final latestBook = await bookDao.getBookByUrl(book.bookUrl);
      if (latestBook != null) {
        // 将数据库 Book 转换为实体 Book
        bookToUse = _fromDbModel(latestBook);
        LogHelper.info(
          '[Bookshelf] 从数据库读取最新数据: ${bookToUse.name}, durChapterIndex=${bookToUse.durChapterIndex}',
        );
      }
    } catch (e) {
      LogHelper.error('[Bookshelf] 从数据库读取最新数据失败', error: e);
    }

    final cachedBook = bookshelfProvider.getCachedBook(book.bookUrl);
    if (cachedBook != null &&
        cachedBook.durChapterTime > bookToUse.durChapterTime) {
      bookToUse = cachedBook;
      LogHelper.info(
        '[Bookshelf] 使用内存最新进度: ${bookToUse.name}, durChapterIndex=${bookToUse.durChapterIndex}, durChapterPos=${bookToUse.durChapterPos}',
      );
    }

    dynamic source;
    if (bookToUse.origin != AppConstants.localOrigin &&
        bookToUse.origin != AppConstants.localBookOrigin) {
      source = SourceUrlUtils.findByOrigin(
        sourceProvider.sources,
        bookToUse.origin,
        (s) => s.bookSourceUrl,
      );
      if (source == null) {
        await sourceProvider.loadSources();
        source = SourceUrlUtils.findByOrigin(
          sourceProvider.sources,
          bookToUse.origin,
          (s) => s.bookSourceUrl,
        );
      }
    }

    if (!mounted) return;
    final isVideo = SourceTypeUtils.isVideoBook(
      book: bookToUse,
      source: source,
    );
    final isManga = SourceTypeUtils.isMangaBook(bookToUse, source);
    navigator.push(
      MaterialPageRoute(
        builder: (_) => isVideo
            ? VideoPlayerPage(
                book: bookToUse,
                source: source,
                initialChapterIndex: bookToUse.durChapterIndex,
              )
            : isManga
            ? MangaReaderPage(
                book: bookToUse,
                source: source,
                initialChapterIndex: bookToUse.durChapterIndex,
                initialPageIndex: bookToUse.durChapterPos,
              )
            : ReadPage(book: bookToUse, source: source),
      ),
    );
  }

  /// 将数据库 Book 转换为实体 Book
  Book _fromDbModel(dynamic dbBook) {
    return Book(
      bookUrl: dbBook.bookUrl ?? '',
      tocUrl: dbBook.tocUrl ?? '',
      origin: dbBook.origin ?? AppConstants.localBookOrigin,
      originName: dbBook.originName ?? '',
      name: dbBook.name ?? '',
      author: dbBook.author ?? '',
      kind: dbBook.kind,
      customTag: dbBook.customTag,
      coverUrl: dbBook.coverUrl,
      customCoverUrl: dbBook.customCoverUrl,
      intro: dbBook.intro,
      customIntro: dbBook.customIntro,
      charset: dbBook.charset,
      type: dbBook.type ?? 0,
      group: dbBook.group ?? 0,
      latestChapterTitle: dbBook.latestChapterTitle,
      latestChapterTime: dbBook.latestChapterTime ?? 0,
      lastCheckTime: dbBook.lastCheckTime ?? 0,
      lastCheckCount: dbBook.lastCheckCount ?? 0,
      totalChapterNum: dbBook.totalChapterNum ?? 0,
      durChapterTitle: dbBook.durChapterTitle,
      durChapterIndex: dbBook.durChapterIndex ?? 0,
      durChapterPos: dbBook.durChapterPos ?? 0,
      durChapterTime: dbBook.durChapterTime ?? 0,
      wordCount: dbBook.wordCount,
      canUpdate: dbBook.canUpdate ?? true,
      order: dbBook.order ?? 0,
      originOrder: dbBook.originOrder ?? 0,
      variable: dbBook.variable,
      readConfig: dbBook.readConfig,
      syncTime: dbBook.syncTime ?? 0,
    );
  }

  /// 跳转到书籍详情页
  void _goToBookInfo(Book book) {
    // 获取书源
    dynamic source;
    if (book.origin != AppConstants.localOrigin &&
        book.origin != AppConstants.localBookOrigin) {
      final sourceProvider = context.read<BookSourceProvider>();
      source = SourceUrlUtils.findByOrigin(
        sourceProvider.sources,
        book.origin,
        (s) => s.bookSourceUrl,
      );
    }

    // 传递 bookUrl，让详情页从数据库读取包含阅读进度的完整数据
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            BookInfoPage(bookUrl: book.bookUrl, source: source),
      ),
    );
  }

  void _showBookContextMenu(Book book) {
    final colorScheme = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(AppIcons.read),
              title: const Text('阅读'),
              onTap: () {
                Navigator.pop(ctx);
                _openBook(book);
              },
            ),
            ListTile(
              leading: Icon(AppIcons.info, color: colorScheme.primary),
              title: const Text('书籍详情'),
              onTap: () {
                Navigator.pop(ctx);
                _goToBookInfo(book);
              },
            ),
            ListTile(
              leading: const Icon(AppIcons.multiSelect),
              title: const Text('多选'),
              onTap: () {
                Navigator.pop(ctx);
                _enterSelectionMode(book.bookUrl);
              },
            ),
            ListTile(
              leading: Icon(AppIcons.folder, color: colorScheme.primary),
              title: const Text('管理分组'),
              onTap: () {
                Navigator.pop(ctx);
                _showGroupManagementDialog(book);
              },
            ),
            ListTile(
              leading: Icon(AppIcons.delete, color: colorScheme.error),
              title: Text('删除', style: TextStyle(color: colorScheme.error)),
              onTap: () {
                Navigator.pop(ctx);
                _confirmDelete(book);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _handleBookAction(String action, Book book) {
    switch (action) {
      case 'info':
      case 'detail':
        _goToBookInfo(book);
        break;
      case 'chapters':
        _showChapters(book);
        break;
      case 'group':
        _showGroupManagementDialog(book);
        break;
      case 'delete':
        _confirmDelete(book);
        break;
    }
  }

  /// 管理书籍分组（多选对话框）
  Future<void> _showGroupManagementDialog(Book book) async {
    final db = context.read<AppDatabase>();
    final provider = context.read<BookshelfProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final groupDao = BookGroupDao(db);
    final userGroups = await groupDao.getUserGroups();
    final currentIds = await groupDao.getBookGroupIds(book.bookUrl);
    final selectedIds = Set<int>.from(currentIds);

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('管理分组 - ${book.name}'),
          content: SizedBox(
            width: 300,
            height: 400,
            child: userGroups.isEmpty
                ? const Center(
                    child: Text('暂无自定义分组\n请先创建分组', textAlign: TextAlign.center),
                  )
                : ListView.builder(
                    itemCount: userGroups.length,
                    itemBuilder: (_, i) => CheckboxListTile(
                      title: Text(userGroups[i].groupName),
                      value: selectedIds.contains(userGroups[i].groupId),
                      onChanged: (checked) {
                        setState(() {
                          checked == true
                              ? selectedIds.add(userGroups[i].groupId)
                              : selectedIds.remove(userGroups[i].groupId);
                        });
                      },
                    ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () async {
                await groupDao.setBookGroups(
                  book.bookUrl,
                  selectedIds.toList(),
                );
                await provider.refreshBooks();
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('分组已更新'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }

  void _showChapters(Book book) {
    if (book.origin == AppConstants.localOrigin ||
        book.origin == AppConstants.localBookOrigin) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('本地书籍暂不支持目录查看')));
      return;
    }

    final sourceProvider = context.read<BookSourceProvider>();
    final source = SourceUrlUtils.findByOrigin(
      sourceProvider.sources,
      book.origin,
      (s) => s.bookSourceUrl,
    );
    if (source == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('未找到对应书源，无法加载目录')));
      return;
    }

    Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => ChapterListPage(
          book: book,
          source: source,
          currentChapterIndex: book.durChapterIndex,
        ),
      ),
    ).then((chapterIndex) {
      if (chapterIndex != null && mounted) {
        final isVideo = SourceTypeUtils.isVideoBook(book: book, source: source);
        final isManga = SourceTypeUtils.isMangaBook(book, source);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => isVideo
                ? VideoPlayerPage(
                    book: book,
                    source: source,
                    initialChapterIndex: chapterIndex,
                  )
                : isManga
                ? MangaReaderPage(
                    book: book,
                    source: source,
                    initialChapterIndex: chapterIndex,
                    initialPageIndex: chapterIndex == book.durChapterIndex
                        ? book.durChapterPos
                        : 0,
                  )
                : ReadPage(
                    book: book,
                    source: source,
                    initialChapterIndex: chapterIndex,
                  ),
          ),
        );
      }
    });
  }

  void _confirmDelete(Book book) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除书籍'),
        content: Text('确定删除《${book.name}》？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              context.read<BookshelfProvider>().deleteBook(book.bookUrl);
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

/// 批量分组操作类型
class _GroupAction {
  final BookGroup? group;
  const _GroupAction._({this.group});
  static const removeFromAll = _GroupAction._();
  static _GroupAction moveTo(BookGroup group) => _GroupAction._(group: group);
}
