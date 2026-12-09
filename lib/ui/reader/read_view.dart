import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/moon_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'page_entities/text_page.dart';
import 'page_entities/text_line.dart';
import 'page_entities/read_config.dart';
import 'page_entities/page_flip_style.dart';
import 'painter/text_page_painter.dart';
import 'simulation/simulation_curl_geometry.dart';
import 'simulation/simulation_page_painter.dart';
import '../settings/replace_rule_edit_page.dart';
import '../../utils/logger.dart';
import 'package:url_launcher/url_launcher.dart';

typedef BoundaryPageResolver = Future<TextPage?> Function();
typedef PageTurnCallback = FutureOr<void> Function();

/// A one-shot request used by ReadPage's keyboard handler to let ReadView own
/// the visual turn. The business callback still runs only after the animation
/// completes, preserving the existing page/generation gates in ReadPage.
final class SimulationTurnRequest {
  const SimulationTurnRequest({required this.forward, required this.serial});

  final bool forward;
  final int serial;
}

const double _chapterBoundarySpacing = 48;

enum _SelectionHandle { start, end }

double _pageContentHeight(TextPage page) {
  return page.lines.fold<double>(
    0,
    (height, line) => height + line.topSpacing + line.lineHeight,
  );
}

double _scrollPageExtent(TextPage page, TextPage adjacentPage) {
  final chapterSpacing = page.chapterIndex == adjacentPage.chapterIndex
      ? 0.0
      : _chapterBoundarySpacing;
  return _pageContentHeight(page) + chapterSpacing;
}

double _stackedScrollPageOffset({
  required TextPage fromPage,
  required TextPage toPage,
  required double offset,
  required bool isForward,
}) {
  return isForward
      ? _scrollPageExtent(fromPage, toPage) - offset
      : -_scrollPageExtent(toPage, fromPage) - offset;
}

class ReadView extends StatefulWidget {
  final TextPage page;
  final ReadConfig config;
  final ui.Image? backgroundImage;
  final Map<String, ui.Image> inlineImages;
  final TextPage? nextPage;
  final TextPage? previousPage;
  final TextPage? nextNextPage;
  final TextPage? previousPreviousPage;
  final BoundaryPageResolver? resolveNextBoundaryPage;
  final BoundaryPageResolver? resolvePreviousBoundaryPage;
  final BoundaryPageResolver? resolveNextSecondaryBoundaryPage;
  final BoundaryPageResolver? resolvePreviousSecondaryBoundaryPage;
  final PageFlipStyle flipStyle;
  final PageTurnCallback? onNextPage;
  final PageTurnCallback? onPreviousPage;
  final ValueListenable<SimulationTurnRequest?>? simulationTurnRequests;
  final ValueListenable<int>? turnInvalidations;
  final VoidCallback? onToggleMenu;
  final VoidCallback? onUserInteraction;
  final Function(int lineIndex)? onLineTap;
  final FutureOr<void> Function(String target)? onLinkTap;
  final Function(String selectedText)? onSearch;
  final FutureOr<void> Function()? onReplaceRulesChanged;

  /// 搜索关键词（持久高亮）
  final String? searchKeyword;

  /// 搜索命中在章节内的绝对偏移（用于单命中高亮）
  final int? searchHitStartOffset;
  final int? searchHitEndOffset;
  final int searchHighlightVersion;
  final ValueListenable<String?>? epubLinkHighlight;

  /// 当前页在章节内容中的起始偏移
  final int pageStartOffset;

  const ReadView({
    super.key,
    required this.page,
    required this.config,
    this.backgroundImage,
    this.inlineImages = const {},
    this.nextPage,
    this.previousPage,
    this.nextNextPage,
    this.previousPreviousPage,
    this.resolveNextBoundaryPage,
    this.resolvePreviousBoundaryPage,
    this.resolveNextSecondaryBoundaryPage,
    this.resolvePreviousSecondaryBoundaryPage,
    this.flipStyle = PageFlipStyle.none,
    this.onNextPage,
    this.onPreviousPage,
    this.simulationTurnRequests,
    this.turnInvalidations,
    this.onToggleMenu,
    this.onUserInteraction,
    this.onLineTap,
    this.onLinkTap,
    this.onSearch,
    this.onReplaceRulesChanged,
    this.searchKeyword,
    this.searchHitStartOffset,
    this.searchHitEndOffset,
    this.searchHighlightVersion = 0,
    this.epubLinkHighlight,
    this.pageStartOffset = 0,
  });

  @override
  State<ReadView> createState() => _ReadViewState();
}

