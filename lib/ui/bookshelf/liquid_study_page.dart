import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../config/app_constants.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/liquid_study_backdrop.dart';
import '../theme/optical_chrome.dart';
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

  Widget _header(LiquidStudyColors c, {required bool compact}) => OpticalHeader(
    compact: compact,
    itemCount: widget.items.length,
    selectionMode: _selectionMode,
    onToggleBrightness: widget.onToggleBrightness,
    onToggleSelection: () => setState(() {
      _selectionMode = !_selectionMode;
      if (!_selectionMode) _selected.clear();
    }),
  );

  Widget _toolbar(LiquidStudyColors c, {required bool narrow}) {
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
            child: OpticalFilterChip(
              key: ValueKey('study-filter-${filter.name}'),
              label: label,
              icon: icon,
              selected: _filter == filter,
              onTap: () => setState(() => _filter = filter),
            ),
          ),
      ],
    );
    return OpticalToolbar(
      narrow: narrow,
      controller: _search,
      focusNode: _searchFocus,
      onChanged: (_) => setState(() {}),
      filters: filters,
    );
  }

  Widget _navigation({required bool compact}) =>
      OpticalNavigation(compact: compact);
}
