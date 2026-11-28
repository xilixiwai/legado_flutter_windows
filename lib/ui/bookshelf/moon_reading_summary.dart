import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/dao/reading_session_dao.dart';
import '../../data/database/app_database.dart';
import '../reader/reading_stats_page.dart';
import '../theme/app_icons.dart';
import '../theme/moon_theme.dart';

/// A scoped reading summary. It only reads the existing session statistics.
class MoonReadingSummary extends StatefulWidget {
  const MoonReadingSummary({super.key});

  @override
  State<MoonReadingSummary> createState() => _MoonReadingSummaryState();
}

class _MoonReadingSummaryState extends State<MoonReadingSummary> {
  AppDatabase? _database;
  Future<_ReadingSummary>? _summary;
  bool _active = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final database = Provider.of<AppDatabase?>(context);
    final active = TickerMode.valuesOf(context).enabled;
    final databaseChanged = !identical(database, _database);
    final reactivated = active && !_active;
    _database = database;
    _active = active;

    if (databaseChanged) {
      // A new FutureBuilder identity below prevents the previous vault's data
      // from being retained while the new database is loading.
      _summary = null;
    }
    if (database != null && active && (_summary == null || reactivated)) {
      _summary = _load(database);
    }
  }

  Future<_ReadingSummary> _load(AppDatabase database) async {
    // Returning from the reader can race with its queued session write.
    await ReadingSessionDao.waitForPendingWrites(database);
    final dao = ReadingSessionDao(database);
    final weekly = await dao.getWeeklyStats();
    final total = await dao.getTotalStats();
    final daily = await dao.getDailyStats(7);
    final now = DateTime.now();
    final byDate = {for (final row in daily) row['date'] as String: row};
    final days = List.generate(7, (index) {
      final date = DateTime(now.year, now.month, now.day - 6 + index);
      final key =
          '${date.year}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
      final row = byDate[key];
      return _ReadingDay(
        date: date,
        durationMs: math.max(0, row?['durationMs'] as int? ?? 0),
        wordsRead: math.max(0, row?['wordsRead'] as int? ?? 0),
      );
    });
    return _ReadingSummary(
      weeklyMs: weekly['durationMs'] ?? 0,
      totalMs: total['durationMs'] ?? 0,
      days: days,
    );
  }

  void _refresh() {
    final database = _database;
    if (!mounted || !_active || database == null) return;
    setState(() => _summary = _load(database));
  }

  Future<void> _openDetails() async {
    final database = _database;
    if (database == null) return;
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const ReadingStatsPage()));
    if (mounted && identical(database, _database)) {
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_ReadingSummary>(
      key: ObjectKey(_database),
      future: _summary,
      builder: (context, snapshot) {
        final unavailable = _database == null;
        final failed = snapshot.hasError;
        final data = failed ? null : snapshot.data;
        final loading = !unavailable && !failed && data == null;
        final c = MoonThemeTokens.of(context);
        final summary = MoonGlassPanel(
          key: const ValueKey('moon-reading-totals'),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(AppIcons.readingStats, size: 20, color: c.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '阅读统计',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: c.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: unavailable ? null : _openDetails,
                    child: const Text('查看详情'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _ReadingMetric(
                      label: '本周阅读',
                      value: data == null ? '—' : _duration(data.weeklyMs),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _ReadingMetric(
                      label: '累计阅读',
                      value: data == null ? '—' : _duration(data.totalMs),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Divider(color: c.edge.withValues(alpha: .45), height: 1),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text('近7天阅读', style: TextStyle(color: c.muted)),
                  Text(
                    data == null ? '—' : '${data.readingDays} 天',
                    key: const ValueKey('moon-reading-days'),
                    style: TextStyle(color: c.ink, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              if (loading) ...[
                const SizedBox(height: 8),
                Text(
                  '正在读取阅读记录…',
                  key: const ValueKey('moon-reading-loading'),
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ],
              if (unavailable) ...[
                const SizedBox(height: 8),
                Text(
                  '阅读记录尚未连接',
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ],
              if (failed)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '阅读记录暂不可用',
                        style: TextStyle(color: c.muted, fontSize: 12),
                      ),
                    ),
                    TextButton(onPressed: _refresh, child: const Text('重试')),
                  ],
                ),
            ],
          ),
        );
        final trend = _ReadingTrend(days: data?.days);
        return LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            if (constraints.maxWidth < 620 * scale) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [summary, const SizedBox(height: 16), trend],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: summary),
                const SizedBox(width: 16),
                Expanded(child: trend),
              ],
            );
          },
        );
      },
    );
  }
}

