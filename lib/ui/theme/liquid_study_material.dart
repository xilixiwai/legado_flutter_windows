import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'app_theme.dart';

/// One gradient rim, one soft cast shadow; highlights never cover book images.
/// Blur is opt-in and used only for the two fixed navigation/toolbar surfaces.
class LiquidStudyGlass extends StatelessWidget {
  const LiquidStudyGlass({
    super.key,
    required this.child,
    this.radius = 18,
    this.hovered = false,
    this.selected = false,
    this.focused = false,
    this.blur = false,
    this.shadow = true,
    this.rim = true,
    this.fill,
  });
  final Widget child;
  final double radius;
  final bool hovered, selected, focused, blur, shadow, rim;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final c = LiquidStudyColors.of(context);
    final r = BorderRadius.circular(radius);
    Widget surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: fill != null
              ? [fill!, fill!]
              : [
                  selected
                      ? c.selected
                      : c.glassTop.withValues(
                          alpha: hovered ? (c.dark ? .79 : .78) : c.glassTop.a,
                        ),
                  selected ? c.selected.withValues(alpha: .40) : c.glassBottom,
                ],
        ),
      ),
      child: CustomPaint(
        foregroundPainter: rim
            ? LiquidStudyRim(
                c,
                radius,
                active: selected || focused,
                hovered: hovered,
              )
            : null,
        child: child,
      ),
    );
    if (blur) {
      surface = ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: surface,
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: c.shadow,
                  blurRadius: hovered ? 28 : 22,
                  spreadRadius: -5,
                  offset: Offset(0, hovered ? 14 : 9),
                ),
              ]
            : null,
      ),
      child: surface,
    );
  }
}

class LiquidStudyRim extends CustomPainter {
  const LiquidStudyRim(
    this.colors,
    this.radius, {
    this.active = false,
    this.hovered = false,
  });
  final LiquidStudyColors colors;
  final double radius;
  final bool active, hovered;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(.5);
    if (rect.isEmpty) return;
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = active ? 1.6 : .85
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: active
            ? [colors.accent, colors.accent.withValues(alpha: .8)]
            : [
                colors.rimLight,
                colors.rimLight.withValues(alpha: hovered ? .68 : .43),
                colors.rimShade,
                colors.rimLight.withValues(alpha: .24),
              ],
        stops: active ? const [0, 1] : const [0, .32, .70, 1],
      ).createShader(rect);
    canvas.drawRRect(shape, paint);
    // A short bottom reflection is a glint, not another enclosing outline.
    if (!active) {
      final y = size.height - 1.6;
      final line = Rect.fromLTWH(size.width * .28, y, size.width * .43, .7);
      canvas.drawRect(
        line,
        Paint()
          ..shader = LinearGradient(
            colors: [
              colors.light.withValues(alpha: 0),
              colors.light.withValues(alpha: hovered ? .72 : .39),
              colors.light.withValues(alpha: 0),
            ],
          ).createShader(line),
      );
    }
  }

  @override
  bool shouldRepaint(covariant LiquidStudyRim old) =>
      old.colors.dark != colors.dark ||
      old.radius != radius ||
      old.active != active ||
      old.hovered != hovered;
}
