import 'package:flutter/material.dart';
import 'page_delegate.dart';
import 'slide_delegate.dart';
import 'scroll_delegate.dart';
import 'cover_delegate.dart';
import 'simulation_delegate.dart';

enum PageFlipStyle { none, slide, scroll, cover, simulation }

class ReadPageView extends StatefulWidget {
  final List<Widget> pages;
  final int initialPage;
  final PageFlipStyle flipStyle;
  final Function(int page)? onPageChanged;
  final VoidCallback? onNextPage;
  final VoidCallback? onPreviousPage;

  const ReadPageView({
    super.key,
    required this.pages,
    this.initialPage = 0,
    this.flipStyle = PageFlipStyle.slide,
    this.onPageChanged,
    this.onNextPage,
    this.onPreviousPage,
  });

  @override
  State<ReadPageView> createState() => _ReadPageViewState();
}

class _ReadPageViewState extends State<ReadPageView> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late PageDelegate _delegate;
  int _currentPage = 0;
  bool _isAnimating = false;
  final ValueNotifier<double> _animationProgress = ValueNotifier(0.0);

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage;
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _animationController.addListener(() {
      _animationProgress.value = _animationController.value;
    });

    _animationController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _onAnimationComplete();
      }
    });

    _delegate = _createDelegate();
  }

  @override
  void didUpdateWidget(covariant ReadPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flipStyle != widget.flipStyle) {
      _delegate = _createDelegate();
    }
  }

  PageDelegate _createDelegate() {
    final size = MediaQuery.of(context).size;
    switch (widget.flipStyle) {
      case PageFlipStyle.none:
        return SlideDelegate(pageSize: size);
      case PageFlipStyle.slide:
        return SlideDelegate(pageSize: size);
      case PageFlipStyle.scroll:
        return ScrollDelegate(pageSize: size);
      case PageFlipStyle.cover:
        return CoverDelegate(pageSize: size);
      case PageFlipStyle.simulation:
        return SimulationDelegate(pageSize: size);
    }
  }

  void _onAnimationComplete() {
    setState(() {
      _isAnimating = false;
    });
    _animationController.reset();
  }

  void _onPanStart(DragStartDetails details) {
    if (_isAnimating) return;
    _delegate.onStartPan(details.globalPosition);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_isAnimating) return;
    _delegate.onUpdatePan(details.globalPosition);
    _animationProgress.value = _delegate.dragProgress.abs();
  }

  void _onPanEnd(DragEndDetails details) {
    if (_isAnimating) return;
    _delegate.onEndPan(details.velocity.pixelsPerSecond);

    final progress = _delegate.dragProgress;
    if (progress.abs() > 0.3 || details.velocity.pixelsPerSecond.dx.abs() > 500) {
      if (progress < 0 && _currentPage < widget.pages.length - 1) {
        _goToNextPage();
      } else if (progress > 0 && _currentPage > 0) {
        _goToPreviousPage();
      }
    }
  }

  void _goToNextPage() {
    if (_currentPage < widget.pages.length - 1) {
      setState(() {
        _isAnimating = true;
        _currentPage++;
      });
      _animationController.forward();
      widget.onPageChanged?.call(_currentPage);
      widget.onNextPage?.call();
    }
  }

  void _goToPreviousPage() {
    if (_currentPage > 0) {
      setState(() {
        _isAnimating = true;
        _currentPage--;
      });
      _animationController.forward();
      widget.onPageChanged?.call(_currentPage);
      widget.onPreviousPage?.call();
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _animationProgress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onHorizontalDragStart: _onPanStart,
      onHorizontalDragUpdate: _onPanUpdate,
      onHorizontalDragEnd: _onPanEnd,
      child: ValueListenableBuilder<double>(
        valueListenable: _animationProgress,
        builder: (context, progress, child) {
          return CustomPaint(
            painter: _PageViewPainter(
              delegate: _delegate,
              currentPage: widget.pages.isNotEmpty ? widget.pages[_currentPage] : const SizedBox(),
              nextPage: _currentPage < widget.pages.length - 1 ? widget.pages[_currentPage + 1] : null,
              previousPage: _currentPage > 0 ? widget.pages[_currentPage - 1] : null,
            ),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

class _PageViewPainter extends CustomPainter {
  final PageDelegate delegate;
  final Widget currentPage;
  final Widget? nextPage;
  final Widget? previousPage;

  _PageViewPainter({
    required this.delegate,
    required this.currentPage,
    this.nextPage,
    this.previousPage,
  });

  @override
  void paint(Canvas canvas, Size size) {
    delegate.paint(canvas, size, currentPage, nextPage, previousPage);
  }

  @override
  bool shouldRepaint(covariant _PageViewPainter oldDelegate) {
    return delegate.shouldRepaint();
  }
}
