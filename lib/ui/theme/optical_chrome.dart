import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
import 'app_icons.dart';
import 'app_theme.dart';
import 'liquid_study_material.dart';

/// V1 chrome shared by the frozen specimen and production callbacks.
class OpticalHeader extends StatelessWidget {
  const OpticalHeader({
    super.key,
    required this.compact,
    required this.itemCount,
    required this.selectionMode,
    required this.onToggleBrightness,
    required this.onToggleSelection,
  });
  final bool compact, selectionMode;
  final int itemCount;
  final VoidCallback onToggleBrightness, onToggleSelection;
  @override
  Widget build(BuildContext context) {
    final c = LiquidStudyColors.of(context);
    return SizedBox(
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
              '$itemCount 本书',
              style: TextStyle(fontSize: AppFontSize.small, color: c.muted),
            ),
          const Spacer(),
          IconButton(
            key: const ValueKey('study-brightness'),
            tooltip: c.dark ? '浅色外观' : '深色外观',
            onPressed: onToggleBrightness,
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
              onPressed: onToggleSelection,
              icon: Icon(
                selectionMode ? AppIcons.close : AppIcons.multiSelect,
                size: 16,
              ),
              label: Text(
                selectionMode ? '取消' : '多选',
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
  }
}

class OpticalToolbar extends StatelessWidget {
  const OpticalToolbar({
    super.key,
    required this.narrow,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.filters,
  });
  final bool narrow;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final Widget filters;
  @override
  Widget build(BuildContext context) {
    final c = LiquidStudyColors.of(context);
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
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        style: TextStyle(fontSize: AppFontSize.bodySmall, color: c.ink),
        decoration: InputDecoration(
          hintText: '搜索书名或作者',
          hintStyle: TextStyle(color: c.muted, fontSize: AppFontSize.bodySmall),
          prefixIcon: Icon(AppIcons.search, size: 18, color: c.muted),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: '清空搜索',
                  onPressed: () {
                    controller.clear();
                    onChanged('');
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
}

class OpticalNavigation extends StatelessWidget {
  const OpticalNavigation({
    super.key,
    required this.compact,
    this.selectedIndex = 0,
    this.onDestinationSelected,
    this.onOpenMenu,
    this.onImport,
    this.footerLabel = '本地样板',
  });
  final bool compact;
  final int selectedIndex;
  final ValueChanged<int>? onDestinationSelected;
  final VoidCallback? onOpenMenu, onImport;
  final String footerLabel;
  @override
  Widget build(BuildContext context) {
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
                    GestureDetector(
                      onTap: onImport,
                      child: Tooltip(
                        message: onImport == null ? '' : '导入书籍',
                        child: Container(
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
              for (final (index, label, icon) in [
                (0, '书架', AppIcons.library),
                (1, '发现', AppIcons.discover),
                (2, '书源', AppIcons.sources),
                (3, '订阅', AppIcons.subscriptions),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: OpticalNavigationItem(
                    label: label,
                    icon: icon,
                    selected: selectedIndex == index,
                    onTap: onDestinationSelected == null
                        ? null
                        : () => onDestinationSelected!(index),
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
                  child: GestureDetector(
                    onTap: onOpenMenu,
                    child: Row(
                      children: [
                        Icon(
                          onOpenMenu == null ? AppIcons.storage : AppIcons.menu,
                          size: 14,
                          color: c.muted,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          footerLabel,
                          style: TextStyle(
                            fontSize: AppFontSize.tiny,
                            color: c.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else
                SizedBox(
                  height: 24,
                  child: GestureDetector(
                    onTap: onOpenMenu,
                    child: Tooltip(
                      message: onOpenMenu == null ? '' : '主菜单',
                      child: Icon(
                        onOpenMenu == null ? AppIcons.storage : AppIcons.menu,
                        size: 16,
                        color: c.muted,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class OpticalFilterChip extends StatelessWidget {
  const OpticalFilterChip({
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

class OpticalNavigationItem extends StatelessWidget {
  const OpticalNavigationItem({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.compact,
    this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected, compact;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = LiquidStudyColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          child: Tooltip(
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
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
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
          ),
        ),
      ),
    );
  }
}

/// Identical V1 grid geometry; the production user's column preference is retained.
class OpticalBookGrid extends StatelessWidget {
  const OpticalBookGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.controller,
    this.maxColumns = 6,
    this.gridKey,
  });
  final int itemCount, maxColumns;
  final IndexedWidgetBuilder itemBuilder;
  final ScrollController controller;
  final Key? gridKey;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, grid) {
      final columns = math.min(
        maxColumns,
        math.max(
          1,
          ((grid.maxWidth + LiquidStudyLayout.cardGap) /
                  (LiquidStudyLayout.minCardWidth + LiquidStudyLayout.cardGap))
              .floor(),
        ),
      );
      final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
      final cardWidth =
          (grid.maxWidth - 3 - (columns - 1) * LiquidStudyLayout.cardGap) /
          columns;
      return Scrollbar(
        controller: controller,
        child: GridView.builder(
          key: gridKey,
          controller: controller,
          padding: const EdgeInsets.fromLTRB(0, 4, 3, 22),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent:
                cardWidth / LiquidStudyLayout.cardAspectRatio +
                LiquidStudyLayout.informationHeight * (scale - 1),
            crossAxisSpacing: LiquidStudyLayout.cardGap,
            mainAxisSpacing: LiquidStudyLayout.cardGap + 2,
          ),
          itemCount: itemCount,
          itemBuilder: (context, index) =>
              RepaintBoundary(child: itemBuilder(context, index)),
        ),
      );
    },
  );
}

class OpticalFrame extends StatelessWidget {
  const OpticalFrame({
    super.key,
    required this.navigation,
    required this.child,
  });
  final Widget navigation, child;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final narrow = constraints.maxWidth < 760;
      return Padding(
        padding: EdgeInsets.all(narrow ? 12 : LiquidStudyLayout.outerInset),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            navigation,
            SizedBox(width: narrow ? 14 : 28),
            Expanded(child: child),
          ],
        ),
      );
    },
  );
}