class _ReadViewState extends State<ReadView>
    with SingleTickerProviderStateMixin {
  final int _currentLineIndex = -1;
  bool _selectionActive = false; // 按住延迟后激活
  Timer? _selectionHoldTimer;
  Stopwatch? _holdElapsed;
  int? _activePointer;
  VelocityTracker? _pointerVelocity;
  Offset? _lastPointerPosition;
  bool _pointerMoved = false;
  bool _pointerTurnBlocked = false;
  _SelectionHandle? _draggingSelectionHandle;
  Offset _handleDragOffset = Offset.zero;
  Offset? _panStartLocalPosition;
  Offset _panTotalDelta = Offset.zero;
  bool _isPageSwipe = false;
  bool _isScrollDrag = false;
  int? _panAnchorLine; // 按住时的起始行
  int? _panAnchorChar; // 按住时的起始字符
  int? _selStartLine;
  int? _selStartChar;
  int? _selEndLine;
  int? _selEndChar;
  bool _showToolbar = false;
  String? _selectedText;
  Offset? _toolbarPos;

  // 翻页动画相关
  bool _isAnimating = false;
  bool _isResolvingTurn = false;
  AnimationController? _animController;
  TextPage? _animFromPage;
  TextPage? _animToPage;
  bool _isForward = true;
  double _scrollVisualOffset = 0;
  TextPage? _scrollPreviewPage;
  TextPage? _scrollSecondaryPreviewPage;
  TextPage? _idleScrollNextPage;
  TextPage? _idleScrollSecondaryPage;
  int _idleScrollRequest = 0;
  bool _scrollPreviewForward = true;
  bool _selectionOnScrollPreviewPage = false;
  SimulationCorner? _simulationCorner;
  Offset? _simulationTouch;
  Offset? _simulationDragOrigin;
  bool _simulationDragActive = false;
  bool _selectionGestureBlocked = false;
  Offset? _simulationSettleFrom;
  Offset? _simulationSettleTarget;
  bool _turnCommitRequested = false;
  Curve _simulationAnimationCurve = Curves.easeInOutCubic;
  int _turnEpoch = 0;
  int _activeTurnEpoch = 0;
  Size? _lastLayoutSize;
  int _lastKeyboardRequestSerial = 0;

  // 鼠标滚轮翻页相关
  DateTime _lastScrollTime = DateTime.now();
  static const int _minScrollIntervalMs = 150; // 最小翻页间隔（毫秒）
  static const double _scrollThreshold = 30.0; // 滚动阈值（像素）
  double _scrollAccumulator = 0;

  // 选中按住延迟
  static const Duration _holdDuration = Duration(milliseconds: 260);
  static const double _selectionSlop = 24;
  static const double _directionSlop = 24;
  static const double _swipeMinDistance = 72;
  static const double _swipeMinVelocity = 520;
  static const double _swipeAxisRatio = 1.2;

  @override
  void initState() {
    super.initState();
    widget.epubLinkHighlight?.addListener(_revealEpubLinkHighlight);
    widget.simulationTurnRequests?.addListener(_handleSimulationTurnRequest);
    widget.turnInvalidations?.addListener(_handleTurnInvalidation);
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _animController!.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _onAnimComplete();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_prepareIdleScrollPages());
        _revealEpubLinkHighlight();
      }
    });
  }

  @override
  void dispose() {
    widget.epubLinkHighlight?.removeListener(_revealEpubLinkHighlight);
    widget.simulationTurnRequests?.removeListener(_handleSimulationTurnRequest);
    widget.turnInvalidations?.removeListener(_handleTurnInvalidation);
    _invalidateActiveTurn();
    _animController?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ReadView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.epubLinkHighlight != widget.epubLinkHighlight) {
      oldWidget.epubLinkHighlight?.removeListener(_revealEpubLinkHighlight);
      widget.epubLinkHighlight?.addListener(_revealEpubLinkHighlight);
    }
    if (oldWidget.simulationTurnRequests != widget.simulationTurnRequests) {
      oldWidget.simulationTurnRequests?.removeListener(
        _handleSimulationTurnRequest,
      );
      widget.simulationTurnRequests?.addListener(_handleSimulationTurnRequest);
    }
    if (oldWidget.turnInvalidations != widget.turnInvalidations) {
      oldWidget.turnInvalidations?.removeListener(_handleTurnInvalidation);
      widget.turnInvalidations?.addListener(_handleTurnInvalidation);
    }
    if (oldWidget.page != widget.page ||
        oldWidget.flipStyle != widget.flipStyle ||
        oldWidget.config != widget.config ||
        oldWidget.backgroundImage != widget.backgroundImage ||
        !identical(oldWidget.inlineImages, widget.inlineImages) ||
        oldWidget.nextPage != widget.nextPage ||
        oldWidget.previousPage != widget.previousPage) {
      _invalidateActiveTurn();
    }
    if (oldWidget.page != widget.page ||
        oldWidget.flipStyle != widget.flipStyle) {
      _clearSelection();
      _resetScrollPreview();
      _idleScrollNextPage = null;
      _idleScrollSecondaryPage = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_prepareIdleScrollPages());
      });
    }
  }

  Future<void> _prepareIdleScrollPages() async {
    if (widget.flipStyle != PageFlipStyle.scroll) return;
    final request = ++_idleScrollRequest;
    final currentPage = widget.page;

    try {
      final nextPage =
          widget.nextPage ?? await widget.resolveNextBoundaryPage?.call();
      if (nextPage == null) return;
      final secondaryPage =
          widget.nextNextPage ??
          await widget.resolveNextSecondaryBoundaryPage?.call();
      if (!mounted ||
          request != _idleScrollRequest ||
          widget.page != currentPage ||
          widget.flipStyle != PageFlipStyle.scroll ||
          (_idleScrollNextPage == nextPage &&
              _idleScrollSecondaryPage == secondaryPage)) {
        return;
      }
      setState(() {
        _idleScrollNextPage = nextPage;
        _idleScrollSecondaryPage = secondaryPage;
      });
    } catch (error) {
      LogHelper.warning('[滚动] 静止页预览失败', error: error);
    }
  }

  void _revealEpubLinkHighlight() {
    final target = widget.epubLinkHighlight?.value;
    if (target == null) return;
    // ReadPage sets the target notifier before its new page reaches this State.
    // Position once after that rebuild; ordinary page changes must not recenter.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.epubLinkHighlight?.value == target) {
        _centerEpubLinkHighlight(target);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _centerEpubLinkHighlight(String target) {
    if (widget.flipStyle != PageFlipStyle.scroll) return;
    final range = widget.page.highlightRangeForTarget(target);
    final box = context.findRenderObject() as RenderBox?;
    if (range == null || box == null || !box.hasSize) return;
    final padding = widget.config.pagePaddingVertical;
    final viewport = box.size.height - padding * 2;
    if (viewport <= 0) return;

    // Use the same line extents and existing adjacent pages as the scroll painter.
    // Stay in the target chapter; do not fetch another chapter to create space.
    TextPage? sameChapter(TextPage? page) =>
        page?.chapterIndex == widget.page.chapterIndex ? page : null;
    final next = sameChapter(widget.nextPage);
    final secondary = next == null ? null : sameChapter(widget.nextNextPage);
    final previous = sameChapter(widget.previousPage);
    double before(TextPage page, int line) => page.lines
        .take(line)
        .fold(
          0.0,
          (height, line) => height + line.topSpacing + line.lineHeight,
        );
    final top =
        padding +
        before(widget.page, range.start) +
        widget.page.lines[range.start].topSpacing;
    var bottom = padding + before(widget.page, range.end);
    var contentHeight = _pageContentHeight(widget.page);
    var continues = range.end == widget.page.lines.length;
    for (final page in [next, secondary]) {
      if (page == null) break;
      final continuation = continues
          ? page.highlightRangeForTarget(target)
          : null;
      if (continuation != null) {
        bottom = padding + contentHeight + before(page, continuation.end);
      }
      continues = continuation?.end == page.lines.length;
      contentHeight += _pageContentHeight(page);
    }

    // A target taller than the viewport retains its beginning for reading.
    final desired = bottom - top > viewport
        ? top - padding
        : (top + bottom - box.size.height) / 2;
    final maxOffset = next == null
        ? 0.0
        : (contentHeight - viewport).clamp(
            0.0,
            _pageContentHeight(widget.page),
          );
    final minOffset = previous == null ? 0.0 : -_pageContentHeight(previous);
    final adjusted = desired.clamp(minOffset, maxOffset).toDouble();
    if (adjusted == _scrollVisualOffset) return;
    setState(() {
      _scrollVisualOffset = adjusted;
      if (adjusted == 0) {
        _resetScrollPreview();
      } else {
        _scrollPreviewForward = adjusted > 0;
        _scrollPreviewPage = adjusted > 0 ? next : previous;
        _scrollSecondaryPreviewPage = adjusted > 0
            ? secondary
            : sameChapter(widget.previousPreviousPage);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerSignal: _handlePointerSignal,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              // Retain ownership of taps against ReadPage's outer menu tap.
              // All content arbitration still runs in the single pointer path.
              onTap: () {},
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _handlePointerDown,
                onPointerMove: _handlePointerMove,
                onPointerUp: _handlePointerUp,
                onPointerCancel: _handlePointerCancel,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size = constraints.biggest;
                    if (_lastLayoutSize != null && _lastLayoutSize != size) {
                      _invalidateActiveTurn();
                    }
                    _lastLayoutSize = size;
                    return CustomPaint(painter: _buildPainter());
                  },
                ),
              ),
            ),
          ),
          if (_selStartLine != null && _selEndLine != null) ...[
            _buildSelectionHandle(_SelectionHandle.start),
            _buildSelectionHandle(_SelectionHandle.end),
          ],
          if (_showToolbar) _buildToolbar(),
        ],
      ),
    );
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      widget.onUserInteraction?.call();
      _handleMouseScroll(event);
    }
  }

  void _handleMouseScroll(PointerScrollEvent event) {
    if (_turnInputBlocked || _activePointer != null) return;
    if (widget.flipStyle == PageFlipStyle.scroll) {
      _handleContinuousScroll(event);
      return;
    }

    final now = DateTime.now();
    final timeSinceLastScroll = now.difference(_lastScrollTime).inMilliseconds;
    const triggerThreshold = _scrollThreshold;
    const minInterval = _minScrollIntervalMs;

    // 累积滚动距离
    _scrollAccumulator += event.scrollDelta.dy;

    // 判断是否应该翻页
    final shouldTurnPage = _scrollAccumulator.abs() >= triggerThreshold;
    final hasEnoughInterval = timeSinceLastScroll >= minInterval;

    if (shouldTurnPage && hasEnoughInterval) {
      LogHelper.debug(
        '[翻页] 鼠标滚轮触发: delta=${event.scrollDelta.dy}, accumulator=$_scrollAccumulator',
        module: DebugFlags.pageFlipKey,
      );
      // 确定翻页方向并执行
      _turnPage(forward: _scrollAccumulator > 0);

      // 重置状态
      _scrollAccumulator = 0;
      _lastScrollTime = now;
    } else if (shouldTurnPage && !hasEnoughInterval) {
      // 达到阈值但时间间隔不够，保留部分累积值以便下次快速触发
      _scrollAccumulator = _scrollAccumulator > 0
          ? _scrollAccumulator - triggerThreshold
          : _scrollAccumulator + triggerThreshold;
    }

    // 防止累积值过大（超过3倍阈值时重置）
    if (_scrollAccumulator.abs() > triggerThreshold * 3) {
      _scrollAccumulator = 0;
    }
  }

  Future<void> _handleContinuousScroll(PointerScrollEvent event) async {
    await _applyContinuousScroll(event.scrollDelta.dy);
  }

  Future<void> _applyContinuousScroll(double delta) async {
    if (_isAnimating || _isResolvingTurn || _hasActiveSelection) return;
    if (delta == 0) return;

    final forward = delta > 0;
    final previewPage = await _resolveScrollPreview(forward);
    if (!mounted || previewPage == null) return;

    if (_scrollPreviewForward != forward) {
      _scrollVisualOffset = 0;
    }

    final currentPageExtent = _scrollPageExtent(widget.page, previewPage);
    final previewPageExtent = _scrollPageExtent(previewPage, widget.page);
    if (currentPageExtent <= 0 || previewPageExtent <= 0) return;

    final maxDelta = ((forward ? currentPageExtent : previewPageExtent) * 0.32)
        .clamp(48.0, 240.0)
        .toDouble();
    final cappedDelta = delta.clamp(-maxDelta, maxDelta).toDouble();
    final nextOffset = forward
        ? (_scrollVisualOffset + cappedDelta).clamp(0.0, currentPageExtent)
        : (_scrollVisualOffset + cappedDelta).clamp(-previewPageExtent, 0.0);

    setState(() {
      _scrollPreviewForward = forward;
      _scrollPreviewPage = previewPage;
      _scrollVisualOffset = nextOffset.toDouble();
    });
    unawaited(_resolveSecondaryScrollPreview(forward, previewPage));

    final reachedBoundary = forward
        ? _scrollVisualOffset >= currentPageExtent
        : _scrollVisualOffset.abs() >= previewPageExtent;
    if (reachedBoundary) {
      LogHelper.debug(
        '[翻页] 滚动翻页提交: forward=$forward, offset=$_scrollVisualOffset, currentExtent=$currentPageExtent, previewExtent=$previewPageExtent',
        module: DebugFlags.pageFlipKey,
      );
      unawaited(_commitScrollTurn(forward));
    }
  }

  Future<TextPage?> _resolveScrollPreview(bool forward) async {
    final localPage = forward ? widget.nextPage : widget.previousPage;
    if (localPage != null) return localPage;

    final resolver = forward
        ? widget.resolveNextBoundaryPage
        : widget.resolvePreviousBoundaryPage;
    if (resolver == null) return null;

    _isResolvingTurn = true;
    LogHelper.debug(
      '[翻页] 边界页预览开始: forward=$forward',
      module: DebugFlags.pageFlipKey,
    );
    try {
      return await resolver().timeout(
        const Duration(milliseconds: 1500),
        onTimeout: () => null,
      );
    } catch (e) {
      LogHelper.warning('[滚动] 边界页预览失败', error: e);
      return null;
    } finally {
      _isResolvingTurn = false;
    }
  }

  Future<void> _resolveSecondaryScrollPreview(
    bool forward,
    TextPage previewPage,
  ) async {
    TextPage? secondaryPage;
    try {
      final localPage = forward
          ? widget.nextNextPage
          : widget.previousPreviousPage;
      final resolver = forward
          ? widget.resolveNextSecondaryBoundaryPage
          : widget.resolvePreviousSecondaryBoundaryPage;
      secondaryPage = localPage ?? (resolver == null ? null : await resolver());
    } catch (error) {
      LogHelper.warning('[滚动] 次相邻页预览失败', error: error);
      return;
    }
    if (!mounted ||
        _scrollPreviewForward != forward ||
        _scrollPreviewPage != previewPage ||
        _scrollSecondaryPreviewPage == secondaryPage) {
      return;
    }
    setState(() {
      _scrollSecondaryPreviewPage = secondaryPage;
    });
  }

  Future<void> _commitScrollTurn(bool forward) async {
    if (_isResolvingTurn) return;
    _isResolvingTurn = true;
    try {
      final callback = forward ? widget.onNextPage : widget.onPreviousPage;
      if (callback != null) await callback();
    } finally {
      if (mounted) {
        setState(() {
          _isResolvingTurn = false;
          _resetScrollPreview();
        });
      }
    }
  }

  void _resetScrollPreview() {
    _scrollVisualOffset = 0;
    _scrollPreviewPage = null;
    _scrollSecondaryPreviewPage = null;
  }

  void _handleTapUp(TapUpDetails details) {
    if (_turnInputBlocked) {
      if (_hasActiveSelection) _dismissToolbar();
      return;
    }

    // 工具条显示时点击任意位置先消失工具条
    if (_showToolbar) {
      _dismissToolbar();
      return;
    }

    final screenWidth = (context.findRenderObject() as RenderBox).size.width;
    final tapX = details.localPosition.dx;

    final lineIndex = _getLineIndexAtPosition(details.localPosition.dy);
    if (lineIndex >= 0) {
      final page = _selectionPage;
      final line = page.lines[lineIndex];
      final pageWidth =
          (context.findRenderObject() as RenderBox?)?.size.width ?? screenWidth;
      final lineStartX = _lineStartX(line, pageWidth);
      final positions = line.characterLefts(
        pageWidth - widget.config.pagePaddingHorizontal * 2,
        justify: _usesDefaultJustify(line),
      );
      final hitWidth = positions.isEmpty
          ? line.lineWidth
          : line.characterRight(line.chars.length - 1, positions);
      const hitSlop = 4.0;
      if (details.localPosition.dx >= lineStartX - hitSlop &&
          details.localPosition.dx <= lineStartX + hitWidth + hitSlop) {
        final target = _getLinkTargetAtPosition(
          line,
          details.localPosition.dx,
          lineStartX,
          lineY:
              details.localPosition.dy -
              _selectionPageOffset() -
              widget.config.pagePaddingVertical -
              line.topSpacing -
              page.lines
                  .take(lineIndex)
                  .fold<double>(0, (v, l) => v + l.topSpacing + l.lineHeight),
        );
        if (line.chars.any((char) => char.isLink)) {
          LogHelper.info(
            '[EPUB-TAP] x=${details.localPosition.dx.toStringAsFixed(1)} '
            'y=${details.localPosition.dy.toStringAsFixed(1)} line=$lineIndex '
            'lineStart=${lineStartX.toStringAsFixed(1)} '
            'relativeX=${(details.localPosition.dx - lineStartX).toStringAsFixed(1)} '
            'target=${target ?? '<none>'} text="${line.lineText}"',
          );
        }
        if (target != null && widget.onLinkTap != null) {
          widget.onUserInteraction?.call();
          unawaited(Future.sync(() => widget.onLinkTap!(target)));
          return;
        }
      }
    }

    if (_selStartLine != null || _selEndLine != null || _selectionActive) {
      _dismissToolbar();
      return;
    }

    // 左侧 1/3 区域点击 - 上一页
    if (tapX < screenWidth / 3) {
      LogHelper.debug('[翻页] 点击左侧上一页', module: DebugFlags.pageFlipKey);
      _turnPage(forward: false, clickY: details.localPosition.dy);
      return;
    }

    // 右侧 1/3 区域点击 - 下一页
    if (tapX > screenWidth * 2 / 3) {
      LogHelper.debug('[翻页] 点击右侧下一页', module: DebugFlags.pageFlipKey);
      _turnPage(forward: true, clickY: details.localPosition.dy);
      return;
    }

    // 中间 1/3 区域点击 - 显示菜单
    widget.onToggleMenu?.call();
  }

  Future<void> _turnPage({
    required bool forward,
    double? clickY,
    bool keyboard = false,
  }) async {
    if (_turnInputBlocked) return;
    final toPage = forward ? widget.nextPage : widget.previousPage;
    if (widget.flipStyle != PageFlipStyle.none && toPage != null) {
      final box = context.findRenderObject() as RenderBox?;
      final size = box?.size ?? Size.zero;
      final corner = widget.flipStyle == PageFlipStyle.simulation
          ? selectSimulationCorner(size, isForward: forward, clickY: clickY)
          : null;
      _startAnimation(
        toPage,
        forward,
        corner: corner,
        duration: widget.flipStyle == PageFlipStyle.simulation
            ? (keyboard
                  ? simulationKeyboardCurlDuration
                  : simulationTapCurlDuration)
            : null,
        curve: Curves.easeInOutCubic,
        commit: true,
      );
      return;
    }
    if (widget.flipStyle != PageFlipStyle.none) {
      final resolver = forward
          ? widget.resolveNextBoundaryPage
          : widget.resolvePreviousBoundaryPage;
      if (resolver != null) {
        final requestEpoch = ++_turnEpoch;
        final sourcePage = widget.page;
        _isResolvingTurn = true;
        TextPage? boundaryPage;
        try {
          boundaryPage = await resolver().timeout(
            const Duration(milliseconds: 1500),
            onTimeout: () => null,
          );
        } catch (e) {
          LogHelper.warning('[动画] 边界页预览失败', error: e);
        } finally {
          if (requestEpoch == _turnEpoch) _isResolvingTurn = false;
        }
        if (!mounted ||
            requestEpoch != _turnEpoch ||
            widget.page != sourcePage) {
          return;
        }
        if (boundaryPage != null) {
          final box = context.findRenderObject() as RenderBox?;
          final size = box?.size ?? Size.zero;
          final corner = widget.flipStyle == PageFlipStyle.simulation
              ? selectSimulationCorner(size, isForward: forward, clickY: clickY)
              : null;
          _startAnimation(
            boundaryPage,
            forward,
            corner: corner,
            duration: widget.flipStyle == PageFlipStyle.simulation
                ? (keyboard
                      ? simulationKeyboardCurlDuration
                      : simulationTapCurlDuration)
                : null,
            curve: Curves.easeInOutCubic,
            commit: true,
          );
          return;
        }
      }
    }
    if (forward) {
      final callback = widget.onNextPage;
      if (callback != null) unawaited(Future.sync(callback));
    } else {
      final callback = widget.onPreviousPage;
      if (callback != null) unawaited(Future.sync(callback));
    }
  }

  TextPage get _selectionPage =>
      _selectionOnScrollPreviewPage && _scrollPreviewPage != null
      ? _scrollPreviewPage!
      : widget.page;

  double _selectionPageOffset() {
    if (_scrollPreviewPage == null || _scrollVisualOffset == 0) return 0;
    if (_selectionOnScrollPreviewPage) {
      return _stackedScrollPageOffset(
        fromPage: widget.page,
        toPage: _scrollPreviewPage!,
        offset: _scrollVisualOffset,
        isForward: _scrollPreviewForward,
      );
    }
    return -_scrollVisualOffset;
  }

  bool _isPreviewPageAtPosition(double y) {
    final previewPage = _scrollPreviewPage;
    if (previewPage == null || _scrollVisualOffset == 0) return false;
    final offset = _stackedScrollPageOffset(
      fromPage: widget.page,
      toPage: previewPage,
      offset: _scrollVisualOffset,
      isForward: _scrollPreviewForward,
    );
    return _getLineIndexInPage(previewPage, y - offset) >= 0;
  }

  int _getLineIndexAtPosition(double y) {
    return _getLineIndexInPage(_selectionPage, y - _selectionPageOffset());
  }

  int _getLineIndexInPage(TextPage page, double y) {
    var currentY = widget.config.pagePaddingVertical;

    for (var i = 0; i < page.lines.length; i++) {
      final line = page.lines[i];
      currentY += line.topSpacing;
      if (y >= currentY && y < currentY + line.lineHeight) {
        return i;
      }
      currentY += line.lineHeight;
    }

    return -1;
  }

  // === 文本选中 ===
  int _getCharIndexAtPosition(int lineIndex, double x) {
    final page = _selectionPage;
    if (lineIndex < 0 || lineIndex >= page.lines.length) return 0;
    final line = page.lines[lineIndex];
    final text = line.lineText;
    if (text.isEmpty) return 0;

    final pageWidth =
        (context.findRenderObject() as RenderBox?)?.size.width ??
        MediaQuery.of(context).size.width;
    final lineStartX = _lineStartX(line, pageWidth);
    final relativeX = x - lineStartX;
    if (relativeX <= 0) return 0;
    final characterPositions = line.characterLefts(
      pageWidth - widget.config.pagePaddingHorizontal * 2,
      justify: _usesDefaultJustify(line),
    );
    for (var i = 0; i < line.chars.length; i++) {
      final currentX = characterPositions[i];
      final nextX = line.characterRight(i, characterPositions);
      if (relativeX < (currentX + nextX) / 2) return i;
    }
    return line.charCount;
  }

  double _lineStartX(TextLine line, double pageWidth) {
    return line.leftInPage(pageWidth, widget.config.pagePaddingHorizontal);
  }

  bool _usesDefaultJustify(TextLine line) =>
      !line.isTitle &&
      !line.isEpubStyled &&
      line.alignment == TextLineAlignment.left &&
      widget.config.enableJustify;

  String? _getLinkTargetAtPosition(
    TextLine line,
    double x,
    double lineStartX, {
    double? lineY,
  }) {
    if (line.isImage) {
      final width =
          (context.findRenderObject() as RenderBox?)?.size.width ??
          MediaQuery.of(context).size.width;
      return line
              .imageRect(width, widget.config.pagePaddingHorizontal, 0)
              .contains(Offset(x, lineY ?? 0))
          ? line.imageLinkTarget
          : null;
    }
    if (line.chars.isEmpty || line.lineWidth <= 0) return null;
    if (line.usesCharacterGeometry || _usesDefaultJustify(line)) {
      final width =
          (context.findRenderObject() as RenderBox?)?.size.width ??
          MediaQuery.of(context).size.width;
      final positions = line.characterLefts(
        width - widget.config.pagePaddingHorizontal * 2,
        justify: _usesDefaultJustify(line),
      );
      final relative = x - lineStartX;
      for (var i = 0; i < line.chars.length; i++) {
        if (relative >= positions[i] &&
            relative < line.characterRight(i, positions)) {
          if (line.usesCharacterGeometry &&
              lineY != null &&
              !line
                  .characterRect(i, positions)
                  .contains(Offset(relative, lineY))) {
            return null;
          }
          return line.chars[i].linkTarget;
        }
      }
      return null;
    }
    final relativeX = (x - lineStartX).clamp(0.0, line.lineWidth);

    // 脚注气泡会比原始上标字符略宽，并向右留出视觉间距。先按实际气泡
    // 覆盖范围命中，避免点击圆角标记右侧时落到后一个普通字符上。
    for (final run in collectSuperscriptLinkRuns(line.chars)) {
      final visualStart = run.startX;
      // run.width 已包含圆形标记及前后留白，不能再向右扩展，否则会把
      // 后续正文字符误判成注号点击。
      final visualEnd = run.startX + run.width;
      if (relativeX >= visualStart && relativeX <= visualEnd) {
        return run.chars.first.linkTarget;
      }
    }

    var currentX = 0.0;
    for (final char in line.chars) {
      currentX += char.width;
      if (relativeX <= currentX) return char.linkTarget;
    }
    return null;
  }

  // One pointer owns content selection, handle movement, or page movement.
  // Raw pointer events keep the hold timer alive inside the touch-slop region;
  // there is no second gesture recognizer competing with content selection.
  void _handlePointerDown(PointerDownEvent event) {
    if (_activePointer != null || event.buttons != kPrimaryButton) return;
    _activePointer = event.pointer;
    _holdElapsed = Stopwatch()..start();
    _pointerVelocity = VelocityTracker.withKind(event.kind)
      ..addPosition(event.timeStamp, event.localPosition);
    _panStartLocalPosition = _lastPointerPosition = event.localPosition;
    _panTotalDelta = Offset.zero;
    _pointerMoved = false;
    _pointerTurnBlocked = _isAnimating || _isResolvingTurn;
    _selectionGestureBlocked = _hasActiveSelection;
    widget.onUserInteraction?.call();

    if (_selectionGestureBlocked) {
      _draggingSelectionHandle = _hitSelectionHandle(event.localPosition);
      if (_draggingSelectionHandle != null) {
        final line =
            _selectionPage.lines[(_draggingSelectionHandle ==
                    _SelectionHandle.start
                ? _selStartLine
                : _selEndLine)!];
        _handleDragOffset =
            event.localPosition -
            _selectionHandlePosition(_draggingSelectionHandle!) +
            Offset(0, line.lineHeight / 2 + 10);
        setState(() => _showToolbar = false);
      }
      return;
    }
    _selectionOnScrollPreviewPage = _isPreviewPageAtPosition(
      event.localPosition.dy,
    );
    _panAnchorLine = _getLineIndexAtPosition(event.localPosition.dy);
    if (_panAnchorLine! < 0 ||
        _selectionPage.lines[_panAnchorLine!].chars.isEmpty) {
      _panAnchorLine = null;
      return;
    }
    _panAnchorChar = _getCharIndexAtPosition(
      _panAnchorLine!,
      event.localPosition.dx,
    );
    _selectionHoldTimer = Timer(_holdDuration, _activateSelectionIfLongPressed);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer) return;
    // Also honor an elapsed hold if event delivery or the timer was delayed.
    if (_selectionHoldTimer != null &&
        (_holdElapsed?.elapsed ?? Duration.zero) >= _holdDuration) {
      _selectionHoldTimer?.cancel();
      _activateSelectionIfLongPressed();
    }
    _pointerVelocity?.addPosition(event.timeStamp, event.localPosition);
    final delta = event.localPosition - _lastPointerPosition!;
    _lastPointerPosition = event.localPosition;
    _panTotalDelta = event.localPosition - _panStartLocalPosition!;
    final horizontal = _panTotalDelta.dx.abs();
    final vertical = _panTotalDelta.dy.abs();
    if (_panTotalDelta.distance > _selectionSlop) _pointerMoved = true;

    if (_draggingSelectionHandle != null) {
      _updateSelectionEndpoint(
        event.localPosition - _handleDragOffset,
        handle: _draggingSelectionHandle!,
      );
      return;
    }
    if (_selectionGestureBlocked) return;
    if (_selectionActive) {
      _updateSelectionEndpoint(event.localPosition);
      return;
    }
    if (_pointerTurnBlocked || _isAnimating || _isResolvingTurn) return;
    if (_isPageSwipe) {
      if (_simulationDragActive) _updateSimulationDrag(event.localPosition);
      return;
    }
    if (widget.flipStyle == PageFlipStyle.scroll &&
        (_isScrollDrag ||
            (vertical >= _directionSlop &&
                vertical > horizontal * _swipeAxisRatio))) {
      _claimPageMovement(scroll: true);
      unawaited(_applyContinuousScroll(-delta.dy));
      return;
    }
    if (_isPanInPageTurnZone() &&
        horizontal > _directionSlop &&
        horizontal > vertical * _swipeAxisRatio) {
      _claimPageMovement();
      if (widget.flipStyle == PageFlipStyle.simulation) {
        _updateSimulationDrag(event.localPosition);
      }
    }
  }

  void _claimPageMovement({bool scroll = false}) {
    _selectionHoldTimer?.cancel();
    _selectionHoldTimer = null;
    _isPageSwipe = !scroll;
    _isScrollDrag = scroll;
    // A decisive movement owns this gesture; small jitter never clears these.
    _panAnchorLine = _panAnchorChar = null;
  }

  void _activateSelectionIfLongPressed() {
    _selectionHoldTimer = null;
    if (!mounted ||
        _activePointer == null ||
        _pointerMoved ||
        _isPageSwipe ||
        _isScrollDrag ||
        _panAnchorLine == null) {
      return;
    }

    // A hold may interrupt an uncommitted tap/key curl. Freeze its current
    // geometry and roll back; only the selection owns subsequent movement.
    if (widget.flipStyle == PageFlipStyle.simulation &&
        (_simulationDragActive || _isAnimating)) {
      _cancelSimulationDragForSelection();
    } else if (_isAnimating) {
      return;
    }
    if (_isResolvingTurn) {
      // Revoke the pending lookup without dropping the pointer's text anchor.
      ++_turnEpoch;
      _isResolvingTurn = false;
    }
    final line = _selectionPage.lines[_panAnchorLine!];
    final start = (_panAnchorChar ?? 0).clamp(0, line.charCount - 1);
    setState(() {
      _selectionActive = true;
      _selStartLine = _selEndLine = _panAnchorLine;
      _selStartChar = start;
      _selEndChar = start + 1;
    });
  }

  void _updateSelectionEndpoint(
    Offset position, {
    _SelectionHandle handle = _SelectionHandle.end,
  }) {
    final line = _getLineIndexAtPosition(position.dy);
    if (line < 0) return;
    final char = _getCharIndexAtPosition(line, position.dx);
    setState(() {
      if (handle == _SelectionHandle.start) {
        _selStartLine = line;
        _selStartChar = char;
      } else {
        _selEndLine = line;
        _selEndChar = char;
      }
    });
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer) return;
    _pointerVelocity?.addPosition(event.timeStamp, event.localPosition);
    final velocity =
        _pointerVelocity?.getVelocity().pixelsPerSecond ?? Offset.zero;
    if (_draggingSelectionHandle != null || _selectionActive) {
      _showSelectionToolbar(event.localPosition);
    } else if (_selectionGestureBlocked) {
      if (!_pointerMoved) _dismissToolbar();
    } else if (_simulationDragActive) {
      _settleSimulationDrag(commit: _shouldCommitSimulationDrag(velocity));
    } else if (!_pointerTurnBlocked && !_isScrollDrag) {
      if (_isPageSwipe && _shouldTurnPageBySwipe(velocity)) {
        _turnPage(forward: _panTotalDelta.dx < 0);
      } else if (!_pointerMoved) {
        _handleTapUp(
          TapUpDetails(
            localPosition: event.localPosition,
            globalPosition: event.position,
            kind: event.kind,
          ),
        );
      }
    }
    _resetPanTracking();
  }

  void _showSelectionToolbar(Offset position) {
    final text = _getSelectedText();
    setState(() {
      _selectedText = text;
      _toolbarPos = position;
      _showToolbar = text.isNotEmpty;
    });
  }

  bool _shouldTurnPageBySwipe(Offset velocity) {
    final horizontal = _panTotalDelta.dx.abs();
    final vertical = _panTotalDelta.dy.abs();
    return (horizontal >= _swipeMinDistance &&
            horizontal > vertical * _swipeAxisRatio) ||
        (velocity.dx.abs() >= _swipeMinVelocity &&
            velocity.dx.abs() > velocity.dy.abs());
  }

  bool _shouldCommitSimulationDrag(Offset velocity) {
    final direction = _isForward ? -1.0 : 1.0;
    final distance = _panTotalDelta.dx * direction;
    final speed = velocity.dx * direction;
    if (distance <= 0 || speed <= -_swipeMinVelocity) return false;
    return (distance >= _swipeMinDistance &&
            distance > _panTotalDelta.dy.abs() * _swipeAxisRatio) ||
        (speed >= _swipeMinVelocity && speed > velocity.dy.abs());
  }

  bool _isPanInPageTurnZone() {
    final start = _panStartLocalPosition;
    if (start == null) return false;
    final width = (context.findRenderObject() as RenderBox?)?.size.width ?? 0;
    if (width <= 0) return false;
    return start.dx < width / 3 || start.dx > width * 2 / 3;
  }

  void _resetPanTracking() {
    _selectionHoldTimer?.cancel();
    _selectionHoldTimer = null;
    _holdElapsed?.stop();
    _holdElapsed = null;
    _activePointer = null;
    _pointerVelocity = null;
    _lastPointerPosition = null;
    _selectionActive = false;
    _panStartLocalPosition = null;
    _panTotalDelta = Offset.zero;
    _isPageSwipe = false;
    _isScrollDrag = false;
    _panAnchorLine = _panAnchorChar = null;
    _selectionGestureBlocked = false;
    _draggingSelectionHandle = null;
    _pointerTurnBlocked = false;
  }

  bool get _hasActiveSelection =>
      _selectionActive ||
      _draggingSelectionHandle != null ||
      _showToolbar ||
      _selectedText != null ||
      _selStartLine != null ||
      _selEndLine != null;

  bool get _turnInputBlocked =>
      _hasActiveSelection ||
      _isAnimating ||
      _isResolvingTurn ||
      _simulationDragActive;

  void _handleSimulationTurnRequest() {
    final request = widget.simulationTurnRequests?.value;
    if (request == null || request.serial <= _lastKeyboardRequestSerial) return;
    _lastKeyboardRequestSerial = request.serial;
    if (widget.flipStyle != PageFlipStyle.simulation ||
        _turnInputBlocked ||
        _activePointer != null) {
      return;
    }
    _turnPage(forward: request.forward, keyboard: true);
  }

  void _updateSimulationDrag(Offset localPosition) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final start = _panStartLocalPosition;
    if (start == null) return;
    final size = box.size;
    // Direction belongs to actual horizontal movement, never the pressed half.
    final forward = _simulationDragActive ? _isForward : _panTotalDelta.dx < 0;
    final corner = selectSimulationCorner(
      size,
      isForward: forward,
      clickY: start.dy,
    );
    final fixed = Offset(
      corner.isLeft ? 0 : size.width,
      corner.isTop ? 0 : size.height,
    );
    final delta = localPosition - start;
    // Start at the fixed corner, then smoothly remove the grab offset. Even
    // an interior press cannot jump the fold into half the page on its first frame.
    final directedX = forward
        ? delta.dx.clamp(-double.infinity, 0.0)
        : delta.dx.clamp(0.0, double.infinity);
    final fraction = (directedX.abs() / (size.width * .5)).clamp(0.0, 1.0);
    final follow = fraction * fraction * (3 - 2 * fraction);
    final touch =
        fixed + Offset(directedX, delta.dy) + (start - fixed) * follow;
    final destination = forward ? widget.nextPage : widget.previousPage;
    if (destination == null) return;
    if (!_simulationDragActive) {
      _simulationCorner = corner;
      _isForward = forward;
      _animFromPage = widget.page;
      _animToPage = destination;
      _simulationDragOrigin = fixed;
      _simulationDragActive = true;
    }
    _simulationTouch = touch;
    setState(() {});
  }

  void _settleSimulationDrag({required bool commit}) {
    final controller = _animController;
    final touch = _simulationTouch;
    final corner = _simulationCorner;
    final box = context.findRenderObject() as RenderBox?;
    if (controller == null || touch == null || corner == null || box == null) {
      _simulationDragActive = false;
      _clearSimulationFrame();
      setState(() {});
      if (commit) _turnPage(forward: _isForward);
      return;
    }
    final size = box.size;
    final forward = !corner.isLeft;
    final target = commit
        ? computeTapCurlTouchPoint(
            size,
            isForward: forward,
            corner: corner,
            t: 1,
          )
        : _simulationDragOrigin ??
              Offset(
                corner.isLeft ? 0 : size.width,
                corner.isTop ? 0 : size.height,
              );
    final duration = estimateSimulationCurlSettleDuration(
      size,
      currentTouch: touch,
      targetTouch: target,
    );
    _simulationDragActive = false;
    _simulationTouch = null;
    _simulationSettleFrom = touch;
    _simulationSettleTarget = target;
    _turnCommitRequested = commit;
    _simulationAnimationCurve = Curves.easeOutCubic;
    if (duration == Duration.zero) {
      _finishSimulationTurn(commit: commit);
      return;
    }
    controller
      ..duration = duration
      ..reset();
    _activeTurnEpoch = ++_turnEpoch;
    _isAnimating = true;
    controller.forward();
    setState(() {});
  }

  void _cancelSimulationDragForSelection() {
    final size = (context.findRenderObject() as RenderBox).size;
    final corner = _simulationCorner;
    if (corner == null) return;
    if (!_simulationDragActive) {
      final progress = _simulationAnimationCurve.transform(
        _animController!.value,
      );
      _simulationTouch =
          _simulationSettleFrom != null && _simulationSettleTarget != null
          ? Offset.lerp(
              _simulationSettleFrom,
              _simulationSettleTarget,
              progress,
            )
          : computeTapCurlTouchPoint(
              size,
              isForward: _isForward,
              corner: corner,
              t: progress,
            );
      _animController!.stop();
      _simulationDragOrigin = Offset(
        corner.isLeft ? 0 : size.width,
        corner.isTop ? 0 : size.height,
      );
      _simulationDragActive = true;
    }
    _settleSimulationDrag(commit: false);
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) return;
    if (_simulationDragActive) _settleSimulationDrag(commit: false);
    if (_selectionActive || _draggingSelectionHandle != null) {
      _showSelectionToolbar(_lastPointerPosition!);
    }
    _resetPanTracking();
  }

  String _getSelectedText() {
    if (_selStartLine == null || _selEndLine == null) return '';
    final lines = _selectionPage.lines;
    var first = _selStartLine!, last = _selEndLine!;
    var start = _selStartChar ?? 0, end = _selEndChar ?? 0;
    if (first > last || first == last && start > end) {
      (first, last) = (last, first);
      (start, end) = (end, start);
    }
    if (first == last) return lines[first].plainTextRange(start, end);
    return [
      lines[first].plainTextRange(start),
      for (var i = first + 1; i < last; i++) lines[i].plainText,
      lines[last].plainTextRange(0, end),
    ].join('\n');
  }

  double _getLineY(int lineIndex) {
    final page = _selectionPage;
    var currentY = widget.config.pagePaddingVertical;
    for (var i = 0; i < lineIndex && i < page.lines.length; i++) {
      currentY += page.lines[i].topSpacing + page.lines[i].lineHeight;
    }
    if (lineIndex >= 0 && lineIndex < page.lines.length) {
      currentY += page.lines[lineIndex].topSpacing;
    }
    return currentY + _selectionPageOffset();
  }

  Offset _selectionHandlePosition(_SelectionHandle handle) {
    final isStart = handle == _SelectionHandle.start;
    final lineIndex = (isStart ? _selStartLine : _selEndLine)!;
    final line = _selectionPage.lines[lineIndex];
    final char = (isStart ? _selStartChar : _selEndChar) ?? 0;
    final width = (context.findRenderObject() as RenderBox).size.width;
    final positions = line.characterLefts(
      width - widget.config.pagePaddingHorizontal * 2,
      justify: _usesDefaultJustify(line),
    );
    final x = positions.isEmpty
        ? 0.0
        : char >= positions.length
        ? line.characterRight(positions.length - 1, positions)
        : positions[char.clamp(0, positions.length - 1)];
    return Offset(
      _lineStartX(line, width) + x,
      _getLineY(lineIndex) + line.lineHeight + 10,
    );
  }

  _SelectionHandle? _hitSelectionHandle(Offset position) {
    if (_selStartLine == null || _selEndLine == null) return null;
    _SelectionHandle? nearest;
    var distance = 24.0;
    for (final handle in _SelectionHandle.values) {
      final candidate = (position - _selectionHandlePosition(handle)).distance;
      if (candidate < distance) {
        nearest = handle;
        distance = candidate;
      }
    }
    return nearest;
  }

  Widget _buildSelectionHandle(_SelectionHandle handle) {
    final position = _selectionHandlePosition(handle);
    return Positioned(
      left: position.dx - 10,
      top: position.dy - 10,
      child: IgnorePointer(
        child: SizedBox(
          key: ValueKey('reader-selection-${handle.name}-handle'),
          width: 20,
          height: 20,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }

  void _clearSelection() {
    _showToolbar = false;
    _selectedText = null;
    _toolbarPos = null;
    _selStartLine = _selStartChar = _selEndLine = _selEndChar = null;
    _selectionOnScrollPreviewPage = false;
  }

  void _dismissToolbar() => setState(_clearSelection);

  void _onAnimComplete() {
    if (!mounted) return;

    final validTurn =
        _activeTurnEpoch == _turnEpoch &&
        _animFromPage == widget.page &&
        _animToPage != null;
    if (!validTurn) {
      _invalidateActiveTurn();
      return;
    }

    final forward = _isForward;
    final shouldCommit = _turnCommitRequested;
    final completedEpoch = _turnEpoch;
    final sourcePage = widget.page;
    // Keep the completed painter and input lock through this frame's paint.
    // Layout can still invalidate a resized/configured/frozen turn before its
    // business callback; clearing now would paint the old source for one frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          completedEpoch != _turnEpoch ||
          widget.page != sourcePage) {
        return;
      }
      final commit = shouldCommit && !_hasActiveSelection;
      setState(() {
        _isAnimating = false;
        _simulationDragActive = false;
        _turnCommitRequested = false;
        _clearSimulationFrame();
      });
      if (!commit) return;
      final callback = forward ? widget.onNextPage : widget.onPreviousPage;
      if (callback != null) unawaited(Future.sync(callback));
    });
  }

  void _handleTurnInvalidation() {
    _invalidateActiveTurn();
    if (mounted) setState(() {});
  }

  void _invalidateActiveTurn() {
    _resetPanTracking();
    ++_turnEpoch;
    _activeTurnEpoch = _turnEpoch;
    _animController?.stop(canceled: false);
    if (_animController != null && !_animController!.isDismissed) {
      _animController!.reset();
    }
    _isAnimating = false;
    _isResolvingTurn = false;
    _simulationDragActive = false;
    _turnCommitRequested = false;
    _clearSimulationFrame();
  }

  void _clearSimulationFrame() {
    _simulationTouch = null;
    _simulationDragOrigin = null;
    _simulationSettleFrom = null;
    _simulationSettleTarget = null;
    _animFromPage = null;
    _animToPage = null;
  }

  void _finishSimulationTurn({required bool commit}) {
    if (!mounted) return;
    final forward = _isForward;
    setState(() {
      _isAnimating = false;
      _turnCommitRequested = false;
      _clearSimulationFrame();
    });
    if (!commit) return;
    final callback = forward ? widget.onNextPage : widget.onPreviousPage;
    if (callback != null) unawaited(Future.sync(callback));
  }

  void _startAnimation(
    TextPage toPage,
    bool forward, {
    SimulationCorner? corner,
    Duration? duration,
    Curve curve = Curves.easeInOutCubic,
    bool commit = true,
  }) {
    final controller = _animController;
    if (controller == null) return;

    LogHelper.debug(
      '[动画] 开始翻页动画: style=${widget.flipStyle}, forward=$forward',
      module: DebugFlags.pageFlipKey,
    );
    _activeTurnEpoch = ++_turnEpoch;
    _turnCommitRequested = commit;
    _simulationCorner = corner;
    _simulationTouch = null;
    _simulationDragOrigin = null;
    _simulationSettleFrom = null;
    _simulationSettleTarget = null;
    _simulationAnimationCurve = curve;
    controller.duration = duration ?? _animationDuration(widget.flipStyle);
    controller.reset();
    setState(() {
      _animFromPage = widget.page;
      _animToPage = toPage;
      _isForward = forward;
      _isAnimating = true;
    });
    controller.forward();
  }

  Duration _animationDuration(PageFlipStyle style) {
    return switch (style) {
      PageFlipStyle.cover => const Duration(milliseconds: 420),
      PageFlipStyle.slide => const Duration(milliseconds: 460),
      PageFlipStyle.scroll => const Duration(milliseconds: 620),
      PageFlipStyle.simulation => simulationTapCurlDuration,
      PageFlipStyle.none => Duration.zero,
    };
  }

  CustomPainter _buildPainter() {
    if (widget.flipStyle == PageFlipStyle.scroll &&
        _scrollPreviewPage != null &&
        _scrollVisualOffset != 0) {
      return _ScrollPreviewPainter(
        fromPage: widget.page,
        toPage: _scrollPreviewPage!,
        secondaryPage: _scrollSecondaryPreviewPage,
        config: widget.config,
        backgroundImage: widget.backgroundImage,
        inlineImages: widget.inlineImages,
        offset: _scrollVisualOffset,
        isForward: _scrollPreviewForward,
        currentLineIndex: _currentLineIndex,
        searchKeyword: widget.searchKeyword,
        searchHitStartOffset: widget.searchHitStartOffset,
        searchHitEndOffset: widget.searchHitEndOffset,
        pageStartOffset: widget.pageStartOffset,
        selectionStartLine: _selStartLine,
        selectionStartChar: _selStartChar,
        selectionEndLine: _selEndLine,
        selectionEndChar: _selEndChar,
        selectionColor: (_selStartLine != null && _selEndLine != null)
            ? Colors.blue.withValues(alpha: 0.3)
            : null,
        selectionOnPreviewPage: _selectionOnScrollPreviewPage,
        searchHighlightVersion: widget.searchHighlightVersion,
        epubLinkHighlight: widget.epubLinkHighlight,
      );
    }

    if (widget.flipStyle == PageFlipStyle.scroll) {
      final resolvedNextPage = widget.nextPage ?? _idleScrollNextPage;
      final nextPage =
          resolvedNextPage?.chapterIndex == widget.page.chapterIndex
          ? resolvedNextPage
          : null;
      if (nextPage != null) {
        final resolvedSecondaryPage =
            widget.nextNextPage ?? _idleScrollSecondaryPage;
        final secondaryPage =
            resolvedSecondaryPage?.chapterIndex == nextPage.chapterIndex
            ? resolvedSecondaryPage
            : null;
        return _ScrollPreviewPainter(
          fromPage: widget.page,
          toPage: nextPage,
          secondaryPage: secondaryPage,
          config: widget.config,
          backgroundImage: widget.backgroundImage,
          inlineImages: widget.inlineImages,
          offset: 0,
          isForward: true,
          currentLineIndex: _currentLineIndex,
          searchKeyword: widget.searchKeyword,
          searchHitStartOffset: widget.searchHitStartOffset,
          searchHitEndOffset: widget.searchHitEndOffset,
          pageStartOffset: widget.pageStartOffset,
          selectionStartLine: _selStartLine,
          selectionStartChar: _selStartChar,
          selectionEndLine: _selEndLine,
          selectionEndChar: _selEndChar,
          selectionColor: (_selStartLine != null && _selEndLine != null)
              ? Colors.blue.withValues(alpha: 0.3)
              : null,
          searchHighlightVersion: widget.searchHighlightVersion,
          epubLinkHighlight: widget.epubLinkHighlight,
        );
      }
    }

    if ((_isAnimating || _simulationDragActive) &&
        _animFromPage != null &&
        _animToPage != null) {
      return _AnimationPainter(
        fromPage: _animFromPage!,
        toPage: _animToPage!,
        config: widget.config,
        backgroundImage: widget.backgroundImage,
        inlineImages: widget.inlineImages,
        animation: _animController!,
        style: widget.flipStyle,
        isForward: _isForward,
        simulationCorner: _simulationCorner,
        simulationTouch: _simulationTouch,
        simulationSettleFrom: _simulationSettleFrom,
        simulationSettleTarget: _simulationSettleTarget,
        simulationCurve: _simulationAnimationCurve,
        currentLineIndex: _currentLineIndex,
        searchKeyword: widget.searchKeyword,
        searchHitStartOffset: widget.searchHitStartOffset,
        searchHitEndOffset: widget.searchHitEndOffset,
        pageStartOffset: widget.pageStartOffset,
        selectionStartLine: _selStartLine,
        selectionStartChar: _selStartChar,
        selectionEndLine: _selEndLine,
        selectionEndChar: _selEndChar,
        selectionColor: (_selStartLine != null && _selEndLine != null)
            ? Colors.blue.withValues(alpha: 0.3)
            : null,
        searchHighlightVersion: widget.searchHighlightVersion,
        epubLinkHighlight: widget.epubLinkHighlight,
      );
    }
    return TextPagePainter(
      page: widget.page,
      config: widget.config,
      backgroundImage: widget.backgroundImage,
      inlineImages: widget.inlineImages,
      currentLineIndex: _currentLineIndex,
      searchKeyword: widget.searchKeyword,
      searchHitStartOffset: widget.searchHitStartOffset,
      searchHitEndOffset: widget.searchHitEndOffset,
      searchHighlightVersion: widget.searchHighlightVersion,
      epubLinkHighlight: widget.epubLinkHighlight,
      pageStartOffset: widget.pageStartOffset,
      selectionStartLine: _selStartLine,
      selectionStartChar: _selStartChar,
      selectionEndLine: _selEndLine,
      selectionEndChar: _selEndChar,
      selectionColor: (_selStartLine != null && _selEndLine != null)
          ? Colors.blue.withValues(alpha: 0.3)
          : null,
    );
  }

  Widget _buildToolbar() {
    if (_toolbarPos == null) return const SizedBox.shrink();

    final sLine = (_selStartLine ?? 0) < (_selEndLine ?? 0)
        ? (_selStartLine ?? 0)
        : (_selEndLine ?? 0);
    final eLine = (_selStartLine ?? 0) > (_selEndLine ?? 0)
        ? (_selStartLine ?? 0)
        : (_selEndLine ?? 0);
    final firstLineY = _getLineY(sLine);
    final lastLineBottom =
        _getLineY(eLine) + _selectionPage.lines[eLine].lineHeight;

    const toolbarHeight = 44.0;
    const padding = 8.0;
    final renderBox = context.findRenderObject() as RenderBox?;
    final viewHeight = renderBox?.size.height ?? 600;

    double top;
    if (firstLineY > toolbarHeight + padding) {
      top = firstLineY - toolbarHeight - padding;
    } else {
      top = (lastLineBottom + 32).clamp(0, viewHeight - toolbarHeight);
    }

    const approxToolbarWidth = 160.0;
    final viewWidth = renderBox?.size.width ?? 800;
    double left = (_toolbarPos!.dx - approxToolbarWidth / 2).clamp(
      0,
      viewWidth - approxToolbarWidth,
    );
    final moon = MoonThemeTokens.maybeOf(context);

    return Positioned(
      top: top,
      left: left,
      child: GestureDetector(
        onTap: () {},
        behavior: HitTestBehavior.opaque,
        child: Material(
          elevation: moon == null ? 6 : 0,
          borderRadius: BorderRadius.circular(8),
          color: moon == null
              ? Colors.grey[800]
              : MoonThemeTokens.of(context).menuSurface,
          surfaceTintColor: moon == null ? null : Colors.transparent,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ToolbarButton(
                icon: Icons.copy,
                tooltip: '复制',
                onPressed: () {
                  if (_selectedText != null && _selectedText!.isNotEmpty) {
                    Clipboard.setData(ClipboardData(text: _selectedText!));
                    _dismissToolbar();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('已复制'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  }
                },
              ),
              _ToolbarButton(
                icon: Icons.search,
                tooltip: '在书中搜索',
                onPressed: () {
                  if (_selectedText != null && _selectedText!.isNotEmpty) {
                    final text = ReplaceRuleEditPage.patternFromSelectedText(
                      _selectedText!,
                    );
                    if (text.isEmpty) return;
                    _dismissToolbar();
                    widget.onSearch?.call(text);
                  }
                },
              ),
              _ToolbarButton(
                icon: Icons.language,
                tooltip: '网络搜索',
                onPressed: () async {
                  if (_selectedText != null && _selectedText!.isNotEmpty) {
                    final encoded = Uri.encodeComponent(_selectedText!);
                    final uri = Uri.parse(
                      'https://www.baidu.com/s?wd=$encoded',
                    );
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                    }
                    _dismissToolbar();
                  }
                },
              ),
              _ToolbarButton(
                icon: Icons.find_replace,
                tooltip: '添加到替换规则',
                onPressed: () async {
                  if (_selectedText != null && _selectedText!.isNotEmpty) {
                    final text = _selectedText!;
                    _dismissToolbar();
                    final changed = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) =>
                            ReplaceRuleEditPage(initialPattern: text),
                      ),
                    );
                    if (changed == true && mounted) {
                      final callback = widget.onReplaceRulesChanged;
                      if (callback != null) {
                        await Future.sync(callback);
                      }
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _ToolbarButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: IconButton(
        icon: Icon(icon, color: Colors.white, size: 20),
        tooltip: tooltip,
        onPressed: onPressed,
        splashRadius: 20,
      ),
    );
  }
}

class _ScrollPreviewPainter extends CustomPainter {
  final TextPage fromPage;
  final TextPage toPage;
  final TextPage? secondaryPage;
  final ReadConfig config;
  final ui.Image? backgroundImage;
  final Map<String, ui.Image> inlineImages;
  final double offset;
  final bool isForward;
  final int currentLineIndex;
  final int? selectionStartLine;
  final int? selectionStartChar;
  final int? selectionEndLine;
  final int? selectionEndChar;
  final Color? selectionColor;
  final String? searchKeyword;
  final int? searchHitStartOffset;
  final int? searchHitEndOffset;
  final int searchHighlightVersion;
  final ValueListenable<String?>? epubLinkHighlight;
  final int pageStartOffset;
  final bool selectionOnPreviewPage;

  const _ScrollPreviewPainter({
    required this.fromPage,
    required this.toPage,
    this.secondaryPage,
    required this.config,
    this.backgroundImage,
    this.inlineImages = const {},
    required this.offset,
    required this.isForward,
    this.currentLineIndex = -1,
    this.selectionStartLine,
    this.selectionStartChar,
    this.selectionEndLine,
    this.selectionEndChar,
    this.selectionColor,
    this.searchKeyword,
    this.searchHitStartOffset,
    this.searchHitEndOffset,
    this.searchHighlightVersion = 0,
    this.epubLinkHighlight,
    this.pageStartOffset = 0,
    this.selectionOnPreviewPage = false,
  }) : super(repaint: epubLinkHighlight);

  TextPagePainter _makePainter(
    TextPage page, {
    int lineIdx = -1,
    bool drawBackground = false,
    bool drawContent = true,
    bool includeSelection = true,
  }) {
    return TextPagePainter(
      page: page,
      config: config,
      backgroundImage: backgroundImage,
      inlineImages: inlineImages,
      drawBackground: drawBackground,
      drawContent: drawContent,
      currentLineIndex: lineIdx,
      searchKeyword: searchKeyword,
      searchHitStartOffset: searchHitStartOffset,
      searchHitEndOffset: searchHitEndOffset,
      searchHighlightVersion: searchHighlightVersion,
      epubLinkHighlight: epubLinkHighlight,
      pageStartOffset: pageStartOffset,
      selectionStartLine: includeSelection ? selectionStartLine : null,
      selectionStartChar: includeSelection ? selectionStartChar : null,
      selectionEndLine: includeSelection ? selectionEndLine : null,
      selectionEndChar: includeSelection ? selectionEndChar : null,
      selectionColor: includeSelection ? selectionColor : null,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final from = _makePainter(
      fromPage,
      lineIdx: currentLineIndex,
      includeSelection: !selectionOnPreviewPage,
    );
    final to = _makePainter(toPage, includeSelection: selectionOnPreviewPage);
    final secondary = secondaryPage == null
        ? null
        : _makePainter(secondaryPage!, includeSelection: false);

    final dy = offset.clamp(-size.height, size.height).toDouble();

    _makePainter(
      fromPage,
      drawBackground: true,
      drawContent: false,
    ).paint(canvas, size);

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    canvas.save();
    canvas.translate(0, -dy);
    from.paint(canvas, size);
    canvas.restore();

    canvas.save();
    canvas.translate(0, _stackedPageOffset(dy));
    to.paint(canvas, size);
    canvas.restore();

    if (secondary != null) {
      canvas.save();
      canvas.translate(0, _secondaryPageOffset(dy));
      secondary.paint(canvas, size);
      canvas.restore();
    }

    canvas.restore();
  }

  double _stackedPageOffset(double dy) {
    return _stackedScrollPageOffset(
      fromPage: fromPage,
      toPage: toPage,
      offset: dy,
      isForward: isForward,
    );
  }

  double _secondaryPageOffset(double dy) {
    final primaryOffset = _stackedScrollPageOffset(
      fromPage: fromPage,
      toPage: toPage,
      offset: dy,
      isForward: isForward,
    );
    final offset = isForward
        ? primaryOffset + _scrollPageExtent(toPage, secondaryPage!)
        : primaryOffset - _scrollPageExtent(secondaryPage!, toPage);
    return offset;
  }

  @override
  bool shouldRepaint(covariant _ScrollPreviewPainter oldDelegate) {
    return oldDelegate.fromPage != fromPage ||
        oldDelegate.toPage != toPage ||
        oldDelegate.secondaryPage != secondaryPage ||
        oldDelegate.config != config ||
        oldDelegate.backgroundImage != backgroundImage ||
        oldDelegate.offset != offset ||
        oldDelegate.isForward != isForward ||
        oldDelegate.currentLineIndex != currentLineIndex ||
        oldDelegate.selectionStartLine != selectionStartLine ||
        oldDelegate.selectionStartChar != selectionStartChar ||
        oldDelegate.selectionEndLine != selectionEndLine ||
        oldDelegate.selectionEndChar != selectionEndChar ||
        oldDelegate.selectionColor != selectionColor ||
        oldDelegate.searchKeyword != searchKeyword ||
        oldDelegate.searchHitStartOffset != searchHitStartOffset ||
        oldDelegate.searchHitEndOffset != searchHitEndOffset ||
        oldDelegate.searchHighlightVersion != searchHighlightVersion ||
        oldDelegate.epubLinkHighlight != epubLinkHighlight ||
        oldDelegate.pageStartOffset != pageStartOffset ||
        oldDelegate.selectionOnPreviewPage != selectionOnPreviewPage;
  }
}

class _AnimationPainter extends CustomPainter {
  final TextPage fromPage;
  final TextPage toPage;
  final ReadConfig config;
  final ui.Image? backgroundImage;
  final Map<String, ui.Image> inlineImages;
  final Animation<double> animation;
  final PageFlipStyle style;
  final bool isForward;
  final SimulationCorner? simulationCorner;
  final Offset? simulationTouch;
  final Offset? simulationSettleFrom;
  final Offset? simulationSettleTarget;
  final Curve simulationCurve;
  final int currentLineIndex;
  final int? selectionStartLine;
  final int? selectionStartChar;
  final int? selectionEndLine;
  final int? selectionEndChar;
  final Color? selectionColor;
  final String? searchKeyword;
  final int? searchHitStartOffset;
  final int? searchHitEndOffset;
  final int searchHighlightVersion;
  final ValueListenable<String?>? epubLinkHighlight;
  final int pageStartOffset;

  _AnimationPainter({
    required this.fromPage,
    required this.toPage,
    required this.config,
    this.backgroundImage,
    this.inlineImages = const {},
    required this.animation,
    required this.style,
    required this.isForward,
    this.simulationCorner,
    this.simulationTouch,
    this.simulationSettleFrom,
    this.simulationSettleTarget,
    this.simulationCurve = Curves.easeInOutCubic,
    this.currentLineIndex = -1,
    this.selectionStartLine,
    this.selectionStartChar,
    this.selectionEndLine,
    this.selectionEndChar,
    this.selectionColor,
    this.searchKeyword,
    this.searchHitStartOffset,
    this.searchHitEndOffset,
    this.searchHighlightVersion = 0,
    this.epubLinkHighlight,
    this.pageStartOffset = 0,
  }) : super(repaint: Listenable.merge([animation, epubLinkHighlight]));

  double get progress => animation.value;

  TextPagePainter _makePainter(TextPage page, {int lineIdx = -1}) {
    return TextPagePainter(
      page: page,
      config: config,
      backgroundImage: backgroundImage,
      inlineImages: inlineImages,
      currentLineIndex: lineIdx,
      searchKeyword: searchKeyword,
      searchHitStartOffset: searchHitStartOffset,
      searchHitEndOffset: searchHitEndOffset,
      searchHighlightVersion: searchHighlightVersion,
      epubLinkHighlight: epubLinkHighlight,
      pageStartOffset: pageStartOffset,
      selectionStartLine: selectionStartLine,
      selectionStartChar: selectionStartChar,
      selectionEndLine: selectionEndLine,
      selectionEndChar: selectionEndChar,
      selectionColor: selectionColor,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final from = _makePainter(fromPage, lineIdx: currentLineIndex);
    final to = _makePainter(toPage);

    switch (style) {
      case PageFlipStyle.slide:
        _paintSlide(canvas, size, from, to);
      case PageFlipStyle.simulation:
        _paintSimulation(canvas, size, from, to);
      case PageFlipStyle.cover:
        _paintCover(canvas, size, from, to);
      case PageFlipStyle.scroll:
        _paintScroll(canvas, size, from, to);
      case PageFlipStyle.none:
        from.paint(canvas, size);
    }
  }

  void _paintSlide(
    Canvas canvas,
    Size size,
    TextPagePainter from,
    TextPagePainter to,
  ) {
    final eased = Curves.easeInOutCubic.transform(progress);
    final direction = isForward ? 1.0 : -1.0;
    final fromDx = -direction * size.width * eased;
    final toDx = direction * size.width * (1 - eased);

    canvas.save();
    canvas.translate(fromDx, 0);
    from.paint(canvas, size);
    canvas.restore();

    canvas.save();
    canvas.translate(toDx, 0);
    to.paint(canvas, size);
    canvas.restore();

    final boundaryX = isForward ? toDx : fromDx + size.width;
    _paintVerticalShadow(
      canvas,
      size,
      boundaryX,
      isForward,
      opacity: 0.26 * (1 - (eased - 0.5).abs() * 1.2).clamp(0.0, 1.0),
      widthFactor: 0.04,
    );
  }

  void _paintCover(
    Canvas canvas,
    Size size,
    TextPagePainter from,
    TextPagePainter to,
  ) {
    final eased = Curves.easeInOutCubic.transform(progress);

    if (!isForward) {
      to.paint(canvas, size);
    } else {
      from.paint(canvas, size);
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = Colors.black.withValues(alpha: 0.08 * eased),
    );

    final movingPage = isForward ? to : from;
    canvas.save();
    final dx = isForward ? size.width * (1 - eased) : size.width * eased;
    canvas.translate(dx, 0);
    movingPage.paint(canvas, size);
    canvas.restore();

    _paintVerticalShadow(
      canvas,
      size,
      dx,
      isForward,
      opacity: 0.36 * (1 - (eased - 0.35).abs()).clamp(0.0, 1.0),
      widthFactor: 0.07,
    );
  }

  void _paintScroll(
    Canvas canvas,
    Size size,
    TextPagePainter from,
    TextPagePainter to,
  ) {
    final eased = Curves.easeOutCubic.transform(progress);
    final dy = size.height * eased;
    canvas.save();
    canvas.translate(0, isForward ? -dy : dy);
    from.paint(canvas, size);
    canvas.restore();

    canvas.save();
    canvas.translate(0, isForward ? size.height - dy : -size.height + dy);
    to.paint(canvas, size);
    canvas.restore();

    final boundaryY = isForward ? size.height - dy : dy;
    _paintHorizontalShadow(
      canvas,
      size,
      boundaryY,
      forward: isForward,
      opacity: 0.20 * (1 - (eased - 0.5).abs()).clamp(0.0, 1.0),
    );
  }

  void _paintSimulation(
    Canvas canvas,
    Size size,
    TextPagePainter from,
    TextPagePainter to,
  ) {
    final corner =
        simulationCorner ??
        (isForward
            ? SimulationCorner.bottomRight
            : SimulationCorner.bottomLeft);
    final eased = simulationCurve.transform(progress.clamp(0.0, 1.0));
    final touch =
        simulationTouch ??
        (simulationSettleFrom != null && simulationSettleTarget != null
            ? Offset.lerp(simulationSettleFrom, simulationSettleTarget, eased)!
            : computeTapCurlTouchPoint(
                size,
                isForward: isForward,
                corner: corner,
                t: eased,
              ));
    final geometry = SimulationCurlGeometry.compute(
      size: size,
      touch: touch,
      corner: corner,
    );
    final pagePainter = SimulationPagePainter(
      geometry: geometry,
      fromPainter: from,
      toPainter: to,
    );
    pagePainter.paint(canvas, size);
  }

  void _paintVerticalShadow(
    Canvas canvas,
    Size size,
    double x,
    bool forward, {
    required double opacity,
    double widthFactor = 0.055,
  }) {
    if (opacity <= 0) return;
    final shadowWidth = (size.width * widthFactor).clamp(18.0, 72.0);
    final rect = forward
        ? Rect.fromLTWH(
            (x - shadowWidth).clamp(0.0, size.width),
            0,
            shadowWidth,
            size.height,
          )
        : Rect.fromLTWH(x.clamp(0.0, size.width), 0, shadowWidth, size.height);
    final shader = LinearGradient(
      begin: forward ? Alignment.centerLeft : Alignment.centerRight,
      end: forward ? Alignment.centerRight : Alignment.centerLeft,
      colors: [
        Colors.black.withValues(alpha: 0),
        Colors.black.withValues(alpha: opacity),
      ],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = shader);
  }

  void _paintHorizontalShadow(
    Canvas canvas,
    Size size,
    double y, {
    required bool forward,
    required double opacity,
  }) {
    if (opacity <= 0) return;
    final shadowHeight = (size.height * 0.045).clamp(18.0, 54.0);
    final rect = forward
        ? Rect.fromLTWH(
            0,
            (y - shadowHeight).clamp(0.0, size.height),
            size.width,
            shadowHeight,
          )
        : Rect.fromLTWH(0, y.clamp(0.0, size.height), size.width, shadowHeight);
    final shader = LinearGradient(
      begin: forward ? Alignment.topCenter : Alignment.bottomCenter,
      end: forward ? Alignment.bottomCenter : Alignment.topCenter,
      colors: [
        Colors.black.withValues(alpha: 0),
        Colors.black.withValues(alpha: opacity),
      ],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _AnimationPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.fromPage != fromPage ||
        oldDelegate.toPage != toPage ||
        oldDelegate.config != config ||
        oldDelegate.backgroundImage != backgroundImage ||
        oldDelegate.style != style ||
        oldDelegate.isForward != isForward ||
        oldDelegate.simulationCorner != simulationCorner ||
        oldDelegate.simulationTouch != simulationTouch ||
        oldDelegate.simulationSettleFrom != simulationSettleFrom ||
        oldDelegate.simulationSettleTarget != simulationSettleTarget ||
        oldDelegate.simulationCurve != simulationCurve ||
        oldDelegate.currentLineIndex != currentLineIndex ||
        oldDelegate.selectionStartLine != selectionStartLine ||
        oldDelegate.selectionStartChar != selectionStartChar ||
        oldDelegate.selectionEndLine != selectionEndLine ||
        oldDelegate.selectionEndChar != selectionEndChar ||
        oldDelegate.selectionColor != selectionColor ||
        oldDelegate.searchKeyword != searchKeyword ||
        oldDelegate.searchHitStartOffset != searchHitStartOffset ||
        oldDelegate.searchHitEndOffset != searchHitEndOffset ||
        oldDelegate.searchHighlightVersion != searchHighlightVersion ||
        oldDelegate.epubLinkHighlight != epubLinkHighlight ||
        oldDelegate.pageStartOffset != pageStartOffset;
  }
}
