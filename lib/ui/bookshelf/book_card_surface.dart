import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 只管理卡片的视觉状态，点击、右键、多选仍由书架原有回调处理。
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
                ? theme.hoverColor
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
}
