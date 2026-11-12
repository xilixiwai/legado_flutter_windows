import 'package:flutter/material.dart';

/// Liquid 静态水光背景：竖向亮度架构 + 日光/冷光、横贯卡区的雾带、冷池与深水层。
/// 全部为一次性静态绘制，无 BackdropFilter、无动画；参数与已验收的
/// 「浮光玻璃」样板一致（docs/liquid-theme-research/liquid-v3-material/REPORT.md）。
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
        stops: dark ? const [0, .5, 1] : const [0, .52, 1],
        colors: dark
            ? const [Color(0xFF0B141A), Color(0xFF0E1D26), Color(0xFF0A141B)]
            : const [Color(0xFFE6F1F5), Color(0xFFD4E5ED), Color(0xFFC2D8E2)],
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

    // 横向雾带：压扁的椭圆，横贯书卡区，让玻璃卡的透光可感知。
    void band(double cx, double cy, double rx, double ry, Color color) {
      canvas.save();
      canvas.translate(cx * w, cy * h);
      canvas.scale(1, ry / rx);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: rx * w));
      canvas.drawCircle(Offset.zero, rx * w, paint);
      canvas.restore();
    }

    if (dark) {
      mist(.18, -.08, .58, const Color(0xFF1E4759).withValues(alpha: .45));
      band(.50, .22, .85, .12, const Color(0xFF62C9DE).withValues(alpha: .09));
      mist(.86, .88, .52, const Color(0xFF0F4C5C).withValues(alpha: .30));
      band(.50, 1.00, .85, .20, Colors.black.withValues(alpha: .28));
    } else {
      mist(.16, -.02, .50, Colors.white.withValues(alpha: .32));
      band(.46, .30, .78, .15, Colors.white.withValues(alpha: .16));
      band(.42, .68, .82, .17, Colors.white.withValues(alpha: .10));
      mist(.90, .86, .50, const Color(0xFF4FA9C4).withValues(alpha: .17));
      final depth = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF6E98AC).withValues(alpha: 0),
            const Color(0xFF6E98AC).withValues(alpha: .12),
          ],
        ).createShader(Rect.fromLTWH(0, h * .85, w, h * .15));
      canvas.drawRect(Rect.fromLTWH(0, h * .85, w, h * .15), depth);
    }
  }

  @override
  bool shouldRepaint(covariant LiquidBackdropPainter old) =>
      old.brightness != brightness;
}
