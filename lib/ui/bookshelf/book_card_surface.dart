import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 只管理卡片的视觉状态，点击、右键、多选仍由书架原有回调处理。
/// Liquid 外观下渲染半透明玻璃材质（AppLiquidTokens）；其他外观保持原平面。
class BookCardSurface extends StatefulWidget {
  const BookCardSurface({
    super.key,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    required this.onSecondaryTap,
    required this.child,
  });
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onSecondaryTap;
  final Widget child;

  @override
  State<BookCardSurface> createState() => _BookCardSurfaceState();
}

class _BookCardSurfaceState extends State<BookCardSurface> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final liquid = theme.extension<AppLiquidTokens>();
    if (liquid == null) {
      return _buildFlat(theme);
    }
    return _buildGlass(theme, liquid);
  }

  /// 静水书房 B 等不透明平面外观，与 Liquid 引入前逐像素一致。
  Widget _buildFlat(ThemeData theme) {
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(
      AppTheme.layoutOf(context).bookCardRadius,
    );
    return Semantics(
      selected: widget.selected,
      child: Padding(
        padding: theme.cardTheme.margin ?? const EdgeInsets.all(4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              if (_focused) ...[
                BoxShadow(color: colors.primary, spreadRadius: 4),
                BoxShadow(
                  color: theme.scaffoldBackgroundColor,
                  spreadRadius: 2,
                ),
              ] else if (_hovered)
                BoxShadow(
                  color: Colors.black.withValues(alpha: .08),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
            ],
          ),
          child: Material(
            color: widget.selected
                ? colors.secondaryContainer
                : _hovered
                // ThemeData.hoverColor 已是 M3 半透明状态层；平面卡整卡
                // 悬停仍需不透明填充，故用 AppTheme 的显式常量。
                ? theme.brightness == Brightness.dark
                      ? AppTheme.flatCardHoverDark
                      : AppTheme.flatCardHoverLight
                : colors.surface,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              onSecondaryTap: widget.onSecondaryTap,
              onHover: (value) => setState(() => _hovered = value),
              onFocusChange: (value) => setState(() => _focused = value),
              borderRadius: radius,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(
                    color: widget.selected
                        ? colors.primary
                        : colors.outlineVariant,
                    width: widget.selected ? 2 : 1,
                  ),
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Liquid 玻璃卡：半透明面 + 顶部受光高光 + 边缘亮暗对 + 柔和阴影。
  /// 叠在水雾背景上；封面与文字由 child 提供，对比度由 AppLiquidTokens 保证。
  Widget _buildGlass(ThemeData theme, AppLiquidTokens liquid) {
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(
      AppTheme.layoutOf(context).bookCardRadius,
    );
    final fill = widget.selected
        ? liquid.cardSelectedTint
        : _hovered
        ? liquid.cardHoverFill
        : liquid.cardFill;
    return Semantics(
      selected: widget.selected,
      child: Padding(
        padding: theme.cardTheme.margin ?? const EdgeInsets.all(4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              if (_focused) ...[
                BoxShadow(color: colors.primary, spreadRadius: 4),
                BoxShadow(
                  color: theme.scaffoldBackgroundColor,
                  spreadRadius: 2,
                ),
              ] else if (_hovered)
                ...liquid.cardShadowsHover
              else
                ...liquid.cardShadows,
            ],
          ),
          child: Material(
            color: fill,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              onSecondaryTap: widget.onSecondaryTap,
              onHover: (value) => setState(() => _hovered = value),
              onFocusChange: (value) => setState(() => _focused = value),
              borderRadius: radius,
              // 悬停反馈由填充与阴影变化承担，避免默认不透明墨水覆盖玻璃面。
              overlayColor: const WidgetStatePropertyAll(Colors.transparent),
              child: Stack(
                children: [
                  widget.child,
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: radius,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0, .28],
                            colors: [
                              liquid.cardTopHighlight,
                              liquid.cardTopHighlight.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!widget.selected)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(
                        child: Container(height: 1, color: liquid.cardTopEdgeLine),
                      ),
                    ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: radius,
                          border: widget.selected
                              ? Border.all(color: colors.primary, width: 2)
                              : Border.all(color: liquid.cardEdge),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
