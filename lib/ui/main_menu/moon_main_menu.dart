import 'package:flutter/material.dart';

import '../../config/app_constants.dart';
import '../theme/app_icons.dart';
import '../theme/moon_theme.dart';

enum MoonMainMenuAction {
  batchSourceChange,
  groupManagement,
  sourceSubscriptions,
  replaceRules,
  chapterRules,
  rssReader,
  ttsEngine,
  privacyMode,
  logs,
  about,
}

/// Main menu surface for 月隐山海. The parent owns dismissal and routes.
class MoonMainMenu extends StatelessWidget {
  const MoonMainMenu({
    required this.privateMode,
    required this.onAction,
    super.key,
  });

  final bool privateMode;
  final ValueChanged<MoonMainMenuAction> onAction;

  @override
  Widget build(BuildContext context) {
    final colors = MoonMainMenuColors.of(context);

    return Material(
      color: MoonThemeTokens.of(context).surface,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              children: [
                _MoonMenuSection(
                  colors: colors,
                  title: '书源与规则',
                  icon: AppIcons.volume,
                  children: [
                    _entry(
                      colors,
                      AppIcons.changeSource,
                      '批量换源',
                      MoonMainMenuAction.batchSourceChange,
                    ),
                    _entry(
                      colors,
                      AppIcons.manageGroups,
                      '分组管理',
                      MoonMainMenuAction.groupManagement,
                    ),
                    _entry(
                      colors,
                      AppIcons.download,
                      '书源订阅',
                      MoonMainMenuAction.sourceSubscriptions,
                    ),
                    _entry(
                      colors,
                      AppIcons.replaceRules,
                      '替换规则',
                      MoonMainMenuAction.replaceRules,
                    ),
                    _entry(
                      colors,
                      AppIcons.chapterRules,
                      '章节规则',
                      MoonMainMenuAction.chapterRules,
                    ),
                  ],
                ),
                _MoonMenuSection(
                  colors: colors,
                  title: '阅读工具',
                  icon: AppIcons.tools,
                  children: [
                    _entry(
                      colors,
                      AppIcons.rssReader,
                      'RSS 阅读',
                      MoonMainMenuAction.rssReader,
                    ),
                    _entry(
                      colors,
                      AppIcons.tts,
                      'TTS 书源',
                      MoonMainMenuAction.ttsEngine,
                    ),
                  ],
                ),
                _MoonMenuSection(
                  colors: colors,
                  title: '系统',
                  icon: AppIcons.settings,
                  children: [
                    _entry(
                      colors,
                      privateMode ? AppIcons.unlock : AppIcons.lock,
                      privateMode ? '退出隐私模式' : '隐私模式',
                      MoonMainMenuAction.privacyMode,
                      subtitle: privateMode ? '已开启' : '未开启',
                    ),
                    _entry(
                      colors,
                      AppIcons.logs,
                      '日志查看',
                      MoonMainMenuAction.logs,
                    ),
                    _entry(
                      colors,
                      AppIcons.info,
                      '关于',
                      MoonMainMenuAction.about,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _entry(
    MoonMainMenuColors colors,
    IconData icon,
    String label,
    MoonMainMenuAction action, {
    String? subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, bottom: 2),
      child: _MoonMenuEntry(
        colors: colors,
        icon: icon,
        label: label,
        subtitle: subtitle,
        onPressed: () => onAction(action),
      ),
    );
  }
}

class _MoonMenuSection extends StatelessWidget {
  const _MoonMenuSection({
    required this.colors,
    required this.title,
    required this.icon,
    required this.children,
  });

  final MoonMainMenuColors colors;
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.divider)),
      ),
      child: Theme(
        data: theme.copyWith(
          dividerColor: Colors.transparent,
          splashColor: colors.rowHover,
          highlightColor: colors.rowHover,
          iconTheme: theme.iconTheme.copyWith(size: AppIconSize.standard),
          listTileTheme: theme.listTileTheme.copyWith(
            minLeadingWidth: AppIconSize.standard,
            horizontalTitleGap: 10,
            minVerticalPadding: 4,
          ),
        ),
        child: ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 8),
          dense: true,
          visualDensity: VisualDensity.standard,
          childrenPadding: EdgeInsets.zero,
          expandedAlignment: Alignment.centerLeft,
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          minTileHeight: MoonMainMenuLayout.groupHeaderHeight,
          iconColor: colors.ink,
          collapsedIconColor: colors.ink,
          shape: const RoundedRectangleBorder(),
          collapsedShape: const RoundedRectangleBorder(),
          leading: Icon(icon, size: AppIconSize.standard, color: colors.ink),
          title: Text(
            title,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.ink,
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
          children: children,
        ),
      ),
    );
  }
}

class _MoonMenuEntry extends StatelessWidget {
  const _MoonMenuEntry({
    required this.colors,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.subtitle,
  });

  final MoonMainMenuColors colors;
  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeStates = <WidgetState>{
      WidgetState.hovered,
      WidgetState.focused,
      WidgetState.pressed,
    };
    final radius = BorderRadius.circular(14);
    return TextButton(
      onPressed: onPressed,
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(
          Size.fromHeight(MoonMainMenuLayout.entryHeight),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        alignment: Alignment.centerLeft,
        foregroundColor: WidgetStatePropertyAll(colors.secondary),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          return states.any(activeStates.contains)
              ? colors.rowHover
              : Colors.transparent;
        }),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return const BorderSide(color: MoonMainMenuColors.focus, width: 2);
          }
          return BorderSide(
            color: states.any(activeStates.contains)
                ? colors.rowBorder
                : Colors.transparent,
          );
        }),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: radius),
        ),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        textStyle: WidgetStatePropertyAll(
          theme.textTheme.bodyMedium?.copyWith(
                fontSize: AppFontSize.bodySmall,
                height: 1.3,
                color: colors.secondary,
              ) ??
              TextStyle(
                fontSize: AppFontSize.bodySmall,
                height: 1.3,
                color: colors.secondary,
              ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: AppIconSize.small, color: colors.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          if (subtitle != null) ...[
            const SizedBox(width: 8),
            Text(
              subtitle!,
              maxLines: 1,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.secondary.withValues(alpha: .86),
                height: 1.2,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
