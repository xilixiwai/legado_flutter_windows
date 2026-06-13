import 'package:flutter/material.dart';

enum PageAnimationDirection { forward, backward }

abstract class PageDelegate {
  Size pageSize;
  AnimationController? animationController;

  PageDelegate({required this.pageSize});

  void setAnimationController(AnimationController controller) {
    animationController = controller;
  }

  void onStartPan(Offset position);

  void onUpdatePan(Offset position);

  void onEndPan(Offset velocity);

  double get dragProgress;

  void paint(Canvas canvas, Size size, Widget currentPage, Widget? nextPage, Widget? previousPage);

  bool shouldRepaint();
}

abstract class SlidePageDelegate extends PageDelegate {
  double _dragOffset = 0;
  PageAnimationDirection _direction = PageAnimationDirection.forward;

  SlidePageDelegate({required super.pageSize});

  @override
  void onStartPan(Offset position) {
    _dragOffset = 0;
  }

  @override
  void onUpdatePan(Offset position) {
    _dragOffset = position.dx;
    _direction = _dragOffset < 0
        ? PageAnimationDirection.forward
        : PageAnimationDirection.backward;
  }

  @override
  void onEndPan(Offset velocity) {
    if (animationController == null) return;

    final shouldChange = _dragOffset.abs() > pageSize.width / 3 ||
        velocity.dx.abs() > 500;

    if (shouldChange) {
      final target = _direction == PageAnimationDirection.forward ? -1.0 : 1.0;
      animationController!.animateTo(target, duration: const Duration(milliseconds: 300));
    } else {
      animationController!.animateTo(0, duration: const Duration(milliseconds: 300));
    }
  }

  @override
  double get dragProgress => _dragOffset / pageSize.width;

  PageAnimationDirection get direction => _direction;
}
