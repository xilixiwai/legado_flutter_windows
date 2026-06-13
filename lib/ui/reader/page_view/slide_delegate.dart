import 'package:flutter/material.dart';
import 'page_delegate.dart';

class SlideDelegate extends SlidePageDelegate {
  SlideDelegate({required super.pageSize});

  @override
  void paint(Canvas canvas, Size size, Widget currentPage, Widget? nextPage, Widget? previousPage) {
    final progress = dragProgress.abs().clamp(0.0, 1.0);
    final isForward = direction == PageAnimationDirection.forward;

    if (progress == 0) {
      _paintWidget(canvas, size, currentPage, Offset.zero);
      return;
    }

    if (isForward) {
      // 向左滑动 - 显示下一页
      final currentOffset = Offset(-size.width * progress, 0);
      final nextOffset = Offset(size.width * (1 - progress), 0);

      _paintWidget(canvas, size, currentPage, currentOffset);
      if (nextPage != null) {
        _paintWidget(canvas, size, nextPage, nextOffset);
      }
    } else {
      // 向右滑动 - 显示上一页
      final currentOffset = Offset(size.width * progress, 0);
      final previousOffset = Offset(-size.width * (1 - progress), 0);

      _paintWidget(canvas, size, currentPage, currentOffset);
      if (previousPage != null) {
        _paintWidget(canvas, size, previousPage, previousOffset);
      }
    }
  }

  void _paintWidget(Canvas canvas, Size size, Widget widget, Offset offset) {
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    // 实际渲染需要使用 WidgetToImage 转换
    canvas.restore();
  }

  @override
  bool shouldRepaint() => true;
}
