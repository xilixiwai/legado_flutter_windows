import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_constants.dart';
import '../../data/entities/book_source.dart';
import '../../providers/book_source_provider.dart';
import '../../utils/source_type_utils.dart';
import '../../utils/text_sanitizer.dart';
import '../theme/app_icons.dart';
import '../theme/moon_theme.dart';

/// 月隐山海书源管理的呈现层。筛选状态与编辑、登录、导入等动作由页面持有。
class MoonBookSourceManagerPage extends StatelessWidget {
  const MoonBookSourceManagerPage({
    required this.searchController,
    required this.sourceTypeFilter,
    required this.page,
    required this.pageSize,
    required this.isMultiSelectMode,
    required this.selectedUrls,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onClearFilters,
    required this.onSourceTypeChanged,
    required this.onEnabledFilterChanged,
    required this.onGroupFilterChanged,
    required this.onPageChanged,
    required this.onPageSizeChanged,
    required this.onMenuAction,
    required this.onSourceAction,
    required this.onToggleEnabled,
    required this.onToggleSelection,
    required this.onSelectSource,
    required this.onSelectAll,
    required this.onDeleteSelected,
    required this.onEnableSelected,
    required this.onEnableAll,
    required this.onDisableAll,
    required this.onCancelSelection,
    required this.onEnterMultiSelect,
    super.key,
  });

