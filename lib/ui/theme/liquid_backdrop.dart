import 'package:flutter/material.dart';

/// Liquid 静态水雾背景：渐变底 + 数个大半径 radial 洗色。
/// 全部为一次性静态绘制，无 BackdropFilter、无动画；参数与已验收样板一致。
class LiquidBackdropPainter extends CustomPainter {
  const LiquidBackdropPainter(this.brightness);

  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = brightness == Brightness.dark;
    final w = size.width;
    final h = size.height;
    final base = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: dark
            ? const [Color(0xFF0C141B), Color(0xFF0F1C24)]
            : const [Color(0xFFE9F1F5), Color(0xFFDCE7ED)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, base);

    void mist(double cx, double cy, double radius, Color color) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(
          Rect.fromCircle(center: Offset(cx * w, cy * h), radius: radius * w),
        );
      canvas.drawCircle(Offset(cx * w, cy * h), radius * w, paint);
    }

    if (dark) {
      mist(.14, -.10, .62, const Color(0xFF1D3D4F).withValues(alpha: .32));
      mist(.92, 1.06, .55, const Color(0xFF153340).withValues(alpha: .30));
      mist(.55, 1.10, .40, const Color(0xFF62C9DE).withValues(alpha: .10));
    } else {
      mist(.16, -.08, .60, Colors.white.withValues(alpha: .26));
      mist(.95, .18, .45, const Color(0xFF4FA9C4).withValues(alpha: .10));
      mist(.10, 1.05, .50, const Color(0xFF62C9DE).withValues(alpha: .12));
      mist(.55, 1.12, .45, Colors.white.withValues(alpha: .10));
    }
  }

  @override
  bool shouldRepaint(covariant LiquidBackdropPainter old) =>
      old.brightness != brightness;
}
