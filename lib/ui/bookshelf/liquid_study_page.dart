import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../config/app_constants.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/liquid_study_backdrop.dart';
import '../theme/liquid_study_material.dart';
import 'liquid_study_book_card.dart';

enum LiquidStudyFilter { all, online, local }

/// Standalone functional bookshelf specimen: local search/filter/sort/selection.
/// No Providers, persistence, network, reader routes, or background refresh jobs.
class LiquidStudyPage extends StatefulWidget {
  const LiquidStudyPage({
    super.key,
    required this.items,
    required this.onToggleBrightness,
    this.initialSelection = const {},
    this.initialSelectionMode = false,
  });
  final List<LiquidStudyItem> items;
  final VoidCallback onToggleBrightness;
  final Set<String> initialSelection;
  final bool initialSelectionMode;
  @override
  State<LiquidStudyPage> createState() => LiquidStudyPageState();
}

class LiquidStudyPageState extends State<LiquidStudyPage> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();
  late final Set<String> _selected = {...widget.initialSelection};
  late bool _selectionMode = widget.initialSelectionMode;
  LiquidStudyFilter _filter = LiquidStudyFilter.all;
  bool _sortByTitle = false;

  bool get selectionMode => _selectionMode;
  Set<String> get selectedIds => Set.unmodifiable(_selected);
  void setSelection(Set<String> ids) => setState(() {
    _selectionMode = true;
    _selected
      ..clear()
      ..addAll(ids);
  });
  void clearSelection() => setState(() {
    _selectionMode = false;
    _selected.clear();
  });

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<LiquidStudyItem> get _visible {
    final query = _search.text.trim().toLowerCase();
    final items = widget.items
        .where(
          (item) =>
              (query.isEmpty ||
                  '${item.book.name} ${item.book.author}'
                      .toLowerCase()
                      .contains(query)) &&
              (_filter == LiquidStudyFilter.all ||
                  (_filter == LiquidStudyFilter.online
                      ? item.isOnline
                      : !item.isOnline)),
        )
        .toList();
    if (_sortByTitle) items.sort((a, b) => a.book.name.compareTo(b.book.name));
    return items;
  }

  void _toggle(LiquidStudyItem item) => setState(() {
    _selectionMode = true;
    if (!_selected.add(item.book.bookUrl)) _selected.remove(item.book.bookUrl);
  });

  @override
  Widget build(BuildContext context) {
    final c = LiquidStudyColors.of(context);
    final items = _visible;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            _searchFocus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_selectionMode) {
            clearSelection();
          } else {
            _search.clear();
            setState(() {});
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: LiquidStudyBackdrop(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 1100;
              final veryNarrow = constraints.maxWidth < 760;
              return Padding(
                padding: EdgeInsets.all(
                  veryNarrow ? 12 : LiquidStudyLayout.outerInset,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _navigation(compact: compact),
                    SizedBox(width: veryNarrow ? 14 : 28),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _header(c, compact: veryNarrow),
                          const SizedBox(height: 12),
                          _toolbar(c, narrow: veryNarrow),
                          const SizedBox(height: 18),
                          SizedBox(
                            height:
                                LiquidStudyLayout.sectionControlHeight *
                                MediaQuery.textScalerOf(context).scale(13) /
                                13,
                            child: Row(
                              children: [
                                Text(
                                  _selectionMode
                                      ? '已选择 ${_selected.length} 本'
                                      : '全部书籍',
                                  style: TextStyle(
                                    fontSize: AppFontSize.bodySmall,
                                    fontWeight: FontWeight.w600,
                                    color: c.ink,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${items.length}',
                                  style: TextStyle(
                                    fontSize: AppFontSize.small,
                                    color: c.muted,
                                  ),
                                ),
                                const Spacer(),
                                if (_selectionMode) ...[
                                  TextButton(
                                    onPressed: () => setState(
                                      () => _selected.addAll(
                                        items.map((i) => i.book.bookUrl),
                                      ),
                                    ),
                                    child: const Text('全选'),
                                  ),
                                  TextButton(
                                    onPressed: clearSelection,
                                    child: const Text('完成'),
                                  ),
                                ] else
                                  TextButton.icon(
                                    key: const ValueKey('study-sort'),
                                    onPressed: () => setState(
                                      () => _sortByTitle = !_sortByTitle,
                                    ),
                                    icon: const Icon(
                                      AppIcons.chapters,
                                      size: 14,
                                    ),
                                    label: Text(
                                      _sortByTitle ? '按书名' : '原书架顺序',
                                      style: const TextStyle(
                                        fontSize: AppFontSize.small,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          // Keep the original 38px section rhythm at 100% text,
                          // but allocate the button's actual vertical padding.
                          const SizedBox(height: 2),
                          Expanded(
                            child: items.isEmpty
                                ? Center(
                                    child: Text(
                                      '没有符合条件的书籍',
                                      style: TextStyle(color: c.muted),
                                    ),
                                  )
                                : LayoutBuilder(
                                    builder: (context, grid) {
                                      final columns = math.min(
                                        6,
                                        math.max(
                                          1,
                                          ((grid.maxWidth +
                                                      LiquidStudyLayout
                                                          .cardGap) /
                                                  (LiquidStudyLayout
                                                          .minCardWidth +
                                                      LiquidStudyLayout
                                                          .cardGap))
                                              .floor(),
                                        ),
                                      );
                                      final scale =
                                          MediaQuery.textScalerOf(
                                            context,
                                          ).scale(13) /
                                          13;
                                      final cardWidth =
                                          (grid.maxWidth -
                                              3 -
                                              (columns - 1) *
                                                  LiquidStudyLayout.cardGap) /
                                          columns;
                                      return Scrollbar(
                                        controller: _scroll,
                                        child: GridView.builder(
                                          key: const ValueKey('study-grid'),
                                          controller: _scroll,
                                          padding: const EdgeInsets.fromLTRB(
                                            0,
                                            4,
                                            3,
                                            22,
                                          ),
                                          gridDelegate:
                                              SliverGridDelegateWithFixedCrossAxisCount(
                                                crossAxisCount: columns,
                                                mainAxisExtent:
                                                    cardWidth /
                                                        LiquidStudyLayout
                                                            .cardAspectRatio +
                                                    LiquidStudyLayout
                                                            .informationHeight *
                                                        (scale - 1),
                                                crossAxisSpacing:
                                                    LiquidStudyLayout.cardGap,
                                                mainAxisSpacing:
                                                    LiquidStudyLayout.cardGap +
                                                    2,
                                              ),
                                          itemCount: items.length,
                                          itemBuilder: (context, index) {
                                            final item = items[index];
                                            return RepaintBoundary(
                                              child: LiquidStudyBookCard(
                                                key: ValueKey(
                                                  'study-card-${item.book.bookUrl}',
                                                ),
                                                item: item,
                                                selected: _selected.contains(
                                                  item.book.bookUrl,
                                                ),
                                                selectionMode: _selectionMode,
                                                onSelect: () => _toggle(item),
                                                onTap: () {
                                                  _toggle(item);
                                                },
                                              ),
                                            );
                                          },
                                        ),
                                      );
                                    },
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
      ),
    );
  }

  Widget _header(LiquidStudyColors c, {required bool compact}) => SizedBox(
    height: 58,
    child: Row(
      children: [
        Text(
          '书架',
          style: TextStyle(
            fontSize: compact ? 25 : 28,
            height: 1.2,
            fontWeight: FontWeight.w600,
            letterSpacing: 1,
            color: c.ink,
          ),
        ),
        const SizedBox(width: 12),
        if (!compact)
          Text(
            '${widget.items.length} 本书',
            style: TextStyle(fontSize: AppFontSize.small, color: c.muted),
          ),
        const Spacer(),
        IconButton(
          key: const ValueKey('study-brightness'),
          tooltip: c.dark ? '浅色外观' : '深色外观',
          onPressed: widget.onToggleBrightness,
          icon: Icon(
            c.dark ? AppIcons.appearance : AppIcons.darkMode,
            size: 19,
            color: c.ink,
          ),
        ),
        const SizedBox(width: 6),
        LiquidStudyGlass(
          radius: 13,
          shadow: false,
          child: TextButton.icon(
            key: const ValueKey('study-multiselect'),
            onPressed: () => setState(() {
              _selectionMode = !_selectionMode;
              if (!_selectionMode) _selected.clear();
            }),
            icon: Icon(
              _selectionMode ? AppIcons.close : AppIcons.multiSelect,
              size: 16,
            ),
            label: Text(
              _selectionMode ? '取消' : '多选',
              style: const TextStyle(fontSize: AppFontSize.bodySmall),
            ),
            style: TextButton.styleFrom(
              minimumSize: const Size(82, 40),
              foregroundColor: c.ink,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _toolbar(LiquidStudyColors c, {required bool narrow}) {
    final search = Container(
      height: LiquidStudyLayout.controlHeight,
      decoration: BoxDecoration(
        color: c.well,
        borderRadius: BorderRadius.circular(LiquidStudyLayout.controlRadius),
        border: Border(
          bottom: BorderSide(
            color: c.rimLight.withValues(alpha: .55),
            width: .8,
          ),
        ),
      ),
      child: TextField(
        key: const ValueKey('study-search'),
        controller: _search,
        focusNode: _searchFocus,
        onChanged: (_) => setState(() {}),
        style: TextStyle(fontSize: AppFontSize.bodySmall, color: c.ink),
        decoration: InputDecoration(
          hintText: '搜索书名或作者',
          hintStyle: TextStyle(color: c.muted, fontSize: AppFontSize.bodySmall),
          prefixIcon: Icon(AppIcons.search, size: 18, color: c.muted),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: '清空搜索',
                  onPressed: () {
                    _search.clear();
                    setState(() {});
                  },
                  icon: const Icon(AppIcons.close, size: 16),
                ),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(
              LiquidStudyLayout.controlRadius,
            ),
            borderSide: BorderSide(color: c.accent, width: 1.5),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
        ),
      ),
    );
    final filters = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (filter, label, icon) in [
          (LiquidStudyFilter.all, '全部', AppIcons.library),
          (LiquidStudyFilter.online, '在线', AppIcons.onlineBook),
          (LiquidStudyFilter.local, '本地', AppIcons.localBook),
        ])
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: _FilterChip(
              key: ValueKey('study-filter-${filter.name}'),
              label: label,
              icon: icon,
              selected: _filter == filter,
              onTap: () => setState(() => _filter = filter),
            ),
          ),
      ],
    );
    return LiquidStudyGlass(
      radius: 20,
      blur: true,
      shadow: false,
      child: Padding(
        padding: const EdgeInsets.all(9),
        child: narrow
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  search,
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerLeft, child: filters),
                ],
              )
            : Row(
                children: [
                  Expanded(child: search),
                  const SizedBox(width: 12),
                  filters,
                ],
              ),
      ),
    );
  }

  Widget _navigation({required bool compact}) {
    final c = LiquidStudyColors.of(context);
    return SizedBox(
      width: compact
          ? LiquidStudyLayout.compactNavigationWidth
          : LiquidStudyLayout.navigationWidth,
      child: LiquidStudyGlass(
        radius: LiquidStudyLayout.panelRadius,
        blur: true,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 12,
            vertical: 18,
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisAlignment: compact
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            c.light.withValues(alpha: .75),
                            c.accent.withValues(alpha: .36),
                          ],
                        ),
                        border: Border.all(color: c.rimLight, width: .8),
                      ),
                      child: Icon(
                        AppIcons.readingTools,
                        size: 21,
                        color: c.accent,
                      ),
                    ),
                    if (!compact) ...[
                      const SizedBox(width: 12),
                      Text(
                        '阅读',
                        style: TextStyle(
                          fontSize: AppFontSize.title,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 30),
              for (final (label, icon, selected) in [
                ('书架', AppIcons.library, true),
                ('发现', AppIcons.discover, false),
                ('书源', AppIcons.sources, false),
                ('订阅', AppIcons.subscriptions, false),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _NavigationItem(
                    label: label,
                    icon: icon,
                    selected: selected,
                    compact: compact,
                  ),
                ),
              const Spacer(),
              if (!compact) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Divider(color: c.track, height: 24),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Row(
                    children: [
                      Icon(AppIcons.storage, size: 14, color: c.muted),
                      const SizedBox(width: 8),
                      Text(
                        '本地样板',
                        style: TextStyle(
                          fontSize: AppFontSize.tiny,
                          color: c.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else
                Icon(AppIcons.storage, size: 16, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = LiquidStudyColors.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: LiquidStudyGlass(
        radius: 12,
        shadow: false,
        fill: selected ? c.selected : Colors.transparent,
        child: TextButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 15),
          label: Text(
            label,
            style: TextStyle(
              fontSize: AppFontSize.small,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
          style: TextButton.styleFrom(
            foregroundColor: selected ? c.accent : c.muted,
            minimumSize: const Size(70, 40),
            padding: const EdgeInsets.symmetric(horizontal: 12),
          ),
        ),
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.compact,
  });
  final String label;
  final IconData icon;
  final bool selected, compact;
  @override
  Widget build(BuildContext context) {
    final c = LiquidStudyColors.of(context);
    return Tooltip(
      message: compact ? label : '',
      child: LiquidStudyGlass(
        radius: 15,
        shadow: false,
        rim: selected,
        fill: selected ? c.selected : Colors.transparent,
        child: SizedBox(
          height: 48,
          width: double.infinity,
          child: Row(
            mainAxisAlignment: compact
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              if (!compact) const SizedBox(width: 13),
              Icon(icon, size: 20, color: selected ? c.accent : c.muted),
              if (!compact) ...[
                const SizedBox(width: 13),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: AppFontSize.bodySmall,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? c.ink : c.muted,
                  ),
                ),
                const Spacer(),
                if (selected)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c.accent,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