  final TextEditingController searchController;
  final int? sourceTypeFilter;
  final int page;
  final int pageSize;
  final bool isMultiSelectMode;
  final Set<String> selectedUrls;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final VoidCallback onClearFilters;
  final ValueChanged<int?> onSourceTypeChanged;
  final ValueChanged<bool?> onEnabledFilterChanged;
  final ValueChanged<String?> onGroupFilterChanged;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onPageSizeChanged;
  final ValueChanged<String> onMenuAction;
  final void Function(String action, BookSource source) onSourceAction;
  final void Function(BookSource source, bool enabled) onToggleEnabled;
  final ValueChanged<String> onToggleSelection;
  final ValueChanged<String> onSelectSource;
  final VoidCallback onSelectAll;
  final VoidCallback onDeleteSelected;
  final VoidCallback onEnableSelected;
  final ValueChanged<bool> onEnableAll;
  final VoidCallback onDisableAll;
  final VoidCallback onCancelSelection;
  final VoidCallback onEnterMultiSelect;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BookSourceProvider>();
    final colors = MoonBookSourceManagerColors.of(context);
    final sources = provider.sources
        .where(_matchesSourceType)
        .toList(growable: false);
    final pageCount = (sources.length / pageSize)
        .ceil()
        .clamp(1, 1 << 30)
        .toInt();
    final visiblePage = page.clamp(0, pageCount - 1).toInt();
    final pageSources = sources
        .skip(visiblePage * pageSize)
        .take(pageSize)
        .toList(growable: false);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final currentLayout = BookSourceManagerLayout(constraints.maxWidth);
          return Padding(
            padding: EdgeInsets.fromLTRB(
              currentLayout.inset,
              currentLayout.narrow ? 12 : 20,
              currentLayout.inset,
              currentLayout.narrow ? 12 : 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeading(colors, currentLayout),
                SizedBox(height: currentLayout.sectionGap),
                _buildSearchAndTypeFilters(
                  context,
                  colors,
                  currentLayout,
                  provider,
                ),
                SizedBox(height: currentLayout.sectionGap),
                _buildBulkToolbar(colors, currentLayout, provider, sources),
                SizedBox(height: currentLayout.sectionGap),
                Expanded(
                  child: _buildSourcePanel(
                    context,
                    colors,
                    currentLayout,
                    provider,
                    pageSources,
                  ),
                ),
                SizedBox(height: currentLayout.sectionGap),
                _buildPagination(
                  context,
                  colors,
                  currentLayout,
                  filteredCount: sources.length,
                  pageCount: pageCount,
                  visiblePage: visiblePage,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  bool _matchesSourceType(BookSource source) {
    final filter = sourceTypeFilter;
    if (filter == null) return true;
    if (filter == -1) {
      return source.bookSourceType < 0 || source.bookSourceType > 3;
    }
    return source.bookSourceType == filter;
  }

  Widget _buildHeading(
    MoonBookSourceManagerColors colors,
    BookSourceManagerLayout layout,
  ) => SizedBox(
    height: layout.narrow ? 74 : 82,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '书源管理',
          style: TextStyle(
            color: colors.ink,
            fontSize: layout.titleSize,
            fontWeight: FontWeight.w600,
            letterSpacing: .02 * layout.titleSize,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          '管理您的书源，添加或整理可用的阅读来源',
          style: TextStyle(
            color: colors.secondary,
            fontSize: layout.subtitleSize,
          ),
        ),
      ],
    ),
  );

  Widget _buildSearchAndTypeFilters(
    BuildContext context,
    MoonBookSourceManagerColors colors,
    BookSourceManagerLayout layout,
    BookSourceProvider provider,
  ) {
    final search = SizedBox(
      width: layout.compact ? null : layout.searchWidth,
      height: BookSourceManagerLayout.searchHeight,
      child: TextField(
        controller: searchController,
        style: TextStyle(color: colors.ink, fontSize: 15),
        decoration: InputDecoration(
          hintText: '搜索书源名称或网址…',
          hintStyle: TextStyle(color: colors.secondary.withValues(alpha: .9)),
          prefixIcon: Icon(AppIcons.search, color: colors.secondary, size: 19),
          suffixIcon: searchController.text.isEmpty
              ? null
              : IconButton(
                  tooltip: '清空搜索',
                  onPressed: onClearSearch,
                  icon: Icon(AppIcons.close, color: colors.secondary, size: 18),
                ),
          filled: true,
          fillColor: colors.field,
          contentPadding: const EdgeInsets.symmetric(horizontal: 13),
          enabledBorder: _outline(colors.edge),
          focusedBorder: _outline(colors.focus, width: 1.6),
          border: _outline(colors.edge),
        ),
        onChanged: onSearchChanged,
      ),
    );
    final typeFilters = _buildTypeFilters(colors);
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: layout.narrow ? WrapAlignment.start : WrapAlignment.end,
      children: [
        _actionButton(
          colors,
          label: '添加书源',
          icon: AppIcons.add,
          primary: true,
          onPressed: () => onMenuAction('add'),
        ),
        _actionButton(
          colors,
          label: '导入书源',
          icon: AppIcons.fileImport,
          onPressed: () => onMenuAction('import'),
        ),
        _actionButton(
          colors,
          label: '导出全部',
          icon: AppIcons.download,
          onPressed: () => onMenuAction('export_all'),
        ),
      ],
    );

    return _panel(
      colors,
      padding: EdgeInsets.all(layout.narrow ? 10 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          search,
          SizedBox(height: layout.narrow ? 8 : 10),
          if (layout.width >= 900)
            Row(
              children: [
                Expanded(child: typeFilters),
                const SizedBox(width: 12),
                actions,
              ],
            )
          else ...[
            actions,
            const SizedBox(height: 8),
            typeFilters,
          ],
        ],
      ),
    );
  }

  Widget _buildTypeFilters(MoonBookSourceManagerColors colors) {
    const types = <(int?, String, IconData?)>[
      (null, '全部', null),
      (SourceTypeUtils.bookSourceTypeDefault, '默认', AppIcons.book),
      (SourceTypeUtils.bookSourceTypeAudio, '音频', AppIcons.audioBook),
      (SourceTypeUtils.bookSourceTypeImage, '图片', AppIcons.imageBook),
      (SourceTypeUtils.bookSourceTypeFile, '文件', AppIcons.file),
      (-1, '其他', null),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (index, type) in types.indexed) ...[
            if (index > 0) const SizedBox(width: 4),
            _filterButton(
              colors,
              label: type.$2,
              icon: type.$3,
              selected: sourceTypeFilter == type.$1,
              onPressed: () => onSourceTypeChanged(type.$1),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBulkToolbar(
    MoonBookSourceManagerColors colors,
    BookSourceManagerLayout layout,
    BookSourceProvider provider,
    List<BookSource> filteredSources,
  ) {
    final allFilteredSelected =
        filteredSources.isNotEmpty &&
        filteredSources.every(
          (source) => selectedUrls.contains(source.bookSourceUrl),
        );
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: isMultiSelectMode
          ? [
              _actionButton(
                colors,
                label: allFilteredSelected ? '取消全选' : '全选',
                icon: AppIcons.selectAll,
                onPressed: onSelectAll,
              ),
              _actionButton(
                colors,
                label: '启用选中',
                icon: AppIcons.sources,
                onPressed: onEnableSelected,
              ),
              _actionButton(
                colors,
                label: '删除选中',
                icon: AppIcons.delete,
                onPressed: onDeleteSelected,
              ),
              _iconButton(
                colors,
                icon: AppIcons.close,
                tooltip: '取消多选',
                onPressed: onCancelSelection,
              ),
            ]
          : [
              _actionButton(
                colors,
                label: '全部启用',
                icon: AppIcons.sources,
                onPressed: () => onEnableAll(true),
              ),
              _actionButton(
                colors,
                label: '全部禁用',
                icon: AppIcons.close,
                onPressed: onDisableAll,
              ),
              _actionButton(
                colors,
                label: '多选模式',
                icon: AppIcons.multiSelect,
                onPressed: onEnterMultiSelect,
              ),
            ],
    );
    final filters = Wrap(
      spacing: 5,
      runSpacing: 5,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _filterButton(
          colors,
          label: '全部',
          selected: provider.filterEnabled == null,
          onPressed: () => onEnabledFilterChanged(null),
        ),
        _filterButton(
          colors,
          label: '已启用',
          selected: provider.filterEnabled == true,
          onPressed: () => onEnabledFilterChanged(true),
        ),
        _filterButton(
          colors,
          label: '已禁用',
          selected: provider.filterEnabled == false,
          onPressed: () => onEnabledFilterChanged(false),
        ),
        _groupMenu(colors, provider),
      ],
    );

    return _panel(
      colors,
      padding: EdgeInsets.symmetric(
        horizontal: layout.narrow ? 10 : 12,
        vertical: layout.narrow ? 8 : 9,
      ),
      child: layout.narrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                actions,
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: filters,
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: actions),
                const SizedBox(width: 8),
                filters,
              ],
            ),
    );
  }

  Widget _groupMenu(
    MoonBookSourceManagerColors colors,
    BookSourceProvider provider,
  ) {
    final group = provider.filterGroup;
    final label = group == null || group.isEmpty ? '全部分组' : group;
    return PopupMenuButton<String>(
      tooltip: '按分组筛选',
      color: colors.dropdownSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: BorderSide(color: colors.dropdownEdge),
      ),
      onSelected: (value) => onGroupFilterChanged(value.isEmpty ? null : value),
      itemBuilder: (context) => appPopupMenuEntries([
        for (final item in ['', ...provider.getGroups()])
          CheckedPopupMenuItem(
            value: item,
            checked: item == (group ?? ''),
            labelTextStyle: const WidgetStatePropertyAll(
              TextStyle(color: Colors.white),
            ),
            child: Text(
              item.isEmpty ? '全部分组' : item,
              style: const TextStyle(color: Colors.white),
            ),
          ),
      ]),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 180),
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          border: Border.all(
            color: group == null ? colors.edge : colors.selectedEdge,
          ),
          borderRadius: BorderRadius.circular(12),
          color: group == null ? colors.pill : colors.selected,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.folder, size: 16, color: colors.secondary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.ink, fontSize: 13),
              ),
            ),
            const SizedBox(width: 3),
            Icon(AppIcons.readerExpand, size: 17, color: colors.secondary),
          ],
        ),
      ),
    );
  }

  Widget _buildSourcePanel(
    BuildContext context,
    MoonBookSourceManagerColors colors,
    BookSourceManagerLayout layout,
    BookSourceProvider provider,
    List<BookSource> pageSources,
  ) => _panel(
    colors,
    padding: EdgeInsets.zero,
    child: provider.isLoading
        ? const Center(child: CircularProgressIndicator())
        : provider.sources.isEmpty
        ? _buildEmptyState(colors, layout, provider)
        : pageSources.isEmpty
        ? _buildNoTypeMatch(colors, layout)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!layout.narrow) _buildColumnHeader(colors, layout),
              Expanded(
                child: ListView.builder(
                  itemCount: pageSources.length,
                  itemBuilder: (context, index) => _buildSourceRow(
                    context,
                    pageSources[index],
                    colors,
                    layout,
                  ),
                ),
              ),
            ],
          ),
  );

  Widget _buildEmptyState(
    MoonBookSourceManagerColors colors,
    BookSourceManagerLayout layout,
    BookSourceProvider provider,
  ) {
    final hasSources = provider.allSources.isNotEmpty;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    hasSources ? AppIcons.search : AppIcons.sources,
                    size: 34,
                    color: colors.secondary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    hasSources ? '没有找到符合条件的书源' : '暂无书源',
                    style: TextStyle(
                      color: colors.secondary,
                      fontSize: layout.narrow ? 15 : 17,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _actionButton(
                    colors,
                    label: hasSources ? '清除筛选' : '导入书源',
                    icon: hasSources ? AppIcons.close : AppIcons.fileImport,
                    primary: true,
                    onPressed: hasSources
                        ? onClearFilters
                        : () => onMenuAction('import'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNoTypeMatch(
    MoonBookSourceManagerColors colors,
    BookSourceManagerLayout layout,
  ) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '当前类型没有书源',
          style: TextStyle(
            color: colors.secondary,
            fontSize: layout.subtitleSize,
          ),
        ),
        const SizedBox(height: 10),
        _actionButton(
          colors,
          label: '查看全部类型',
          icon: AppIcons.close,
          onPressed: () => onSourceTypeChanged(null),
        ),
      ],
    ),
  );

  Widget _buildColumnHeader(
    MoonBookSourceManagerColors colors,
    BookSourceManagerLayout layout,
  ) => Container(
    height: BookSourceManagerLayout.tableHeaderHeight,
    padding: const EdgeInsets.symmetric(horizontal: 20),
    decoration: BoxDecoration(
      color: colors.header,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
    ),
    child: Row(
      children: [
        const SizedBox(width: 44),
        SizedBox(
          width: layout.nameColumnWidth,
          child: _columnLabel('书源名称', colors),
        ),
        Expanded(child: _columnLabel('网址', colors)),
        SizedBox(
          width: layout.groupColumnWidth,
          child: _columnLabel('分组', colors),
        ),
        SizedBox(
          width: layout.stateColumnWidth,
          child: Center(child: _columnLabel('状态', colors)),
        ),
        SizedBox(
          width: layout.actionColumnWidth,
          child: Center(child: _columnLabel('操作', colors)),
        ),
      ],
    ),
  );

  Widget _columnLabel(String label, MoonBookSourceManagerColors colors) =>
      Padding(
        padding: const EdgeInsets.only(left: 10),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: colors.secondary, fontSize: 15),
        ),
      );

  Widget _buildSourceRow(
    BuildContext context,
    BookSource source,
    MoonBookSourceManagerColors colors,
    BookSourceManagerLayout layout,
  ) {
    final selected = selectedUrls.contains(source.bookSourceUrl);
    final name = TextSanitizer.wellFormedUtf16(source.bookSourceName);
    final url = TextSanitizer.wellFormedUtf16(source.bookSourceUrl);
    final group = TextSanitizer.wellFormedUtf16OrNull(source.bookSourceGroup);
    final typeLabel = _sourceTypeLabel(source.bookSourceType);

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey('moon-source-row-${source.bookSourceUrl}'),
        onTap: isMultiSelectMode
            ? () => onToggleSelection(source.bookSourceUrl)
            : () => onSourceAction('edit', source),
        onLongPress: () => onSelectSource(source.bookSourceUrl),
        hoverColor: colors.hover,
        focusColor: colors.hover,
        child: Ink(
          decoration: BoxDecoration(
            color: selected ? colors.selected : Colors.transparent,
            border: Border(
              bottom: BorderSide(color: colors.separator, width: .6),
            ),
          ),
          child: layout.narrow
              ? _buildNarrowSourceRow(
                  context,
                  source,
                  name,
                  url,
                  group,
                  typeLabel,
                  colors,
                  selected,
                )
              : _buildWideSourceRow(
                  context,
                  source,
                  name,
                  url,
                  group,
                  colors,
                  layout,
                  selected,
                ),
        ),
      ),
    );
  }

  Widget _buildWideSourceRow(
    BuildContext context,
    BookSource source,
    String name,
    String url,
    String? group,
    MoonBookSourceManagerColors colors,
    BookSourceManagerLayout layout,
    bool selected,
  ) => SizedBox(
    height: BookSourceManagerLayout.rowHeight,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Checkbox(
              value: selected,
              onChanged: (_) => onSelectSource(source.bookSourceUrl),
              visualDensity: VisualDensity.compact,
              activeColor: const Color(0xFF769DF0),
              side: BorderSide(color: colors.edge),
            ),
          ),
          SizedBox(
            width: layout.nameColumnWidth,
            child: Padding(
              padding: const EdgeInsets.only(left: 10, right: 10),
              child: Text(
                name.isEmpty ? '未命名书源' : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.ink,
                  fontSize: 16,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                url,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.secondary, fontSize: 14),
              ),
            ),
          ),
          SizedBox(
            width: layout.groupColumnWidth,
            child: _sourceTag(
              group?.isNotEmpty == true ? group! : '未分组',
              colors,
            ),
          ),
          SizedBox(
            width: layout.stateColumnWidth,
            child: Center(
              child: Switch(
                value: source.enabled,
                onChanged: (value) => onToggleEnabled(source, value),
              ),
            ),
          ),
          SizedBox(
            width: layout.actionColumnWidth,
            child: Center(child: _sourceMenu(context, source, colors)),
          ),
        ],
      ),
    ),
  );

  Widget _buildNarrowSourceRow(
    BuildContext context,
    BookSource source,
    String name,
    String url,
    String? group,
    String typeLabel,
    MoonBookSourceManagerColors colors,
    bool selected,
  ) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Checkbox(
          value: selected,
          onChanged: (_) => onSelectSource(source.bookSourceUrl),
          visualDensity: VisualDensity.compact,
          activeColor: const Color(0xFF769DF0),
          side: BorderSide(color: colors.edge),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isEmpty ? '未命名书源' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.ink,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.secondary, fontSize: 12),
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _sourceTag(
                      group?.isNotEmpty == true ? group! : '未分组',
                      colors,
                      compact: true,
                    ),
                    _sourceTag(typeLabel, colors, compact: true),
                  ],
                ),
              ],
            ),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Switch(
              value: source.enabled,
              onChanged: (value) => onToggleEnabled(source, value),
            ),
            _sourceMenu(context, source, colors),
          ],
        ),
      ],
    ),
  );

  Widget _sourceTag(
    String label,
    MoonBookSourceManagerColors colors, {
    bool compact = false,
  }) => Container(
    constraints: BoxConstraints(maxWidth: compact ? 160 : 150),
    padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 11, vertical: 5),
    decoration: BoxDecoration(
      border: Border.all(color: colors.edge.withValues(alpha: .75)),
      borderRadius: BorderRadius.circular(999),
      color: colors.pill,
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: colors.ink, fontSize: compact ? 11 : 13),
    ),
  );

  Widget _sourceMenu(
    BuildContext context,
    BookSource source,
    MoonBookSourceManagerColors colors,
  ) {
    final base = Theme.of(context);
    return Theme(
      data: base.copyWith(
        popupMenuTheme: base.popupMenuTheme.copyWith(
          color: colors.menuSurface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
            side: BorderSide(color: colors.selectedEdge),
          ),
          textStyle: base.textTheme.bodyMedium?.copyWith(color: Colors.white),
        ),
      ),
      child: PopupMenuButton<String>(
        tooltip: '书源操作',
        onSelected: (action) => onSourceAction(action, source),
        itemBuilder: (context) => appPopupMenuEntries([
          const PopupMenuItem(value: 'edit', child: Text('编辑')),
          if (source.loginUrl?.isNotEmpty == true)
            const PopupMenuItem(value: 'login', child: Text('登录')),
          const PopupMenuItem(value: 'export', child: Text('导出')),
          PopupMenuItem(
            value: 'delete',
            child: Text('删除', style: TextStyle(color: colors.danger)),
          ),
        ]),
        child: Container(
          width: 38,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.pill,
            border: Border.all(
              color: colors.edge.withValues(alpha: .55),
              width: .8,
            ),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(AppIcons.more, size: 19, color: colors.ink),
        ),
      ),
    );
  }

  Widget _buildPagination(
    BuildContext context,
    MoonBookSourceManagerColors colors,
    BookSourceManagerLayout layout, {
    required int filteredCount,
    required int pageCount,
    required int visiblePage,
  }) {
    final first = filteredCount == 0 ? 0 : visiblePage * pageSize + 1;
    final last = filteredCount == 0
        ? 0
        : (visiblePage + 1) * pageSize > filteredCount
        ? filteredCount
        : (visiblePage + 1) * pageSize;
    final summary = isMultiSelectMode
        ? '已选择 ${selectedUrls.length} 项'
        : '显示 $first–$last 项，共 $filteredCount 项';
    return _panel(
      colors,
      padding: EdgeInsets.symmetric(horizontal: layout.narrow ? 10 : 22),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: BookSourceManagerLayout.footerHeight - 2,
        ),
        child: layout.narrow
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  Text(
                    summary,
                    style: TextStyle(color: colors.secondary, fontSize: 12),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: _pageControls(
                      context,
                      colors,
                      pageCount,
                      visiblePage,
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: Text(
                      summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: colors.secondary, fontSize: 13),
                    ),
                  ),
                  ..._pageControls(context, colors, pageCount, visiblePage),
                ],
              ),
      ),
    );
  }

  List<Widget> _pageControls(
    BuildContext context,
    MoonBookSourceManagerColors colors,
    int pageCount,
    int visiblePage,
  ) => [
    _iconButton(
      colors,
      icon: AppIcons.readerPrevious,
      tooltip: '上一页',
      onPressed: visiblePage == 0 ? null : () => onPageChanged(visiblePage - 1),
    ),
    const SizedBox(width: 4),
    Container(
      constraints: const BoxConstraints(minWidth: 46),
      height: 38,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        border: Border.all(color: colors.selectedEdge),
        borderRadius: BorderRadius.circular(10),
        color: colors.selected,
      ),
      child: Text(
        '${visiblePage + 1} / $pageCount',
        style: TextStyle(color: colors.ink, fontSize: 13),
      ),
    ),
    const SizedBox(width: 4),
    _iconButton(
      colors,
      icon: AppIcons.forward,
      tooltip: '下一页',
      onPressed: visiblePage + 1 >= pageCount
          ? null
          : () => onPageChanged(visiblePage + 1),
    ),
    const SizedBox(width: 8),
    Text('每页', style: TextStyle(color: colors.secondary, fontSize: 12)),
    const SizedBox(width: 4),
    DropdownButtonHideUnderline(
      child: DropdownButton<int>(
        value: pageSize,
        isDense: true,
        iconEnabledColor: colors.secondary,
        style: const TextStyle(color: Colors.white, fontSize: 12),
        dropdownColor: colors.dropdownSurface,
        borderRadius: BorderRadius.circular(11),
        elevation: 0,
        selectedItemBuilder: (context) => [
          for (final size in const [20, 50, 100])
            Text('$size', style: TextStyle(color: colors.ink, fontSize: 12)),
        ],
        items: [20, 50, 100]
            .map(
              (size) => AppDropdownMenuItem(value: size, child: Text('$size')),
            )
            .toList(growable: false),
        onChanged: (value) {
          if (value != null) onPageSizeChanged(value);
        },
      ),
    ),
  ];

  Widget _filterButton(
    MoonBookSourceManagerColors colors, {
    required String label,
    IconData? icon,
    required bool selected,
    required VoidCallback onPressed,
  }) => InkWell(
    onTap: onPressed,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        border: Border.all(
          color: selected ? colors.selectedEdge : Colors.transparent,
        ),
        borderRadius: BorderRadius.circular(12),
        color: selected ? colors.selected : Colors.transparent,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: colors.secondary),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: colors.ink,
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _actionButton(
    MoonBookSourceManagerColors colors, {
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
    bool primary = false,
  }) => SizedBox(
    height: BookSourceManagerLayout.buttonHeight,
    child: TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: TextButton.styleFrom(
        foregroundColor: colors.ink,
        backgroundColor: primary ? colors.selected : colors.pill,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        side: BorderSide(
          color: primary ? colors.selectedEdge : colors.edge,
          width: .8,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            BookSourceManagerLayout.controlRadius,
          ),
        ),
        textStyle: const TextStyle(
          fontFamily: 'Microsoft YaHei UI',
          fontFamilyFallback: ['Microsoft YaHei', 'Segoe UI'],
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
    ),
  );

  Widget _iconButton(
    MoonBookSourceManagerColors colors, {
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    final button = IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 19),
      color: colors.ink,
      disabledColor: colors.secondary.withValues(alpha: .4),
      constraints: const BoxConstraints.tightFor(width: 38, height: 34),
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        backgroundColor: colors.pill,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
        side: BorderSide(color: colors.edge.withValues(alpha: .55), width: .8),
      ),
    );
    return button;
  }

  Widget _panel(
    MoonBookSourceManagerColors colors, {
    required Widget child,
    EdgeInsetsGeometry padding = EdgeInsets.zero,
  }) => MoonGlassPanel(
    radius: BookSourceManagerLayout.panelRadius,
    shadow: false,
    padding: padding,
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: colors.panel,
    ),
    borderColor: colors.edge,
    borderWidth: 1,
    child: child,
  );

  OutlineInputBorder _outline(Color color, {double width = .8}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          BookSourceManagerLayout.searchRadius,
        ),
        borderSide: BorderSide(color: color, width: width),
      );

  String _sourceTypeLabel(int type) => switch (type) {
    SourceTypeUtils.bookSourceTypeDefault => '默认',
    SourceTypeUtils.bookSourceTypeAudio => '音频',
    SourceTypeUtils.bookSourceTypeImage => '图片',
    SourceTypeUtils.bookSourceTypeFile => '文件',
    _ => '其他',
  };
}
