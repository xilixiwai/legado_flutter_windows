import 'package:flutter/material.dart';

import 'app_icons.dart';
import 'moon_theme.dart';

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
    super.key,
  });

  final Widget child;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onOpenMenu, onSettings, onStats, onImport;
  final bool privateMode;

  @override
  Widget build(BuildContext context) {
    final c = MoonThemeTokens.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 1060;
        return Row(
          children: [
            Container(
              width: compact ? 72 : 184,
              decoration: BoxDecoration(
                color: c.shellGlass(context),
                border: Border(right: BorderSide(color: c.edge)),
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    const SizedBox(height: 16),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Column(
                          children: [
                            for (final (index, icon, label) in [
                              (0, AppIcons.library, '书架'),
                              (1, AppIcons.discover, '发现'),
                              (2, AppIcons.sources, '书源'),
                              (3, AppIcons.subscriptions, '订阅'),
                            ])
                              _MoonNavItem(
                                icon: icon,
                                label: label,
                                compact: compact,
                                selected: selectedIndex == index,
                                onTap: () => onSelected(index),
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
                              onTap: onSettings,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 16),
                      child: Column(
                        children: [
                          _MoonNavItem(
                            icon: AppIcons.add,
                            label: '导入书籍',
                            compact: compact,
                            onTap: onImport,
                          ),
                          _MoonNavItem(
                            icon: privateMode ? AppIcons.lock : AppIcons.menu,
                            label: privateMode ? '菜单 · 隐私模式' : '主菜单',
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
            Expanded(child: child),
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
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = MoonThemeTokens.of(context);
    final item = Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Material(
        color: selected ? c.glassSelected : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? c.edge : Colors.transparent),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 14 : 16,
              vertical: 14,
            ),
            child: Row(
              children: [
                Icon(icon, size: 23, color: selected ? c.ink : c.muted),
                if (!compact) ...[
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: c.ink,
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
    );
    return Semantics(
      selected: selected,
      button: true,
      child: compact ? Tooltip(message: label, child: item) : item,
    );
  }
}
