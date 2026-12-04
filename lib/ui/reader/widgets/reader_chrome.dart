import 'package:flutter/material.dart';
import '../../theme/moon_theme.dart';

import '../../../config/app_constants.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_theme.dart';

/// 按已确认 HTML 绘制的覆盖控件，只接收既有业务回调。
ReaderChromeLayout readerChromeLayout(BuildContext context) {
  final media = MediaQuery.of(context);
  // 大字号提前切换到较紧凑布局，不压缩用户的文字缩放。
  return ReaderChromeLayout(media.size.width / media.textScaler.scale(1));
}

class _ChromeSurface extends StatelessWidget {
  const _ChromeSurface({required this.child, required this.surfaceKey});
  final Widget child;
  final Key surfaceKey;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: surfaceKey,
    decoration: BoxDecoration(
      gradient: MoonReaderSettingsColors.of(context).gradient,
      borderRadius: BorderRadius.circular(ReaderChromeLayout.panelRadius),
      border: Border.all(color: ReaderChromeColors.edge),
    ),
    child: Material(
      type: MaterialType.transparency,
      borderRadius: BorderRadius.circular(ReaderChromeLayout.panelRadius),
      clipBehavior: Clip.antiAlias,
      child: child,
    ),
  );
}

class _ChromeButton extends StatelessWidget {
  const _ChromeButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.selected = false,
    this.pill = false,
    this.showLabel = true,
    this.trailingIcon = false,
    this.child,
    this.padding,
    this.height,
    this.alignment = Alignment.center,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool selected, pill, showLabel, trailingIcon;
  final Widget? child;
  final EdgeInsetsGeometry? padding;
  final double? height;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final layout = readerChromeLayout(context);
    return Tooltip(
      message: label,
      child: TextButton(
        onPressed: onPressed,
        style: ButtonStyle(
          animationDuration: Duration.zero,
          splashFactory: NoSplash.splashFactory,
          minimumSize: WidgetStatePropertyAll(
            Size(44, height ?? layout.buttonHeight),
          ),
          alignment: alignment,
          padding: WidgetStatePropertyAll(
            padding ?? EdgeInsets.symmetric(horizontal: layout.narrow ? 6 : 14),
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? MoonReaderSettingsColors.of(
                    context,
                  ).secondary.withValues(alpha: .48)
                : MoonReaderSettingsColors.of(context).ink,
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return ReaderChromeColors.disabled;
            }
            if (selected) return ReaderChromeColors.selected;
            if (states.contains(WidgetState.pressed)) {
              return ReaderChromeColors.pressed;
            }
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.focused)) {
              return ReaderChromeColors.hover;
            }
            return pill ? ReaderChromeColors.pill : Colors.transparent;
          }),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          side: WidgetStateProperty.resolveWith((states) {
            final active =
                states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.focused);
            return BorderSide(
              color: selected
                  ? ReaderChromeColors.selectedEdge
                  : active
                  ? ReaderChromeColors.edge
                  : pill
                  ? ReaderChromeColors.pillEdge
                  : Colors.transparent,
            );
          }),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                pill
                    ? ReaderChromeLayout.pillRadius
                    : ReaderChromeLayout.buttonRadius,
              ),
            ),
          ),
          textStyle: WidgetStatePropertyAll(
            TextStyle(
              fontFamily: 'Microsoft YaHei',
              fontSize: layout.fontSize,
              fontWeight: FontWeight.w400,
              height: 1.25,
            ),
          ),
        ),
        child:
            child ??
            Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null && !trailingIcon)
                  Icon(icon, size: layout.iconSize),
                if (icon != null && showLabel)
                  SizedBox(width: layout.compact ? 8 : 12),
                if (showLabel) Text(label, maxLines: 1),
                if (icon != null && trailingIcon)
                  Icon(icon, size: layout.iconSize),
              ],
            ),
      ),
    );
  }
}

Widget _separator({double height = 34}) => SizedBox(
  width: 1,
  height: height,
  child: const ColoredBox(color: ReaderChromeColors.edge),
);

class ReaderTopToolbar extends StatelessWidget {
  const ReaderTopToolbar({
    super.key,
    required this.bookName,
    required this.chapterTitle,
    required this.bookmarked,
    required this.onBack,
    required this.onDirectory,
    required this.onBookmark,
    required this.onMore,
    this.onRefresh,
    this.onCache,
  });
  final String bookName, chapterTitle;
  final bool bookmarked;
  final VoidCallback onBack, onDirectory, onBookmark, onMore;
  final VoidCallback? onRefresh, onCache;

