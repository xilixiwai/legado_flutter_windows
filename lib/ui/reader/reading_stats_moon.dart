part of 'reading_stats_page.dart';

/// Presentation only. The existing page owns every query and management action.
extension _MoonStatsLayout on _ReadingStatsPageState {
  Widget _buildMoonPage(String databaseLabel, MoonThemeTokens moon) {
    return ClipPath(
      key: _moonClipKey,
      clipper: _MoonStatsForegroundClipper(
        _moonOverlayRects,
        _moonOverlayRadius,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final overlayKey = _activeMoonOverlayKey;
            if (overlayKey != null) {
              // Resizing can relayout the overlay without rebuilding the page.
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _syncMoonOverlayClip(overlayKey),
              );
            }
            final width = constraints.maxWidth;
            final narrow = width <= MoonStatsLayout.narrowBreakpoint;
            final compact = width <= MoonStatsLayout.compactBreakpoint;
            final wide = width >= MoonStatsLayout.wideBreakpoint;
            final inset = narrow
                ? 16.0
                : (compact ? 24.0 : (wide ? 40.0 : 32.0));
            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    inset,
                    narrow ? 14 : 20,
                    inset,
                    compact ? 18 : 20,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: MoonStatsLayout.maxWidth,
                      ),
                      child: _moonHeader(
                        databaseLabel,
                        moon,
                        narrow: narrow,
                        wide: wide,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      key: const ValueKey('moon-stats-scroll'),
                      padding: EdgeInsets.fromLTRB(inset, 0, inset, 30),
                      children: [
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: MoonStatsLayout.maxWidth,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_loading)
                                  const Padding(
                                    padding: EdgeInsets.all(32),
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  )
                                else ...[
                                  _moonMetrics(
                                    moon,
                                    narrow: narrow,
                                    compact: compact,
                                    wide: wide,
                                  ),
                                  const SizedBox(height: 16),
                                  _moonTrend(moon, narrow: narrow, wide: wide),
                                  const SizedBox(height: 16),
                                  _moonRecords(moon, narrow: narrow),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _moonHeader(
    String databaseLabel,
    MoonThemeTokens moon, {
    required bool narrow,
    required bool wide,
  }) {
    final ink = moon.statsInk(context);
    final muted = moon.statsMuted(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Tooltip(
                message: '返回',
                child: TextButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(AppIcons.back, size: 17),
                  label: const Text('返回'),
                  style: TextButton.styleFrom(
                    foregroundColor: muted,
                    textStyle: Theme.of(
                      context,
                    ).textTheme.labelLarge?.copyWith(fontSize: 13),
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                    minimumSize: const Size(64, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '阅读统计',
                style: TextStyle(
                  color: ink,
                  fontSize: narrow
                      ? MoonStatsLayout.headingNarrowSize
                      : (wide
                            ? MoonStatsLayout.headingWideSize
                            : MoonStatsLayout.headingSize),
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (!narrow) ...[
                    Icon(AppIcons.statsManage, size: 16, color: muted),
                    const SizedBox(width: 9),
                  ],
                  Expanded(
                    child: Text(
                      '当前：$databaseLabel',
                      style: TextStyle(
                        color: muted,
                        fontSize: narrow ? 12 : 14,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Builder(
          builder: (anchorContext) => OutlinedButton.icon(
            onPressed: () => _openMoonStatsMenu(anchorContext),
            icon: narrow
                ? const SizedBox.shrink()
                : const Icon(AppIcons.statsManage, size: 16),
            label: const Text('统计管理'),
            style: OutlinedButton.styleFrom(
              foregroundColor: ink,
              backgroundColor: moon.statsButton,
              side: BorderSide(color: _moonPanelBorder(moon)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
              minimumSize: Size(0, narrow ? 36 : 40),
              padding: EdgeInsets.symmetric(horizontal: narrow ? 10 : 13),
              textStyle: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontSize: narrow ? 12 : 13),
            ),
          ),
        ),
      ],
    );
  }

  Widget _moonMetrics(
    MoonThemeTokens moon, {
    required bool narrow,
    required bool compact,
    required bool wide,
  }) {
    final metrics = <(String, String, IconData)>[
      ('连续阅读', '$_continuousDays 天', AppIcons.statsCalendar),
      ('阅读速度', _calcSpeed(), AppIcons.statsSpeed),
      ('总阅读时间', _fmtDur(_total['durationMs'] ?? 0), AppIcons.waiting),
      ('总中文字数', _fmtWds(_total['wordsRead'] ?? 0), AppIcons.file),
      ('今日阅读时间', _fmtDur(_today['durationMs'] ?? 0), AppIcons.waiting),
      ('本周阅读时间', _fmtDur(_weekly['durationMs'] ?? 0), AppIcons.statsCalendar),
      ('今日字数', _fmtWds(_today['wordsRead'] ?? 0), AppIcons.file),
      ('本周字数', _fmtWds(_weekly['wordsRead'] ?? 0), AppIcons.file),
    ];
    final gap = narrow ? 10.0 : (compact ? 12.0 : 14.0);
    final columns = compact ? 2 : 4;
    final minHeight = narrow
        ? MoonStatsLayout.metricNarrowHeight
        : (compact
              ? MoonStatsLayout.metricCompactHeight
              : (wide
                    ? MoonStatsLayout.metricWideHeight
                    : MoonStatsLayout.metricHeight));
    final valueSize = narrow
        ? MoonStatsLayout.metricNarrowSize
        : (wide ? MoonStatsLayout.metricWideSize : MoonStatsLayout.metricSize);
    return Column(
      children: [
        for (var row = 0; row < metrics.length ~/ columns; row++) ...[
          if (row > 0) SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var col = 0; col < columns; col++) ...[
                  if (col > 0) SizedBox(width: gap),
                  Expanded(
                    child: _card(
                      margin: EdgeInsets.zero,
                      child: ConstrainedBox(
                        key: ValueKey(
                          'moon-stats-metric-${row * columns + col}',
                        ),
                        constraints: BoxConstraints(minHeight: minHeight),
                        child: Padding(
                          padding: EdgeInsets.all(narrow ? 12 : 16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Icon(
                                  metrics[row * columns + col].$3,
                                  size: narrow ? 20 : 25,
                                  color: moon.statsInk(context),
                                ),
                              ),
                              SizedBox(width: narrow ? 8 : 12),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      metrics[row * columns + col].$1,
                                      style: TextStyle(
                                        color: moon.statsMuted(context),
                                        fontSize: narrow ? 12 : 14,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Tooltip(
                                      message: switch (row * columns + col) {
                                        2 => _fmtDurExact(
                                          _total['durationMs'] ?? 0,
                                        ),
                                        4 => _fmtDurExact(
                                          _today['durationMs'] ?? 0,
                                        ),
                                        5 => _fmtDurExact(
                                          _weekly['durationMs'] ?? 0,
                                        ),
                                        _ => '',
                                      },
                                      child: _MoonMetricValue(
                                        value: metrics[row * columns + col].$2,
                                        size: valueSize,
                                        unitSize: narrow ? 11 : 13,
                                        ink: moon.statsInk(context),
                                        muted: moon.statsMuted(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _moonSectionTitle(
    String title,
    IconData icon,
    MoonThemeTokens moon, {
    required bool narrow,
    String? unit,
  }) => Row(
    children: [
      Icon(icon, size: 19, color: moon.statsAccent(context)),
      const SizedBox(width: 9),
      Expanded(
        child: Text(
          title,
          style: TextStyle(
            fontSize: narrow ? 15 : 17,
            color: moon.statsInk(context),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      if (unit != null)
        Text(
          unit,
          style: TextStyle(
            fontSize: narrow ? 10 : 12,
            color: moon.statsMuted(context),
          ),
        ),
    ],
  );

  Widget _moonTrend(
    MoonThemeTokens moon, {
    required bool narrow,
    required bool wide,
  }) {
    final now = DateTime.now();
    final days = List.generate(7, (index) {
      final date = DateTime(now.year, now.month, now.day - 6 + index);
      final dateKey =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final existing = _dailyStats
          .where((d) => d['date'] == dateKey)
          .firstOrNull;
      return (date, math.max(0, existing?['durationMs'] as int? ?? 0));
    });
    final maxHours = days.map((d) => d.$2 / 3600000).fold(0.0, math.max);
    final axisMax = maxHours <= 2 ? 2.0 : maxHours.ceilToDouble();
    final textScale = MediaQuery.textScalerOf(context).scale(12) / 12;
    final chartHeight = narrow
        ? MoonStatsLayout.chartNarrowHeight
        : (wide
              ? MoonStatsLayout.chartWideHeight
              : MoonStatsLayout.chartHeight);
    final labelSpace =
        MediaQuery.textScalerOf(context).scale(narrow ? 10 : 11) * 1.5 + 5;
    final plotHeight = math.max(0.0, chartHeight - labelSpace);
    final tickValues = [axisMax, axisMax / 2, 0.0];
    final tickLabels = [
      for (final hours in tickValues)
        '${hours == 0 ? '0' : hours.toStringAsFixed(1)}h',
    ];
    final axisStyle = Theme.of(context).textTheme.bodyMedium!.copyWith(
      fontSize: narrow ? 10 : 11,
      color: moon.statsMuted(context),
    );
    final axisPainter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    var axisWidth = (narrow ? 28.0 : 42.0) * textScale;
    for (final label in tickLabels) {
      axisPainter.text = TextSpan(text: label, style: axisStyle);
      axisPainter.layout();
      axisWidth = math.max(axisWidth, axisPainter.width.ceilToDouble());
    }
    axisPainter.dispose();
    return _card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          narrow ? 12 : 22,
          14,
          narrow ? 12 : 22,
          12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _moonSectionTitle(
              '最近 7 天',
              AppIcons.readingStats,
              moon,
              narrow: narrow,
              unit: '单位：小时',
            ),
            const SizedBox(height: 11),
            if (_dailyStats.isEmpty)
              _moonEmpty('暂无阅读趋势', moon)
            else ...[
              SizedBox(
                height: chartHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: axisWidth,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          for (
                            var index = 0;
                            index < tickLabels.length;
                            index++
                          )
                            Positioned(
                              top: labelSpace + plotHeight * index / 2,
                              left: 0,
                              right: 0,
                              child: FractionalTranslation(
                                translation: const Offset(0, -.5),
                                child: Text(
                                  tickLabels[index],
                                  key: ValueKey('moon-stats-axis-$index'),
                                  maxLines: 1,
                                  style: axisStyle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    SizedBox(width: narrow ? 3 : 8),
                    Expanded(
                      child: CustomPaint(
                        painter: _MoonStatsGridPainter(
                          moon.statsGrid,
                          labelSpace,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (var index = 0; index < days.length; index++)
                              Expanded(
                                child: _MoonStatsBar(
                                  durationMs: days[index].$2,
                                  label: _weekdayLabel(days[index].$1.weekday),
                                  axisMax: axisMax,
                                  plotHeight: plotHeight,
                                  today: index == days.length - 1,
                                  narrow: narrow,
                                  moon: moon,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 5),
              Padding(
                padding: EdgeInsets.only(left: axisWidth + (narrow ? 3 : 8)),
                child: Row(
                  children: [
                    for (var index = 0; index < days.length; index++)
                      Expanded(
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 4,
                            ),
                            decoration: index == days.length - 1
                                ? BoxDecoration(
                                    color: moon.statsSelected,
                                    border: Border.all(
                                      color: moon.statsSelectedEdge,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  )
                                : null,
                            child: Text(
                              _weekdayLabel(days[index].$1.weekday),
                              style: TextStyle(
                                color: index == days.length - 1
                                    ? moon.statsInk(context)
                                    : moon.statsMuted(context),
                                fontSize: narrow ? 10 : 11,
                                fontWeight: index == days.length - 1
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _moonRecords(MoonThemeTokens moon, {required bool narrow}) => _card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: EdgeInsets.fromLTRB(narrow ? 12 : 20, 12, narrow ? 12 : 20, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _moonSectionTitle('各书记录', AppIcons.bookmark, moon, narrow: narrow),
          const SizedBox(height: 11),
          if (_perBook.isEmpty)
            _moonEmpty('暂无书籍记录', moon)
          else ...[
            if (!narrow) _moonRecordColumns(moon, header: true),
            for (final book in _perBook)
              _moonRecordColumns(
                moon,
                book: book,
                narrow: narrow,
                last: identical(book, _perBook.last),
              ),
          ],
        ],
      ),
    ),
  );

  Widget _moonRecordColumns(
    MoonThemeTokens moon, {
    Map<String, dynamic>? book,
    bool header = false,
    bool narrow = false,
    bool last = false,
  }) {
    final style = TextStyle(
      color: moon.statsMuted(context),
      fontSize: header ? 12 : (narrow ? 11 : 13),
    );
    Widget text(String value) => Text(value, style: style);
    Widget name() => Row(
      children: [
        Container(
          width: narrow ? 26 : 30,
          height: narrow ? 36 : 38,
          decoration: BoxDecoration(
            color: moon.statsBook,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Icon(AppIcons.book, size: 16, color: moon.statsInk(context)),
        ),
        SizedBox(width: narrow ? 9 : 12),
        Expanded(
          child: Text(
            book!['bookName'] as String? ?? '未知',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: moon.statsInk(context),
              fontSize: narrow ? 13 : 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
    final actions = header
        ? text('操作')
        : Builder(
            builder: (anchorContext) => IconButton(
              tooltip: '管理记录',
              onPressed: () => _openMoonStatsMenu(anchorContext, book: book),
              icon: Icon(
                AppIcons.readerMore,
                size: 18,
                color: moon.statsMuted(context),
              ),
              style: IconButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(34, 32),
              ),
            ),
          );
    return Container(
      constraints: BoxConstraints(minHeight: header ? 30 : (narrow ? 76 : 60)),
      padding: EdgeInsets.symmetric(
        horizontal: narrow ? 0 : 8,
        vertical: header ? 0 : 5,
      ),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: moon.statsLine)),
      ),
      child: Row(
        children: [
          Expanded(flex: 2, child: header ? text('书名') : name()),
          const SizedBox(width: 12),
          if (narrow)
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Tooltip(
                    message: _fmtDurExact(book!['durationMs'] as int),
                    child: text(_fmtDur(book['durationMs'] as int)),
                  ),
                  const SizedBox(height: 3),
                  text(_fmtWds(book['wordsRead'] as int)),
                ],
              ),
            )
          else ...[
            Expanded(
              child: header
                  ? text('阅读时间')
                  : Tooltip(
                      message: _fmtDurExact(book!['durationMs'] as int),
                      child: text(_fmtDur(book['durationMs'] as int)),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: header
                  ? text('阅读字数')
                  : text(_fmtWds(book!['wordsRead'] as int)),
            ),
          ],
          const SizedBox(width: 12),
          SizedBox(width: narrow ? 32 : 48, child: actions),
        ],
      ),
    );
  }

  Widget _moonEmpty(String label, MoonThemeTokens moon) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Column(
      children: [
        Icon(AppIcons.file, size: 24, color: moon.statsAccent(context)),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(fontSize: 13, color: moon.statsMuted(context)),
        ),
      ],
    ),
  );
}

class _MoonMetricValue extends StatelessWidget {
  const _MoonMetricValue({
    required this.value,
    required this.size,
    required this.unitSize,
    required this.ink,
    required this.muted,
  });
  final String value;
  final double size, unitSize;
  final Color ink, muted;

  @override
  Widget build(BuildContext context) => Semantics(
    label: value,
    child: ExcludeSemantics(
      child: Text.rich(
        TextSpan(
          children: [
            for (final match in RegExp(r'[\d,.]+|[^\d,.]+').allMatches(value))
              TextSpan(
                text: match.group(0),
                style: TextStyle(
                  fontSize: RegExp(r'\d').hasMatch(match.group(0)!)
                      ? size
                      : unitSize,
                  fontWeight: RegExp(r'\d').hasMatch(match.group(0)!)
                      ? FontWeight.w600
                      : FontWeight.w500,
                  color: RegExp(r'\d').hasMatch(match.group(0)!) ? ink : muted,
                ),
              ),
          ],
        ),
        style: TextStyle(fontSize: size, height: 1.45),
      ),
    ),
  );
}

class _MoonStatsGridPainter extends CustomPainter {
  const _MoonStatsGridPainter(this.color, this.topInset);
  final Color color;
  final double topInset;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = topInset + (size.height - topInset) * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_MoonStatsGridPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.topInset != topInset;
}

class _MoonStatsBar extends StatefulWidget {
  const _MoonStatsBar({
    required this.durationMs,
    required this.label,
    required this.axisMax,
    required this.plotHeight,
    required this.today,
    required this.narrow,
    required this.moon,
  });
  final int durationMs;
  final String label;
  final double axisMax, plotHeight;
  final bool today, narrow;
  final MoonThemeTokens moon;
  @override
  State<_MoonStatsBar> createState() => _MoonStatsBarState();
}

class _MoonStatsBarState extends State<_MoonStatsBar> {
  bool _hovered = false;
  @override
  Widget build(BuildContext context) {
    final hours = widget.durationMs / 3600000;
    final barHeight = hours / widget.axisMax * widget.plotHeight;
    return Semantics(
      label:
          '${widget.today ? '今日' : widget.label} · ${hours.toStringAsFixed(1)} 小时',
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              widget.durationMs <= 0 ? '' : '${hours.toStringAsFixed(1)}h',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: widget.moon.statsMuted(context),
                fontSize: widget.narrow ? 10 : 11,
              ),
            ),
            const SizedBox(height: 5),
            Container(
              key: ValueKey('moon-stats-bar-${widget.label}'),
              height: math.max(widget.durationMs > 0 ? 3 : 0, barHeight),
              width: 48,
              margin: EdgeInsets.symmetric(horizontal: widget.narrow ? 2 : 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: _hovered
                      ? widget.moon.statsBarHover
                      : (widget.today
                            ? widget.moon.statsBarToday
                            : widget.moon.statsBar),
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(7),
                ),
                border: Border.all(
                  color: widget.today
                      ? widget.moon.statsSelectedEdge
                      : widget.moon.statsLine,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Only the covered foreground stops painting; scroll/layout/state stay mounted.
class _MoonStatsForegroundClipper extends CustomClipper<Path> {
  const _MoonStatsForegroundClipper(this.holes, this.radius);
  final List<Rect> holes;
  final double radius;
  @override
  Path getClip(Size size) {
    var path = Path()..addRect(Offset.zero & size);
    for (final rect in holes) {
      path = Path.combine(
        PathOperation.difference,
        path,
        Path()
          ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius))),
      );
    }
    return path;
  }

  @override
  bool shouldReclip(_MoonStatsForegroundClipper oldClipper) =>
      oldClipper.holes != holes || oldClipper.radius != radius;
}

class _MoonStatsMenuPosition extends SingleChildLayoutDelegate {
  const _MoonStatsMenuPosition(this.anchor);
  final Rect anchor;
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.min(
          MoonStatsLayout.menuWidth,
          math.max(0, constraints.maxWidth - 16),
        ),
        maxHeight: math.max(0, constraints.maxHeight - 16),
      );
  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    (anchor.right - childSize.width).clamp(
      8,
      math.max(8, size.width - childSize.width - 8),
    ),
    (anchor.bottom + 6).clamp(
      8,
      math.max(8, size.height - childSize.height - 8),
    ),
  );
  @override
  bool shouldRelayout(_MoonStatsMenuPosition oldDelegate) =>
      oldDelegate.anchor != anchor;
}
