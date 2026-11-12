import 'package:flutter/material.dart';
import 'app_theme.dart';

/// Static water caustics. One light field continues behind navigation and cards.
/// Large forms stay below content contrast; no timers or animated shaders.
class LiquidStudyBackdrop extends StatelessWidget {
  const LiquidStudyBackdrop({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: LiquidStudyBackdropPainter(LiquidStudyColors.of(context)),
      child: child,
    ),
  );
}

class LiquidStudyBackdropPainter extends CustomPainter {
  const LiquidStudyBackdropPainter(this.colors);
  final LiquidStudyColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final d = colors.dark;
    final rect = Offset.zero & size;
    final w = size.width, h = size.height;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: d
              ? const [Color(0xFF12283A), Color(0xFF091B29), Color(0xFF102F3B)]
              : const [Color(0xFFDAE9F2), Color(0xFFBCD8E7), Color(0xFFA6C9DE)],
          stops: const [0, .53, 1],
        ).createShader(rect),
    );

    void light(double x, double y, double rx, double ry, Color color) {
      canvas.save();
      canvas.translate(x * w, y * h);
      canvas.scale(1, ry * h / (rx * w));
      final circle = Rect.fromCircle(center: Offset.zero, radius: rx * w);
      canvas.drawCircle(
        Offset.zero,
        rx * w,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(circle),
      );
      canvas.restore();
    }

    light(
      d ? .12 : .18,
      d ? .08 : .03,
      d ? .60 : .72,
      d ? .64 : .72,
      d ? const Color(0x3057809A) : const Color(0xD4F9FDFF),
    );
    light(
      d ? .90 : .94,
      d ? .56 : .50,
      .54,
      .73,
      d ? const Color(0x3D328FA4) : const Color(0x578ADAD9),
    );
    light(
      .53,
      1.02,
      .68,
      .30,
      d ? const Color(0x1B316783) : const Color(0x3C73AFD2),
    );

    // Preserve V1's meniscus, but let its lower return dissolve into the water.
    // It is an ambient light field rather than a second outline around the shelf.
    final ribbon = Path()
      ..moveTo(w * .54, -h * .13)
      ..cubicTo(w * 1.08, h * .02, w * 1.18, h * .49, w * .69, h * .81)
      ..cubicTo(w * .46, h * .97, w * .73, h * 1.04, w * 1.08, h * .98)
      ..lineTo(w * 1.20, h * 1.12)
      ..lineTo(w * 1.22, -h * .15)
      ..close();
    canvas.drawPath(
      ribbon,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: d
              ? const [Color(0x032A6B86), Color(0x1C4D9FAF), Color(0x003C5E81)]
              : const [Color(0x03FFFFFF), Color(0x2CF5FDFF), Color(0x007AADC9)],
        ).createShader(rect),
    );
    final crest = Path()
      ..moveTo(w * .54, -h * .13)
      ..cubicTo(w * 1.08, h * .02, w * 1.18, h * .49, w * .69, h * .81)
      ..cubicTo(w * .46, h * .97, w * .73, h * 1.04, w * 1.08, h * .98);
    canvas.drawPath(
      crest,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            colors.light.withValues(alpha: .02),
            colors.light.withValues(alpha: d ? .14 : .28),
            colors.light.withValues(alpha: d ? .06 : .10),
            colors.light.withValues(alpha: 0),
          ],
          stops: const [0, .38, .70, 1],
        ).createShader(rect),
    );

    // A soft, compressed reflection gives a water horizon without a hard stripe.
    light(
      .59,
      .31,
      .86,
      .045,
      d ? const Color(0x143D879E) : const Color(0x35FFFFFF),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            colors.depth.withValues(alpha: d ? .12 : .04),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant LiquidStudyBackdropPainter oldDelegate) =>
      oldDelegate.colors.dark != colors.dark;
}
