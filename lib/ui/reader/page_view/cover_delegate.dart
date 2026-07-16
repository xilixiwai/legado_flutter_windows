import 'package:flutter/material.dart';
import 'page_delegate.dart';

class CoverDelegate extends SlidePageDelegate {
  CoverDelegate({required super.pageSize});

  @override
  void paint(Canvas canvas, Size size, Widget currentPage, Widget? nextPage, Widget? previousPage) {
    final progress = dragProgress.abs().clamp(0.0, 1.0);
    final isForward = direction == PageAnimationDirection.forward;

    if (progress == 0) {
      _paintWidget(canvas, size, currentPage, Offset.zero, 1.0);
      return;
    }

    if (isForward) {
      // 向左滑动 - 下一页覆盖当前页
      _paintWidget(canvas, size, currentPage, Offset.zero, 1.0);
      if (nextPage != null) {
        final offset = Offset(size.width * (1 - progress), 0);
        _paintWidget(canvas, size, nextPage, offset, 1.0);
      }
    } else {
      // 向右滑动 - 当前页向右移开，显示上一页
      if (previousPage != null) {
        _paintWidget(canvas, size, previousPage, Offset.zero, 1.0);
      }
      final offset = Offset(size.width * progress, 0);
      _paintWidget(canvas, size, currentPage, offset, 1.0);
    }
  }

  void _paintWidget(Canvas canvas, Size size, Widget widget, Offset offset, double opacity) {
    canvas.save();
    canvas.translate(offset.dx, offset.dy);

    // 设置透明度
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: opacity)
      ..blendMode = BlendMode.dstATop;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint() => true;
}