  @override
  Widget build(BuildContext context) {
    final layout = readerChromeLayout(context);
    final title = chapterTitle.isEmpty ? bookName : '$bookName·$chapterTitle';
    final actions = <Widget>[
      if (onRefresh != null)
        _ChromeButton(
          label: '刷新正文',
          icon: AppIcons.refresh,
          onPressed: onRefresh,
          showLabel: !layout.narrow,
        ),
      if (onCache != null)
        _ChromeButton(
          label: '批量缓存',
          icon: AppIcons.download,
          onPressed: onCache,
          showLabel: !layout.narrow,
        ),
      _ChromeButton(
        label: bookmarked ? '取消书签' : '添加书签',
        icon: AppIcons.bookmark,
        selected: bookmarked,
        onPressed: onBookmark,
        showLabel: !layout.narrow,
      ),
      _ChromeButton(
        label: '更多',
        icon: AppIcons.readerMore,
        onPressed: onMore,
        showLabel: false,
      ),
    ];
    return SizedBox(
      height: layout.topHeight,
      child: _ChromeSurface(
        surfaceKey: const ValueKey('reader-top-toolbar-surface'),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: layout.narrow ? 12 : (layout.compact ? 16 : 24),
          ),
          child: Row(
            spacing: layout.gap,
            children: [
              _ChromeButton(
                label: '返回书架',
                onPressed: onBack,
                padding: const EdgeInsets.only(right: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: layout.bookSize,
                      height: layout.bookSize,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            ReaderChromeColors.bookTop,
                            ReaderChromeColors.bookBottom,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(
                          ReaderChromeLayout.buttonRadius,
                        ),
                        border: Border.all(color: ReaderChromeColors.edge),
                      ),
                      child: Icon(
                        AppIcons.read,
                        color: MoonReaderSettingsColors.of(context).ink,
                        size: layout.compact ? 30 : 36,
                      ),
                    ),
                    if (!layout.narrow) ...[
                      const SizedBox(width: 12),
                      const Text('返回书架'),
                    ],
                  ],
                ),
              ),
              if (!layout.wrapActions) _separator(),
              Expanded(
                child: _ChromeButton(
                  label: '打开目录',
                  onPressed: onDirectory,
                  alignment: Alignment.centerLeft,
                  padding: EdgeInsets.symmetric(
                    horizontal: layout.compact ? 8 : 12,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Tooltip(
                          message: title,
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: layout.titleFontSize,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(AppIcons.readerExpand, size: 20),
                    ],
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: layout.narrow ? 0 : 8,
                children: [
                  for (var i = 0; i < actions.length; i++) ...[
                    if (i > 0 && !layout.narrow) _separator(),
                    actions[i],
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReaderBottomToolbar extends StatelessWidget {
  const ReaderBottomToolbar({
    super.key,
    required this.page,
    required this.totalPages,
    required this.chapterTitle,
    required this.playing,
    required this.controlBarVisible,
    required this.onProgress,
    required this.onPrevious,
    required this.onNext,
    required this.onDirectory,
    required this.onInfo,
    required this.onSearch,
    required this.onTts,
    required this.onControlBar,
    required this.onSettings,
  });
  final int page, totalPages;
  final String chapterTitle;
  final bool playing, controlBarVisible;
  final ValueChanged<double> onProgress;
  final VoidCallback? onPrevious, onNext;
  final VoidCallback onDirectory,
      onInfo,
      onSearch,
      onTts,
      onControlBar,
      onSettings;

  @override
  Widget build(BuildContext context) {
    final layout = readerChromeLayout(context);
    final safePage = totalPages == 0 ? 0 : page.clamp(1, totalPages);
    final actions = <Widget>[
      _ChromeButton(
        label: '目录',
        icon: AppIcons.chapters,
        pill: true,
        onPressed: onDirectory,
      ),
      _ChromeButton(
        label: '详情',
        icon: AppIcons.info,
        pill: true,
        onPressed: onInfo,
      ),
      _ChromeButton(
        label: '搜索',
        icon: AppIcons.search,
        pill: true,
        onPressed: onSearch,
      ),
      _ChromeButton(
        label: playing ? '停止' : '朗读',
        icon: playing ? AppIcons.readerStop : AppIcons.tts,
        pill: true,
        selected: playing,
        onPressed: onTts,
      ),
      if (playing)
        _ChromeButton(
          label: '控制条',
          onPressed: onControlBar,
          child: Semantics(
            toggled: controlBarVisible,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: layout.narrow ? 46 : (layout.compact ? 54 : 66),
                  height: layout.narrow ? 28 : (layout.compact ? 32 : 36),
                  padding: EdgeInsets.all(layout.narrow ? 3 : 4),
                  alignment: controlBarVisible
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: controlBarVisible
                        ? ReaderChromeColors.switchOn
                        : ReaderChromeColors.switchOff,
                    borderRadius: BorderRadius.circular(
                      ReaderChromeLayout.panelRadius,
                    ),
                    border: Border.all(color: ReaderChromeColors.edge),
                  ),
                  child: Container(
                    width: layout.narrow ? 20 : (layout.compact ? 22 : 26),
                    height: layout.narrow ? 20 : (layout.compact ? 22 : 26),
                    decoration: BoxDecoration(
                      color: MoonReaderSettingsColors.of(context).ink,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                SizedBox(width: layout.compact ? 8 : 12),
                const Text('控制条'),
              ],
            ),
          ),
        ),
      _ChromeButton(
        label: '设置',
        icon: AppIcons.settings,
        pill: true,
        onPressed: onSettings,
      ),
    ];
    return SizedBox(
      height: layout.bottomHeight,
      child: _ChromeSurface(
        surfaceKey: const ValueKey('reader-bottom-toolbar-surface'),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            layout.compact ? 20 : 24,
            layout.bottomPadding,
            layout.compact ? 20 : 24,
            layout.compact ? 14 : 16,
          ),
          child: Column(
            spacing: layout.rowGap,
            children: [
              SizedBox(
                height: 40,
                child: Row(
                  children: [
                    SizedBox(
                      width: layout.wrapActions
                          ? null
                          : layout.progressLabelWidth,
                      child: Text(
                        '$safePage / $totalPages',
                        softWrap: false,
                        style: TextStyle(
                          color: MoonReaderSettingsColors.of(context).ink,
                          fontSize: layout.progressFontSize,
                          fontFamily: 'Microsoft YaHei',
                        ),
                      ),
                    ),
                    SizedBox(width: layout.compact ? 16 : 24),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 8,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          thumbShape: const _ReaderThumb(),
                          overlayShape: SliderComponentShape.noOverlay,
                        ),
                        child: Slider(
                          value: totalPages == 0 ? 0 : safePage / totalPages,
                          activeColor: ReaderChromeColors.progress,
                          inactiveColor: ReaderChromeColors.track,
                          thumbColor: MoonReaderSettingsColors.of(context).ink,
                          onChanged: totalPages == 0 ? null : onProgress,
                          semanticFormatterCallback: (_) =>
                              '$safePage / $totalPages',
                        ),
                      ),
                    ),
                    SizedBox(width: layout.compact ? 16 : 24),
                    SizedBox(
                      width: layout.wrapActions ? null : layout.totalLabelWidth,
                      child: Text(
                        '共 $totalPages 页',
                        softWrap: false,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: MoonReaderSettingsColors.of(context).ink,
                          fontSize: layout.progressFontSize,
                          fontFamily: 'Microsoft YaHei',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  SizedBox(
                    width: layout.wrapActions ? 110 : layout.chapterButtonWidth,
                    child: _ChromeButton(
                      label: '上一章',
                      height: layout.compact ? 48 : 54,
                      icon: AppIcons.readerPrevious,
                      pill: true,
                      onPressed: totalPages == 0 ? null : onPrevious,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      chapterTitle,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: MoonReaderSettingsColors.of(context).ink,
                        fontSize: layout.chapterFontSize,
                        fontWeight: FontWeight.w500,
                        fontFamily: 'Microsoft YaHei',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: layout.wrapActions ? 110 : layout.chapterButtonWidth,
                    child: _ChromeButton(
                      label: '下一章',
                      height: layout.compact ? 48 : 54,
                      icon: AppIcons.forward,
                      trailingIcon: true,
                      pill: true,
                      onPressed: totalPages == 0 ? null : onNext,
                    ),
                  ),
                ],
              ),
              Container(
                padding: EdgeInsets.only(top: layout.compact ? 10 : 12),
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(color: ReaderChromeColors.pillEdge),
                  ),
                ),
                child: layout.wrapActions
                    ? LayoutBuilder(
                        builder: (context, constraints) => Wrap(
                          spacing: layout.actionGap,
                          runSpacing: layout.actionGap,
                          children: [
                            for (final action in actions)
                              SizedBox(
                                width:
                                    (constraints.maxWidth -
                                        2 * layout.actionGap) /
                                    3,
                                child: action,
                              ),
                          ],
                        ),
                      )
                    : Row(
                        spacing: layout.actionGap,
                        children: [
                          for (var i = 0; i < actions.length; i++) ...[
                            if (i > 0 && !layout.narrow) _separator(height: 28),
                            Expanded(child: actions[i]),
                          ],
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

class _ReaderThumb extends SliderComponentShape {
  const _ReaderThumb();
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(28, 28);
  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    context.canvas.drawCircle(
      center,
      14,
      Paint()..color = ReaderChromeColors.thumbRing,
    );
    context.canvas.drawCircle(
      center,
      7,
      Paint()..color = ReaderChromeColors.ink,
    );
  }
}

class ReaderSideEntry extends StatelessWidget {
  const ReaderSideEntry({super.key, required this.onPressed});
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) {
    final layout = readerChromeLayout(context);
    return SizedBox(
      width: layout.sideWidth,
      height: layout.sideHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: MoonReaderSettingsColors.of(context).gradient,
          border: Border.all(color: ReaderChromeColors.edge),
          borderRadius: const BorderRadius.horizontal(
            left: Radius.circular(10),
            right: Radius.circular(18),
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: _ChromeButton(
            label: '打开目录',
            icon: AppIcons.chapters,
            showLabel: false,
            onPressed: onPressed,
          ),
        ),
      ),
    );
  }
}

@immutable
class ReaderOverflowAction {
  const ReaderOverflowAction(
    this.label,
    this.icon,
    this.onSelected, {
    this.selected = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback onSelected;
  final bool selected;
}

Future<void> showReaderOverflowMenu(
  BuildContext context,
  List<ReaderOverflowAction> actions,
) async {
  final media = MediaQuery.of(context);
  final layout = readerChromeLayout(context);
  final width = ReaderChromeLayout.menuWidth.clamp(
    0.0,
    media.size.width - layout.inset * 2,
  );
  final action = await showMenu<VoidCallback>(
    context: context,
    position: RelativeRect.fromLTRB(
      media.size.width - layout.inset - width,
      media.padding.top + layout.verticalInset + layout.topHeight + 12,
      layout.inset,
      0,
    ),
    constraints: BoxConstraints.tightFor(width: width),
    color: ReaderChromeColors.menu,
    surfaceTintColor: Colors.transparent,
    shadowColor: Colors.transparent,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ReaderChromeLayout.menuRadius),
      side: const BorderSide(color: ReaderChromeColors.edge),
    ),
    items: appPopupMenuEntries([
      for (final action in actions)
        PopupMenuItem<VoidCallback>(
          value: action.onSelected,
          height: ReaderChromeLayout.menuRowHeight,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          labelTextStyle: const WidgetStatePropertyAll(
            TextStyle(
              color: ReaderChromeColors.ink,
              fontSize: ReaderChromeLayout.menuFontSize,
              fontFamily: 'Microsoft YaHei',
            ),
          ),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: ReaderChromeLayout.menuRowHeight,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: action.selected ? ReaderChromeColors.selected : null,
              borderRadius: BorderRadius.circular(10),
              border: action.selected
                  ? Border.all(color: ReaderChromeColors.selectedEdge)
                  : null,
            ),
            child: Row(
              children: [
                Icon(
                  action.icon,
                  color: ReaderChromeColors.ink,
                  size: ReaderChromeLayout.menuIconSize,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(action.label)),
                if (action.selected)
                  const Text(
                    '已开启',
                    style: TextStyle(color: ReaderChromeColors.progress),
                  ),
              ],
            ),
          ),
        ),
    ]),
  );
  if (context.mounted) action?.call();
}
