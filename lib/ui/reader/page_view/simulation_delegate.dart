import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'page_delegate.dart';

class SimulationDelegate extends SlidePageDelegate {
  Offset _startPosition = Offset.zero;
  Offset _currentPosition = Offset.zero;
  bool _isForward = false;

  SimulationDelegate({required super.pageSize});

  @override
  void onStartPan(Offset position) {
    _startPosition = position;
    _currentPosition = position;
    _isForward = false;
  }

  @override
  void onUpdatePan(Offset position) {
    _currentPosition = position;
    _isForward = _currentPosition.dx < _startPosition.dx;
    super.onUpdatePan(Offset(
      _currentPosition.dx - _startPosition.dx,
      _currentPosition.dy - _startPosition.dy,
    ));
  }

  @override
  void paint(Canvas canvas, Size size, Widget currentPage, Widget? nextPage, Widget? previousPage) {
    if (dragProgress.abs() < 0.01) {
      _paintCurrentPage(canvas, size, currentPage);
      return;
    }

    if (_isForward) {
      _paintForwardTurn(canvas, size, currentPage, nextPage);
    } else {
      _paintBackwardTurn(canvas, size, previousPage, currentPage);
    }
  }

  void _paintCurrentPage(Canvas canvas, Size size, Widget page) {
    canvas.save();
    canvas.restore();
  }

  void _paintForwardTurn(Canvas canvas, Size size, Widget currentPage, Widget? nextPage) {
    final progress = dragProgress.abs().clamp(0.0, 1.0);
    final dx = size.width * progress;

    // 绘制当前页（被翻起的部分）
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width - dx, size.height));
    canvas.restore();

    // 绘制下一页
    if (nextPage != null) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(size.width - dx, 0, dx, size.height));
      canvas.restore();
    }

    // 绘制翻页效果
    _drawPageCurl(canvas, size, dx, true);
  }

  void _paintBackwardTurn(Canvas canvas, Size size, Widget? previousPage, Widget currentPage) {
    final progress = dragProgress.abs().clamp(0.0, 1.0);
    final dx = size.width * progress;

    // 绘制上一页
    if (previousPage != null) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, dx, size.height));
      canvas.restore();
    }

    // 绘制当前页
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(dx, 0, size.width - dx, size.height));
    canvas.restore();

    // 绘制翻页效果
    _drawPageCurl(canvas, size, dx, false);
  }

  void _drawPageCurl(Canvas canvas, Size size, double dx, bool isForward) {
    final shadowPaint = Paint()
      ..color = Colors.black.withOpacity(0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);

    final curlWidth = dx * 0.3;
    final shadowWidth = dx * 0.1;

    if (isForward) {
      // 绘制阴影
      final shadowPath = Path()
        ..moveTo(size.width - dx - shadowWidth, 0)
        ..lineTo(size.width - dx, 0)
        ..lineTo(size.width - dx, size.height)
        ..lineTo(size.width - dx - shadowWidth, size.height)
        ..close();

      canvas.drawPath(shadowPath, shadowPaint);

      // 绘制卷曲效果
      final curlPaint = Paint()
        ..color = Colors.white.withOpacity(0.8)
        ..style = PaintingStyle.fill;

      final curlPath = Path()
        ..moveTo(size.width - dx, 0)
        ..quadraticBezierTo(
          size.width - dx + curlWidth,
          size.height / 2,
          size.width - dx,
          size.height,
        )
        ..close();

      canvas.drawPath(curlPath, curlPaint);
    } else {
      // 绘制阴影
      final shadowPath = Path()
        ..moveTo(dx, 0)
        ..lineTo(dx + shadowWidth, 0)
        ..lineTo(dx + shadowWidth, size.height)
        ..lineTo(dx, size.height)
        ..close();

      canvas.drawPath(shadowPath, shadowPaint);

      // 绘制卷曲效果
      final curlPaint = Paint()
        ..color = Colors.white.withOpacity(0.8)
        ..style = PaintingStyle.fill;

      final curlPath = Path()
        ..moveTo(dx, 0)
        ..quadraticBezierTo(
          dx - curlWidth,
          size.height / 2,
          dx,
          size.height,
        )
        ..close();

      canvas.drawPath(curlPath, curlPaint);
    }
  }

  @override
  bool shouldRepaint() => true;
}
