import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'page_entities/text_page.dart';
import 'page_entities/read_config.dart';
import 'page_view/page_view.dart';
import 'painter/text_page_painter.dart';
import '../settings/replace_rule_edit_page.dart';
import '../../utils/logger.dart';
import 'package:url_launcher/url_launcher.dart';

class ReadView extends StatefulWidget {
  final TextPage page;
  final ReadConfig config;
  final ui.Image? backgroundImage;
  final TextPage? nextPage;
  final TextPage? previousPage;
  final PageFlipStyle flipStyle;
  final VoidCallback? onNextPage;
  final VoidCallback? onPreviousPage;
  final VoidCallback? onToggleMenu;
  final Function(int lineIndex)? onLineTap;
  final Function(String selectedText)? onSearch;

  /// 搜索关键词（持久高亮）
  final String? searchKeyword;

  /// 搜索命中在章节内的绝对偏移（用于单命中高亮）
  final int? searchHitStartOffset;
  final int? searchHitEndOffset;
  final int searchHighlightVersion;

  /// 当前页在章节内容中的起始偏移
  final int pageStartOffset;

  const ReadView({
    super.key,
    required this.page,
    required this.config,
    this.backgroundImage,
    this.nextPage,
    this.previousPage,
    this.flipStyle = PageFlipStyle.none,
    this.onNextPage,
    this.onPreviousPage,
    this.onToggleMenu,
    this.onLineTap,
    this.onSearch,
    this.searchKeyword,
    this.searchHitStartOffset,
    this.searchHitEndOffset,
    this.searchHighlightVersion = 0,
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
  AnimationController? _animController;
  TextPage? _animFromPage;
  TextPage? _animToPage;
  bool _isForward = true;

  // 鼠标滚轮翻页相关
  DateTime _lastScrollTime = DateTime.now();
  static const int _minScrollIntervalMs = 150; // 最小翻页间隔（毫秒）
  static const double _scrollThreshold = 30.0; // 滚动阈值（像素）
  double _scrollAccumulator = 0;

  // 选中按住延迟
  static const Duration _holdDuration = Duration(milliseconds: 150);

  @override
  void initState() {
    super.initState();
    if (widget.flipStyle != PageFlipStyle.none) {
      _animController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 300),
      );
      _animController!.addListener(() => setState(() {}));
      _animController!.addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _onAnimComplete();
        }
      });
    }
  }

  @override
  void dispose() {
    _animController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerSignal: _handlePointerSignal,
      child: Stack(
        children: [
          GestureDetector(
            onTapUp: _handleTapUp,
            onPanStart: _handlePanStart,
            onPanUpdate: _handlePanUpdate,
            onPanEnd: _handlePanEnd,
            child: CustomPaint(painter: _buildPainter(), size: Size.infinite),
          ),
          if (_showToolbar) _buildToolbar(),
        ],
      ),
    );
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      _handleMouseScroll(event);
    }
  }

  void _handleMouseScroll(PointerScrollEvent event) {
    if (_isAnimating) return;
    final now = DateTime.now();
    final timeSinceLastScroll = now.difference(_lastScrollTime).inMilliseconds;

    // 累积滚动距离
    _scrollAccumulator += event.scrollDelta.dy;

    // 判断是否应该翻页
    final shouldTurnPage = _scrollAccumulator.abs() >= _scrollThreshold;
    final hasEnoughInterval = timeSinceLastScroll >= _minScrollIntervalMs;

    if (shouldTurnPage && hasEnoughInterval) {
      // 确定翻页方向并执行
      if (_scrollAccumulator > 0) {
        widget.onNextPage?.call();
      } else {
        widget.onPreviousPage?.call();
      }

      // 重置状态
      _scrollAccumulator = 0;
      _lastScrollTime = now;
    } else if (shouldTurnPage && !hasEnoughInterval) {
      // 达到阈值但时间间隔不够，保留部分累积值以便下次快速触发
      _scrollAccumulator = _scrollAccumulator > 0
          ? _scrollAccumulator - _scrollThreshold
          : _scrollAccumulator + _scrollThreshold;
    }

    // 防止累积值过大（超过3倍阈值时重置）
    if (_scrollAccumulator.abs() > _scrollThreshold * 3) {
      _scrollAccumulator = 0;
    }
  }

  void _handleTapUp(TapUpDetails details) {
    if (_isAnimating) return;

    // 工具条显示时点击任意位置先消失工具条
    if (_showToolbar) {
      _dismissToolbar();
      return;
    }

    final screenWidth = MediaQuery.of(context).size.width;
    final tapX = details.globalPosition.dx;

    // 左侧 1/3 区域点击 - 上一页
    if (tapX < screenWidth / 3) {
      if (widget.flipStyle != PageFlipStyle.none &&
          widget.previousPage != null) {
        _startAnimation(widget.previousPage!, false);
      } else {
        widget.onPreviousPage?.call();
      }
      return;
    }

    // 右侧 1/3 区域点击 - 下一页
    if (tapX > screenWidth * 2 / 3) {
      if (widget.flipStyle != PageFlipStyle.none && widget.nextPage != null) {
        _startAnimation(widget.nextPage!, true);
      } else {
        widget.onNextPage?.call();
      }
      return;
    }

    // 中间 1/3 区域点击 - 显示菜单
    widget.onToggleMenu?.call();
  }

  int _getLineIndexAtPosition(double y) {
    var currentY = widget.config.pagePaddingVertical;

    for (var i = 0; i < widget.page.lines.length; i++) {
      final line = widget.page.lines[i];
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
    if (lineIndex < 0 || lineIndex >= widget.page.lines.length) return 0;
    final line = widget.page.lines[lineIndex];
    final text = line.lineText;
    if (text.isEmpty) return 0;

    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: widget.config.fontSize,
          color: widget.config.textColor,
          fontFamily: widget.config.fontFamily.isNotEmpty
              ? widget.config.fontFamily
              : null,
          letterSpacing: widget.config.letterSpacing,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    tp.layout();

    final pos = tp.getPositionForOffset(
      Offset(x - widget.config.pagePaddingHorizontal, 0),
    );
    return pos.offset;
  }

  void _handlePanStart(DragStartDetails details) {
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
    _panStartTime = DateTime.now();
    _panAnchorLine = _getLineIndexAtPosition(details.localPosition.dy);
    if (_panAnchorLine != null && _panAnchorLine! >= 0) {
      _panAnchorChar = _getCharIndexAtPosition(
        _panAnchorLine!,
        details.localPosition.dx,
      );
    }
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (_panAnchorLine == null || _panAnchorLine! < 0) return;

    if (!_selectionActive) {
      // 按住不足 150ms 不激活选中（防误触）
      final elapsed = DateTime.now().difference(_panStartTime!).inMilliseconds;
      if (elapsed < _holdDuration.inMilliseconds) return;
      // 激活选中，从按下的起始位置开始
      _selectionActive = true;
      _selStartLine = _panAnchorLine;
      _selStartChar = _panAnchorChar ?? 0;
      _selEndLine = _panAnchorLine;
      _selEndChar = _panAnchorChar ?? 0;
    }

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

  void _handlePanEnd(DragEndDetails details) {
    if (!_selectionActive || _selStartLine == null || _selEndLine == null) {
      // 按住时间不足就松开了，清除临时状态
      _selectionActive = false;
      _panAnchorLine = null;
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
    _selectionActive = false;
    _panAnchorLine = null;
  }

  String _getSelectedText() {
    if (_selStartLine == null || _selEndLine == null) return '';
    final lines = widget.page.lines;
    final sLine = _selStartLine!;
    final eLine = _selEndLine!;
    final sChar = _selStartChar ?? 0;
    final eChar = _selEndChar ?? 0;

    if (sLine == eLine) {
      final text = lines[sLine].lineText;
      final start = sChar < eChar ? sChar : eChar;
      final end = sChar < eChar ? eChar : sChar;
      return text.substring(start, end.clamp(0, text.length));
    }

    final buffer = StringBuffer();
    if (sLine < eLine) {
      buffer.write(
        lines[sLine].lineText.substring(
          sChar.clamp(0, lines[sLine].lineText.length),
        ),
      );
      for (var i = sLine + 1; i < eLine; i++) {
        buffer.write('\n${lines[i].lineText}');
      }
      buffer.write(
        '\n${lines[eLine].lineText.substring(0, eChar.clamp(0, lines[eLine].lineText.length))}',
      );
    } else {
      buffer.write(
        lines[eLine].lineText.substring(
          eChar.clamp(0, lines[eLine].lineText.length),
        ),
      );
      for (var i = eLine + 1; i < sLine; i++) {
        buffer.write('\n${lines[i].lineText}');
      }
      buffer.write(
        '\n${lines[sLine].lineText.substring(0, sChar.clamp(0, lines[sLine].lineText.length))}',
      );
    }
    return buffer.toString();
  }

  double _getLineY(int lineIndex) {
    var currentY = widget.config.pagePaddingVertical;
    for (var i = 0; i < lineIndex && i < widget.page.lines.length; i++) {
      currentY +=
          widget.page.lines[i].topSpacing + widget.page.lines[i].lineHeight;
    }
    if (lineIndex >= 0 && lineIndex < widget.page.lines.length) {
      currentY += widget.page.lines[lineIndex].topSpacing;
    }
    return currentY;
  }

  void _dismissToolbar() {
    setState(() {
      _showToolbar = false;
      _selectedText = null;
      _toolbarPos = null;
      _selStartLine = _selStartChar = _selEndLine = _selEndChar = null;
    });
  }

  void _onAnimComplete() {
    _isAnimating = false;
    _animController?.reset();
    _animFromPage = null;
    _animToPage = null;
    if (_isForward) {
      widget.onNextPage?.call();
    } else {
      widget.onPreviousPage?.call();
    }
  }

  void _startAnimation(TextPage toPage, bool forward) {
    LogHelper.info('[动画] 开始翻页动画: style=${widget.flipStyle}, forward=$forward');
    _animFromPage = widget.page;
    _animToPage = toPage;
    _isForward = forward;
    _isAnimating = true;
    _animController?.forward();
  }

  CustomPainter _buildPainter() {
    if (_isAnimating && _animFromPage != null && _animToPage != null) {
      return _AnimationPainter(
        fromPage: _animFromPage!,
        toPage: _animToPage!,
        config: widget.config,
        backgroundImage: widget.backgroundImage,
        progress: _animController?.value ?? 0,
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
      );
    }
    return TextPagePainter(
      page: widget.page,
      config: widget.config,
      backgroundImage: widget.backgroundImage,
      currentLineIndex: _currentLineIndex,
      searchKeyword: widget.searchKeyword,
      searchHitStartOffset: widget.searchHitStartOffset,
      searchHitEndOffset: widget.searchHitEndOffset,
      searchHighlightVersion: widget.searchHighlightVersion,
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
        _getLineY(eLine) + widget.page.lines[eLine].lineHeight;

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

    return Positioned(
      top: top,
      left: left,
      child: GestureDetector(
        onTap: () {},
        behavior: HitTestBehavior.opaque,
        child: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(8),
          color: Colors.grey[800],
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
                    final text = _selectedText!;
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
                onPressed: () {
                  if (_selectedText != null && _selectedText!.isNotEmpty) {
                    final text = _selectedText!;
                    _dismissToolbar();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            ReplaceRuleEditPage(initialPattern: text),
                      ),
                    );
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

class _AnimationPainter extends CustomPainter {
  final TextPage fromPage;
  final TextPage toPage;
  final ReadConfig config;
  final ui.Image? backgroundImage;
  final double progress;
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
  final int pageStartOffset;

  const _AnimationPainter({
    required this.fromPage,
    required this.toPage,
    required this.config,
    this.backgroundImage,
    required this.progress,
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
    this.pageStartOffset = 0,
  });

  TextPagePainter _makePainter(TextPage page, {int lineIdx = -1}) {
    return TextPagePainter(
      page: page,
      config: config,
      backgroundImage: backgroundImage,
      currentLineIndex: lineIdx,
      searchKeyword: searchKeyword,
      searchHitStartOffset: searchHitStartOffset,
      searchHitEndOffset: searchHitEndOffset,
      searchHighlightVersion: searchHighlightVersion,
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
      case PageFlipStyle.simulation:
        _paintSlide(canvas, size, from, to);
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
    from.paint(canvas, size);

    canvas.save();
    if (isForward) {
      // 下一页：新页从右侧滑入
      canvas.translate(size.width * (1 - progress), 0);
      canvas.clipRect(Rect.fromLTWH(0, 0, size.width * progress, size.height));
    } else {
      // 上一页：新页从左侧滑入
      canvas.translate(-size.width * (1 - progress), 0);
      canvas.clipRect(
        Rect.fromLTWH(
          size.width * (1 - progress),
          0,
          size.width * progress,
          size.height,
        ),
      );
    }
    to.paint(canvas, size);
    canvas.restore();
  }

  void _paintCover(
    Canvas canvas,
    Size size,
    TextPagePainter from,
    TextPagePainter to,
  ) {
    from.paint(canvas, size);

    canvas.save();
    if (isForward) {
      canvas.translate(size.width * (1 - progress), 0);
      canvas.clipRect(Rect.fromLTWH(0, 0, size.width * progress, size.height));
    } else {
      canvas.translate(-size.width * (1 - progress), 0);
      canvas.clipRect(
        Rect.fromLTWH(
          size.width * (1 - progress),
          0,
          size.width * progress,
          size.height,
        ),
      );
    }
    to.paint(canvas, size);
    canvas.restore();
  }

  void _paintScroll(
    Canvas canvas,
    Size size,
    TextPagePainter from,
    TextPagePainter to,
  ) {
    final dy = size.height * progress;
    canvas.save();
    canvas.translate(0, isForward ? -dy : dy);
    from.paint(canvas, size);
    canvas.restore();

    canvas.save();
    canvas.translate(0, isForward ? size.height - dy : -size.height + dy);
    to.paint(canvas, size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AnimationPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.fromPage != fromPage ||
        oldDelegate.toPage != toPage ||
        oldDelegate.searchHighlightVersion != searchHighlightVersion;
  }
}
