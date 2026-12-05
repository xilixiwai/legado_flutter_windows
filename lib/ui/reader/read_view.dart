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
import '../settings/replace_rule_edit_page.dart';
import '../../utils/logger.dart';
import 'package:url_launcher/url_launcher.dart';

typedef BoundaryPageResolver = Future<TextPage?> Function();
typedef PageTurnCallback = FutureOr<void> Function();

const double _chapterBoundarySpacing = 48;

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
  DateTime? _panStartTime; // 拖动开始时间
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

  // 鼠标滚轮翻页相关
  DateTime _lastScrollTime = DateTime.now();
  static const int _minScrollIntervalMs = 150; // 最小翻页间隔（毫秒）
  static const double _scrollThreshold = 30.0; // 滚动阈值（像素）
  double _scrollAccumulator = 0;

  // 选中按住延迟
  static const Duration _holdDuration = Duration(milliseconds: 260);
  static const double _swipeMinDistance = 72;
  static const double _swipeMinVelocity = 520;
  static const double _swipeAxisRatio = 1.2;
  static const double _scrollDragMinDistance = 8;

  @override
  void initState() {
    super.initState();
    widget.epubLinkHighlight?.addListener(_revealEpubLinkHighlight);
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
    if (oldWidget.page != widget.page ||
        oldWidget.flipStyle != widget.flipStyle) {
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
              behavior: HitTestBehavior.opaque,
              onTapUp: _handleTapUp,
              onPanDown: _handlePanDown,
              onPanStart: _handlePanStart,
              onPanUpdate: _handlePanUpdate,
              onPanEnd: _handlePanEnd,
              onPanCancel: _resetPanTracking,
              child: CustomPaint(painter: _buildPainter()),
            ),
          ),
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
    if (_isAnimating || _isResolvingTurn) return;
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
    if (_isAnimating || _isResolvingTurn) return;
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
    if (_isAnimating || _isResolvingTurn) return;

    // 工具条显示时点击任意位置先消失工具条
    if (_showToolbar) {
      _dismissToolbar();
      return;
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final tapX = details.globalPosition.dx;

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

    // 左侧 1/3 区域点击 - 上一页
    if (tapX < screenWidth / 3) {
      LogHelper.debug('[翻页] 点击左侧上一页', module: DebugFlags.pageFlipKey);
      _turnPage(forward: false);
      return;
    }

    // 右侧 1/3 区域点击 - 下一页
    if (tapX > screenWidth * 2 / 3) {
      LogHelper.debug('[翻页] 点击右侧下一页', module: DebugFlags.pageFlipKey);
      _turnPage(forward: true);
      return;
    }

    // 中间 1/3 区域点击 - 显示菜单
    widget.onToggleMenu?.call();
  }

  void _handlePanDown(DragDownDetails details) {
    if (_isAnimating || _isResolvingTurn) return;
    _panStartLocalPosition = details.localPosition;
    _panStartTime = DateTime.now();
    _panTotalDelta = Offset.zero;
    _isPageSwipe = false;
    _isScrollDrag = false;
    _selectionActive = false;
    _selectionOnScrollPreviewPage = _isPreviewPageAtPosition(
      details.localPosition.dy,
    );
    _panAnchorLine = _getLineIndexAtPosition(details.localPosition.dy);
    _panAnchorChar = _panAnchorLine == null || _panAnchorLine! < 0
        ? null
        : _getCharIndexAtPosition(_panAnchorLine!, details.localPosition.dx);
  }

  Future<void> _turnPage({required bool forward}) async {
    if (_isAnimating || _isResolvingTurn) return;
    final toPage = forward ? widget.nextPage : widget.previousPage;
    if (widget.flipStyle != PageFlipStyle.none && toPage != null) {
      _startAnimation(toPage, forward);
      return;
    }
    if (widget.flipStyle != PageFlipStyle.none) {
      final resolver = forward
          ? widget.resolveNextBoundaryPage
          : widget.resolvePreviousBoundaryPage;
      if (resolver != null) {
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
          _isResolvingTurn = false;
        }
        if (!mounted) return;
        if (boundaryPage != null) {
          _startAnimation(boundaryPage, forward);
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

  void _handlePanStart(DragStartDetails details) {
    if (_isAnimating || _isResolvingTurn) return;
    widget.onUserInteraction?.call();
    // 有新拖动时先隐藏工具条
    if (_showToolbar) {
      setState(() {
        _showToolbar = false;
        _selectedText = null;
        _toolbarPos = null;
      });
    }
    // 记录起始位置但不立即激活选中
    _selectionActive = false;
    _panStartTime ??= DateTime.now();
    _panStartLocalPosition ??= details.localPosition;
    _panTotalDelta = Offset.zero;
    _isPageSwipe = false;
    _panAnchorLine ??= _getLineIndexAtPosition(details.localPosition.dy);
    if (_panAnchorChar == null &&
        _panAnchorLine != null &&
        _panAnchorLine! >= 0) {
      _panAnchorChar = _getCharIndexAtPosition(
        _panAnchorLine!,
        details.localPosition.dx,
      );
    }
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (_isAnimating || _isResolvingTurn) return;
    if (_panStartLocalPosition != null) {
      _panTotalDelta = details.localPosition - _panStartLocalPosition!;
    } else {
      _panTotalDelta += details.delta;
    }

    final horizontal = _panTotalDelta.dx.abs();
    final vertical = _panTotalDelta.dy.abs();
    _activateSelectionIfLongPressed();

    if (!_selectionActive &&
        widget.flipStyle == PageFlipStyle.scroll &&
        !_isPageSwipe &&
        (_isScrollDrag ||
            (vertical >= _scrollDragMinDistance &&
                vertical > horizontal * _swipeAxisRatio))) {
      _isScrollDrag = true;
      _panAnchorLine = null;
      _panAnchorChar = null;
      // 手指向上移动时内容向前滚动，与鼠标滚轮方向保持一致。
      unawaited(_applyContinuousScroll(-details.delta.dy));
      return;
    }

    if (!_selectionActive &&
        _isPanInPageTurnZone() &&
        (horizontal >= _swipeMinDistance || _isPageSwipe) &&
        horizontal > vertical * _swipeAxisRatio) {
      _isPageSwipe = true;
      _panAnchorLine = null;
      _panAnchorChar = null;
      return;
    }

    if (_isPageSwipe) return;
    if (_panAnchorLine == null || _panAnchorLine! < 0) return;

    if (!_selectionActive) return;

    final lineIndex = _getLineIndexAtPosition(details.localPosition.dy);
    if (lineIndex < 0) return;
    final charIndex = _getCharIndexAtPosition(
      lineIndex,
      details.localPosition.dx,
    );
    setState(() {
      _selEndLine = lineIndex;
      _selEndChar = charIndex;
    });
  }

  void _activateSelectionIfLongPressed() {
    if (_selectionActive ||
        _panStartTime == null ||
        _panAnchorLine == null ||
        _panAnchorLine! < 0) {
      return;
    }
    final elapsed = DateTime.now().difference(_panStartTime!).inMilliseconds;
    if (elapsed < _holdDuration.inMilliseconds) return;

    // 长按优先于水平翻页，避免选中文字时触发翻页。
    _selectionActive = true;
    _selStartLine = _panAnchorLine;
    _selStartChar = _panAnchorChar ?? 0;
    _selEndLine = _panAnchorLine;
    _selEndChar = _panAnchorChar ?? 0;
  }

  void _handlePanEnd(DragEndDetails details) {
    if (_isAnimating || _isResolvingTurn) {
      _resetPanTracking();
      return;
    }
    if (_isScrollDrag) {
      _resetPanTracking();
      return;
    }
    final velocity = details.velocity.pixelsPerSecond;
    if (!_selectionActive &&
        _isPanInPageTurnZone() &&
        _shouldTurnPageBySwipe(velocity)) {
      final dx = velocity.dx.abs() >= _swipeMinVelocity
          ? velocity.dx
          : _panTotalDelta.dx;
      final forward = dx < 0;
      LogHelper.debug(
        '[翻页] 横向滑动触发: dx=${_panTotalDelta.dx}, velocity=${velocity.dx}, forward=$forward',
        module: DebugFlags.pageFlipKey,
      );
      _resetPanTracking();
      _turnPage(forward: forward);
      return;
    }

    if (!_selectionActive || _selStartLine == null || _selEndLine == null) {
      // 按住时间不足就松开了，清除临时状态
      _resetPanTracking();
      return;
    }
    final selectedText = _getSelectedText();
    if (selectedText.isNotEmpty) {
      setState(() {
        _selectedText = selectedText;
        _toolbarPos = details.localPosition;
        _showToolbar = true;
      });
    }
    _resetPanTracking();
  }

  bool _shouldTurnPageBySwipe(Offset velocity) {
    final horizontal = _panTotalDelta.dx.abs();
    final vertical = _panTotalDelta.dy.abs();
    final velocityX = velocity.dx.abs();
    final velocityY = velocity.dy.abs();
    final distanceTriggered =
        horizontal >= _swipeMinDistance &&
        horizontal > vertical * _swipeAxisRatio;
    final velocityTriggered =
        velocityX >= _swipeMinVelocity && velocityX > velocityY;
    return distanceTriggered || velocityTriggered;
  }

  bool _isPanInPageTurnZone() {
    final start = _panStartLocalPosition;
    if (start == null) return false;
    final width = (context.findRenderObject() as RenderBox?)?.size.width ?? 0;
    if (width <= 0) return false;
    return start.dx < width / 3 || start.dx > width * 2 / 3;
  }

  void _resetPanTracking() {
    _selectionActive = false;
    _panStartTime = null;
    _panStartLocalPosition = null;
    _panTotalDelta = Offset.zero;
    _isPageSwipe = false;
    _isScrollDrag = false;
    _panAnchorLine = null;
    _panAnchorChar = null;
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

  void _dismissToolbar() {
    setState(() {
      _showToolbar = false;
      _selectedText = null;
      _toolbarPos = null;
      _selStartLine = _selStartChar = _selEndLine = _selEndChar = null;
      _selectionOnScrollPreviewPage = false;
    });
  }

  void _onAnimComplete() {
    if (!mounted) return;

    final forward = _isForward;
    setState(() {
      _isAnimating = false;
      _animFromPage = null;
      _animToPage = null;
    });

    if (forward) {
      final callback = widget.onNextPage;
      if (callback != null) unawaited(Future.sync(callback));
    } else {
      final callback = widget.onPreviousPage;
      if (callback != null) unawaited(Future.sync(callback));
    }
  }

  void _startAnimation(TextPage toPage, bool forward) {
    final controller = _animController;
    if (controller == null) return;

    LogHelper.debug(
      '[动画] 开始翻页动画: style=${widget.flipStyle}, forward=$forward',
      module: DebugFlags.pageFlipKey,
    );
    controller.duration = _animationDuration(widget.flipStyle);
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
      PageFlipStyle.simulation => const Duration(milliseconds: 1040),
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

    if (_isAnimating && _animFromPage != null && _animToPage != null) {
      return _AnimationPainter(
        fromPage: _animFromPage!,
        toPage: _animToPage!,
        config: widget.config,
        backgroundImage: widget.backgroundImage,
        inlineImages: widget.inlineImages,
        animation: _animController!,
        style: widget.flipStyle,
        isForward: _isForward,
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
      top = (lastLineBottom + padding).clamp(0, viewHeight - toolbarHeight);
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
    final eased = Curves.easeInOutCubic.transform(progress);
    final turnWidth = size.width * eased;
    final leadingX = isForward ? size.width - turnWidth : turnWidth;

    if (isForward) {
      to.paint(canvas, size);
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, leadingX, size.height));
      from.paint(canvas, size);
      canvas.restore();
    } else {
      to.paint(canvas, size);
      canvas.save();
      canvas.clipRect(
        Rect.fromLTWH(leadingX, 0, size.width - leadingX, size.height),
      );
      from.paint(canvas, size);
      canvas.restore();
    }

    final foldWidth = (size.width * 0.16 * (1 - eased)).clamp(18.0, 90.0);
    final foldRect = isForward
        ? Rect.fromLTWH(
            (leadingX - foldWidth).clamp(0.0, size.width),
            0,
            foldWidth,
            size.height,
          )
        : Rect.fromLTWH(
            leadingX.clamp(0.0, size.width),
            0,
            foldWidth,
            size.height,
          );

    final highlight = Paint()
      ..shader = LinearGradient(
        begin: isForward ? Alignment.centerLeft : Alignment.centerRight,
        end: isForward ? Alignment.centerRight : Alignment.centerLeft,
        colors: [
          Colors.white.withValues(alpha: 0.02),
          Colors.white.withValues(alpha: 0.28 * (1 - eased)),
          Colors.black.withValues(alpha: 0.18 * (1 - eased)),
        ],
      ).createShader(foldRect);
    canvas.drawRect(foldRect, highlight);

    _paintVerticalShadow(
      canvas,
      size,
      leadingX,
      isForward,
      opacity: 0.38 * (1 - (eased - 0.4).abs()).clamp(0.0, 1.0),
      widthFactor: 0.07,
    );

    final curlPath = Path();
    if (isForward) {
      curlPath
        ..moveTo(leadingX, 0)
        ..quadraticBezierTo(
          leadingX + foldWidth * 0.7,
          size.height / 2,
          leadingX,
          size.height,
        );
    } else {
      curlPath
        ..moveTo(leadingX, 0)
        ..quadraticBezierTo(
          leadingX - foldWidth * 0.7,
          size.height / 2,
          leadingX,
          size.height,
        );
    }
    canvas.drawPath(
      curlPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.18 * (1 - eased))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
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
