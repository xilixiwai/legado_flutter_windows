import 'package:flutter/material.dart';
import 'page_delegate.dart';

class ScrollDelegate extends SlidePageDelegate {
  ScrollDelegate({required super.pageSize});

  @override
  void paint(Canvas canvas, Size size, Widget currentPage, Widget? nextPage, Widget? previousPage) {
    final progress = dragProgress.abs().clamp(0.0, 1.0);
    final isForward = direction == PageAnimationDirection.forward;

    if (progress == 0) {
      _paintWidget(canvas, size, currentPage, Offset.zero);
      return;
    }

    if (isForward) {
      // 向上滑动 - 显示下一页
      final currentOffset = Offset(0, -size.height * progress);
      final nextOffset = Offset(0, size.height * (1 - progress));

      _paintWidget(canvas, size, currentPage, currentOffset);
      if (nextPage != null) {
        _paintWidget(canvas, size, nextPage, nextOffset);
      }
    } else {
      // 向下滑动 - 显示上一页
      final currentOffset = Offset(0, size.height * progress);
      final previousOffset = Offset(0, -size.height * (1 - progress));

      _paintWidget(canvas, size, currentPage, currentOffset);
      if (previousPage != null) {
        _paintWidget(canvas, size, previousPage, previousOffset);
      }
    }
  }

  @override
  void onUpdatePan(Offset position) {
    // 滚动翻页使用垂直方向
    final adjustedPosition = Offset(0, position.dy);
    super.onUpdatePan(adjustedPosition);
  }

  void _paintWidget(Canvas canvas, Size size, Widget widget, Offset offset) {
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.restore();
  }

  @override
  bool shouldRepaint() => true;
}
