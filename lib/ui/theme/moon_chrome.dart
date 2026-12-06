import 'package:flutter/material.dart';

import 'app_icons.dart';
import 'moon_theme.dart';

/// Window-owned navigation visibility, shared across page routes.
class MoonSidebarScope extends InheritedWidget {
  const MoonSidebarScope({
    required this.visible,
    required this.onToggle,
    required super.child,
    super.key,
  });

  final bool visible;
  final VoidCallback onToggle;

  static MoonSidebarScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MoonSidebarScope>();

  @override
  bool updateShouldNotify(MoonSidebarScope oldWidget) =>
      visible != oldWidget.visible;
}

/// Application chrome for 月隐山海. Navigation callbacks remain owned by MainPage.
class MoonFrame extends StatelessWidget {
  const MoonFrame({
    required this.child,
    required this.selectedIndex,
    required this.onSelected,
    required this.onOpenMenu,
    required this.onSettings,
    required this.onStats,
    required this.onImport,
    required this.privateMode,
    this.settingsSelected = false,
    this.mainMenu,
    super.key,
  });

  final Widget child;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onOpenMenu, onSettings, onStats, onImport;
  final bool privateMode;
  final bool settingsSelected;
  final Widget? mainMenu;

  @override
  Widget build(BuildContext context) {
    final c = MoonThemeTokens.of(context);
    final sidebar = MoonSidebarScope.maybeOf(context);
    final visible = sidebar?.visible ?? true;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 1060;
        final sidebarWidth = !visible
            ? 0.0
            : mainMenu != null
            ? MoonMainMenuLayout.widthForViewport(constraints.maxWidth)
            : compact
            ? 72.0
            : 184.0;
        // The open handle follows the divider. The closed handle is centred on
        // the whole window, including the caption above this frame.
        final handleCenter = visible
            ? constraints.maxHeight / 2
            : constraints.maxHeight - MediaQuery.sizeOf(context).height / 2;
        return Stack(
          fit: StackFit.expand,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: sidebarWidth,
                  child: !visible
                      ? null
                      : DecoratedBox(
                          key: const ValueKey('moon-sidebar-boundary'),
                          decoration: BoxDecoration(
                            border: Border(right: BorderSide(color: c.edge)),
                          ),
                          child:
                              mainMenu ??
                              Material(
                                type: MaterialType.transparency,
                                child: SafeArea(
                                  child: Column(
                                    children: [
                                      const SizedBox(height: 16),
                                      Expanded(
                                        child: SingleChildScrollView(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          child: Column(
                                            children: [
                                              for (final (index, icon, label)
                                                  in [
                                                    (0, AppIcons.library, '书架'),
                                                    (
                                                      1,
                                                      AppIcons.discover,
                                                      '发现',
                                                    ),
                                                    (2, AppIcons.sources, '书源'),
                                                    (
                                                      3,
                                                      AppIcons.subscriptions,
                                                      '订阅',
                                                    ),
                                                  ])
                                                _MoonNavItem(
                                                  icon: icon,
                                                  label: label,
                                                  compact: compact,
                                                  selected:
                                                      !settingsSelected &&
                                                      selectedIndex == index,
                                                  onTap: () =>
                                                      onSelected(index),
                                                ),
                                              const SizedBox(height: 12),
                                              _MoonNavItem(
                                                icon: AppIcons.readingStats,
                                                label: '统计',
                                                compact: compact,
                                                onTap: onStats,
                                              ),
                                              _MoonNavItem(
                                                icon: AppIcons.settings,
                                                label: '设置',
                                                compact: compact,
                                                selected: settingsSelected,
                                                onTap: settingsSelected
                                                    ? null
                                                    : onSettings,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          10,
                                          8,
                                          10,
                                          16,
                                        ),
                                        child: Column(
                                          children: [
                                            _MoonNavItem(
                                              icon: AppIcons.add,
                                              label: '导入书籍',
                                              compact: compact,
                                              onTap: onImport,
                                            ),
                                            _MoonNavItem(
                                              icon: privateMode
                                                  ? AppIcons.lock
                                                  : AppIcons.menu,
                                              label: privateMode
                                                  ? '菜单 · 隐私模式'
                                                  : '主菜单',
                                              compact: compact,
                                              onTap: onOpenMenu,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                        ),
                ),
                // Keep the page in this same slot when the navigation changes width.
                Expanded(child: child),
              ],
            ),
            if (sidebar != null && (!visible || mainMenu == null))
              Positioned(
                left: visible ? sidebarWidth - 10 : 0,
                top: handleCenter - 20,
                child: IconButton(
                  key: const ValueKey('moon-sidebar-toggle'),
                  tooltip: visible ? '收起侧边栏' : '展开',
                  onPressed: sidebar.onToggle,
                  icon: Icon(
                    visible ? AppIcons.collapseSidebar : AppIcons.expandSidebar,
                    size: 16,
                  ),
                  style: IconButton.styleFrom(
                    foregroundColor: c.ink,
                    backgroundColor: c.glass,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(20, 40),
                    maximumSize: const Size(20, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    side: BorderSide(color: c.edge, width: .8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MoonNavItem extends StatelessWidget {
  const _MoonNavItem({
    required this.icon,
    required this.label,
    required this.compact,
    required this.onTap,
    this.selected = false,
  });
  final IconData icon;
  final String label;
  final bool compact, selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = MoonThemeTokens.of(context);
    final needsTextBacking = MoonSceneScope.needsTextBackingOf(context);
    final idleInk = MoonSceneScope.needsTextBackingOf(context)
        ? const Color(0xFF19365D)
        : c.ink;
    final selectedSurface = c.dark && needsTextBacking
        ? const Color(0xFF142641)
        : c.navigationGlass(context);
    final item = Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: selected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(
                      Colors.white.withValues(alpha: c.dark ? .10 : .03),
                      selectedSurface,
                    ),
                    selectedSurface,
                  ],
                )
              : null,
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: c.accent.withValues(alpha: .10),
                    blurRadius: 16,
                    spreadRadius: -3,
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: selected
                  ? (c.dark ? c.edge : const Color(0xE6E8F3FF))
                  : Colors.transparent,
              width: selected && !c.dark ? 1.2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            overlayColor: WidgetStateProperty.resolveWith((states) {
              if (selected &&
                  (states.contains(WidgetState.hovered) ||
                      states.contains(WidgetState.focused) ||
                      states.contains(WidgetState.pressed))) {
                return c
                    .navigationInk(context)
                    .withValues(
                      alpha:
                          !c.dark && !MoonSceneScope.needsTextBackingOf(context)
                          ? .03
                          : c.dark
                          ? .06
                          : .08,
                    );
              }
              return null;
            }),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 14 : 16,
                vertical: 14,
              ),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 23,
                    color: selected ? c.navigationInk(context) : idleInk,
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: selected ? c.navigationInk(context) : idleInk,
                          fontSize: 15,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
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
    );
    return Semantics(
      selected: selected,
      button: true,
      child: compact ? Tooltip(message: label, child: item) : item,
    );
  }
}