class _ReadingMetric extends StatelessWidget {
  const _ReadingMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = MoonThemeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: TextStyle(color: c.muted)),
        const SizedBox(height: 8),
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: c.ink,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _ReadingTrend extends StatelessWidget {
  const _ReadingTrend({required this.days});

  final List<_ReadingDay>? days;

  @override
  Widget build(BuildContext context) {
    final c = MoonThemeTokens.of(context);
    final values = days;
    final hasDuration = values?.any((day) => day.durationMs > 0) ?? false;
    return MoonGlassPanel(
      key: const ValueKey('moon-reading-trend'),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '阅读趋势',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: c.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text('近7天 · 阅读时长', style: TextStyle(color: c.muted, fontSize: 12)),
          const SizedBox(height: 18),
          Semantics(
            image: true,
            label: values == null
                ? '阅读趋势等待记录'
                : '近7天阅读时长：${values.map((day) => '${day.label} ${_duration(day.durationMs)}').join('，')}',
            child: ExcludeSemantics(
              child: SizedBox(
                height: 86,
                width: double.infinity,
                child: CustomPaint(
                  painter: _ReadingTrendPainter(
                    days: values ?? const [],
                    color: c.accent,
                    gridColor: c.edge.withValues(alpha: .35),
                  ),
                  child: !hasDuration
                      ? Center(
                          child: Text(
                            values == null ? '等待阅读记录' : '暂无阅读时长',
                            style: TextStyle(color: c.muted, fontSize: 12),
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (values != null)
            Row(
              children: [
                for (final day in values)
                  Expanded(
                    child: Text(
                      day.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.muted, fontSize: 10),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ReadingTrendPainter extends CustomPainter {
  const _ReadingTrendPainter({
    required this.days,
    required this.color,
    required this.gridColor,
  });

  final List<_ReadingDay> days;
  final Color color;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final baseline = size.height - 3;
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = .7;
    for (final fraction in [0.0, .5, 1.0]) {
      final y = 3 + (baseline - 3) * fraction;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (days.isEmpty || size.width <= 0) return;
    final maximum = days.fold<int>(
      0,
      (largest, day) => math.max(largest, day.durationMs),
    );
    if (maximum == 0) return;

    final line = Path();
    final points = <Offset>[];
    for (var index = 0; index < days.length; index++) {
      final x = size.width * (index + .5) / days.length;
      final y = baseline - (baseline - 6) * days[index].durationMs / maximum;
      final point = Offset(x, y);
      points.add(point);
      if (index == 0) {
        line.moveTo(x, y);
      } else {
        line.lineTo(x, y);
      }
    }
    final fill = Path.from(line)
      ..lineTo(points.last.dx, baseline)
      ..lineTo(points.first.dx, baseline)
      ..close();
    canvas.drawPath(fill, Paint()..color = color.withValues(alpha: .12));
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
    final dot = Paint()..color = color;
    for (var index = 0; index < points.length; index++) {
      if (days[index].durationMs > 0) {
        canvas.drawCircle(points[index], 2.5, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_ReadingTrendPainter oldDelegate) =>
      oldDelegate.days != days ||
      oldDelegate.color != color ||
      oldDelegate.gridColor != gridColor;
}

class _ReadingSummary {
  const _ReadingSummary({
    required this.weeklyMs,
    required this.totalMs,
    required this.days,
  });

  final int weeklyMs;
  final int totalMs;
  final List<_ReadingDay> days;

  int get readingDays =>
      days.where((day) => day.durationMs > 0 || day.wordsRead > 0).length;
}

class _ReadingDay {
  const _ReadingDay({
    required this.date,
    required this.durationMs,
    required this.wordsRead,
  });

  final DateTime date;
  final int durationMs;
  final int wordsRead;

  String get label => '${date.month}/${date.day}';
}

String _duration(int milliseconds) {
  if (milliseconds <= 0) return '0 分钟';
  final minutes = milliseconds ~/ Duration.millisecondsPerMinute;
  if (minutes == 0) return '不足1分钟';
  final hours = minutes ~/ Duration.minutesPerHour;
  final remainder = minutes % Duration.minutesPerHour;
  if (hours == 0) return '$minutes 分钟';
  return remainder == 0 ? '$hours 小时' : '$hours 小时 $remainder 分钟';
}
