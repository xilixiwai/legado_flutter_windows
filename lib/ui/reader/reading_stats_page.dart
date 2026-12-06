import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../data/database/app_database.dart';
import '../../data/dao/reading_session_dao.dart';
import '../../providers/privacy_mode_provider.dart';
import '../theme/app_icons.dart';
import '../theme/moon_theme.dart';
import 'package:drift/drift.dart' hide Column;

part 'reading_stats_moon.dart';

class ReadingStatsPage extends StatefulWidget {
  const ReadingStatsPage({super.key});

  /// Keeps the shared Moon scene stable when opening this transparent page.
  static Route<void> buildRoute(BuildContext context) =>
      buildMoonPageRoute<void>(
        context,
        builder: (_) => const ReadingStatsPage(),
      );

  @override
  State<ReadingStatsPage> createState() => _ReadingStatsPageState();
}

class _ReadingStatsPageState extends State<ReadingStatsPage> {
  Map<String, int> _total = const {};
  Map<String, int> _today = const {};
  Map<String, int> _weekly = {};
  List<Map<String, dynamic>> _perBook = [];
  List<Map<String, dynamic>> _dailyStats = [];
  int _continuousDays = 0;
  bool _loading = true;
  final GlobalKey _moonClipKey = GlobalKey();
  GlobalKey? _activeMoonOverlayKey;
  List<Rect> _moonOverlayRects = const [];
  double _moonOverlayRadius = 18;

  MoonThemeTokens? get _moon => MoonThemeTokens.maybeOf(context);

  Color _muted(Color legacy) => _moon?.statsMuted(context) ?? legacy;
  Color _accent(Color legacy) => _moon?.statsAccent(context) ?? legacy;

  // Statistics predate the Optical business surfaces. Keep every existing
  // profile on its original Card path; only Moon opts into local glass.
  Widget _card({required Widget child, EdgeInsetsGeometry? margin}) =>
      _moon == null
      ? Card(margin: margin, child: child)
      : Padding(
          padding: margin ?? EdgeInsets.zero,
          child: MoonGlassPanel(
            shadow: false,
            gradient: _moonPanelGradient(_moon!),
            borderColor: _moonPanelBorder(_moon!),
            borderWidth: 1,
            child: child,
          ),
        );

  LinearGradient _moonPanelGradient(MoonThemeTokens moon) {
    final needsBacking = MoonSceneScope.needsTextBackingOf(context);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: needsBacking && !moon.dark
          ? [moon.statsLightPanelTop, moon.statsLightPanelBottom]
          : [moon.statsPanelTop, moon.statsPanelBottom],
    );
  }

  Color _moonPanelBorder(MoonThemeTokens moon) {
    final needsLightBacking =
        MoonSceneScope.needsTextBackingOf(context) && !moon.dark;
    return needsLightBacking
        ? moon.statsLightPanelBorder
        : moon.statsPanelBorder;
  }

  Widget _copy(Widget child) => _moon == null
      ? child
      : MoonCopyScrim(
          enabled: MoonSceneScope.needsTextBackingOf(context),
          child: child,
        );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final db = context.read<AppDatabase>();
      await ReadingSessionDao.waitForPendingWrites(db);
      final dao = ReadingSessionDao(db);
      _total = await dao.getTotalStats();
      _today = await dao.getTodayStats();
      _weekly = await dao.getWeeklyStats();
      _perBook = await dao.getStatsPerBook();
      _dailyStats = await dao.getDailyStats(7);
      _continuousDays = await dao.getContinuousDays();

      // 旧统计数据没有 book_name，需要从书架表补一次名称。
      for (final book in _perBook) {
        final storedName = (book['bookName'] as String? ?? '').trim();
        book['bookName'] = await _resolveBookName(
          db,
          book['bookUrl'] as String,
          storedName,
        );
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<String> _resolveBookName(
    AppDatabase db,
    String bookUrl,
    String storedName,
  ) async {
    final rows = await db
        .customSelect(
          'SELECT name FROM books WHERE book_url = ? OR toc_url = ? '
          'ORDER BY CASE WHEN book_url = ? THEN 0 ELSE 1 END LIMIT 1',
          variables: [
            Variable.withString(bookUrl),
            Variable.withString(bookUrl),
            Variable.withString(bookUrl),
          ],
        )
        .get();
    if (rows.isNotEmpty) {
      final name = rows.first.read<String>('name').trim();
      if (name.isNotEmpty) return name;
    }
    if (storedName.isNotEmpty) return storedName;
    return _fallbackBookName(bookUrl);
  }

  String _fallbackBookName(String bookUrl) {
    var value = bookUrl.trim();
    if (value.startsWith(AppConstants.localScheme)) {
      value = value.replaceFirst(AppConstants.localScheme, '');
    }
    value = value.split(RegExp(r'[?#]')).first;
    try {
      value = Uri.decodeFull(value);
    } catch (_) {}
    final segs = value.split(RegExp(r'[/\\]'));
    var name = segs
        .lastWhere((s) => s.trim().isNotEmpty, orElse: () => bookUrl)
        .trim();
    name = name.replaceFirst(
      RegExp(r'\.(txt|epub)$', caseSensitive: false),
      '',
    );
    return name.isEmpty ? bookUrl : name;
  }

  Future<void> _handleGlobalAction(String action) async {
    final dao = ReadingSessionDao(context.read<AppDatabase>());
    switch (action) {
      case 'clear_time':
        final ok = await _confirmAction(
          title: '清空总阅读时间',
          message: '只会把所有统计里的阅读时长归零，书籍记录和字数统计会保留。',
          actionLabel: '清空时间',
        );
        if (ok) await _runStatsAction(dao.clearAllDuration, '总阅读时间已清空');
        break;
      case 'delete_all':
        final ok = await _confirmAction(
          title: '删除全部阅读记录',
          message: '会清空各书记录、今日/本周和趋势明细，累计总阅读时间和总字数会保留。',
          actionLabel: '全部删除',
        );
        if (ok) await _runStatsAction(dao.deleteAllSessions, '全部阅读记录已删除');
        break;
      case 'purge_hidden':
        final ok = await _confirmAction(
          title: '彻底清理隐藏记录',
          message: '会永久删除已从记录列表中移除的历史统计行，当前可见记录不会受影响。',
          actionLabel: '清理',
        );
        if (ok) await _runStatsAction(dao.purgeHiddenSessions, '隐藏记录已清理');
        break;
    }
  }

  Future<void> _handleBookAction(
    String action,
    Map<String, dynamic> book,
  ) async {
    final bookUrl = book['bookUrl'] as String;
    final bookName = book['bookName'] as String? ?? '这本书';
    final dao = ReadingSessionDao(context.read<AppDatabase>());
    switch (action) {
      case 'clear_book_time':
        final ok = await _confirmAction(
          title: '清空本书时间',
          message: '只会把《$bookName》的阅读时长归零，记录和字数统计会保留。',
          actionLabel: '清空时间',
        );
        if (ok) {
          await _runStatsAction(
            () => dao.clearBookDuration(bookUrl),
            '本书阅读时间已清空',
          );
        }
        break;
      case 'delete_book':
        final ok = await _confirmAction(
          title: '删除本书记录',
          message: '会从各书记录和趋势明细中移除《$bookName》，累计总阅读时间和总字数会保留。',
          actionLabel: '删除记录',
        );
        if (ok) {
          await _runStatsAction(
            () => dao.deleteBookSessions(bookUrl),
            '本书阅读记录已删除',
          );
        }
        break;
    }
  }

  Future<void> _openMoonStatsMenu(
    BuildContext anchorContext, {
    Map<String, dynamic>? book,
  }) async {
    final moon = _moon!;
    final anchorBox = anchorContext.findRenderObject()! as RenderBox;
    final overlayBox =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final anchor = Rect.fromPoints(
      overlayBox.globalToLocal(anchorBox.localToGlobal(Offset.zero)),
      overlayBox.globalToLocal(
        anchorBox.localToGlobal(anchorBox.size.bottomRight(Offset.zero)),
      ),
    );
    final actions = book == null
        ? <(String, String, IconData)>[
            ('clear_time', '清空总阅读时间', AppIcons.statsClearTime),
            ('delete_all', '删除全部记录', AppIcons.delete),
            ('purge_hidden', '彻底清理隐藏记录', AppIcons.statsPurge),
          ]
        : <(String, String, IconData)>[
            ('clear_book_time', '清空本书时间', AppIcons.statsClearTime),
            ('delete_book', '删除本书记录', AppIcons.delete),
          ];
    final menuKey = GlobalKey();
    _activeMoonOverlayKey = menuKey;
    _moonOverlayRadius = 12;
    final selected = await showDialog<String>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (menuContext) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _syncMoonOverlayClip(menuKey),
        );
        return CustomSingleChildLayout(
          delegate: _MoonStatsMenuPosition(anchor),
          child: MoonGlassPanel(
            key: menuKey,
            radius: 12,
            shadow: false,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [moon.statsMenuTop, moon.statsMenuBottom],
            ),
            borderColor: moon.statsPanelBorder,
            borderWidth: 1,
            padding: const EdgeInsets.all(6),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < actions.length; i++)
                    TextButton.icon(
                      autofocus: i == 0,
                      onPressed: () =>
                          Navigator.pop(menuContext, actions[i].$1),
                      icon: Icon(actions[i].$3, size: 16),
                      label: Text(actions[i].$2),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        overlayColor: moon.statsMenuHover,
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        alignment: Alignment.centerLeft,
                        textStyle: Theme.of(
                          menuContext,
                        ).textTheme.labelLarge?.copyWith(fontSize: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    setState(() {
      _activeMoonOverlayKey = null;
      _moonOverlayRects = const [];
    });
    if (selected == null) return;
    if (book == null) {
      await _handleGlobalAction(selected);
    } else {
      await _handleBookAction(selected, book);
    }
  }

  Future<bool> _confirmAction({
    required String title,
    required String message,
    required String actionLabel,
  }) async {
    final moon = _moon;
    if (moon != null) {
      final dialogKey = GlobalKey();
      _activeMoonOverlayKey = dialogKey;
      _moonOverlayRadius = 18;
      final result = await showDialog<bool>(
        context: context,
        barrierColor: Colors.transparent,
        builder: (dialogContext) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _syncMoonOverlayClip(dialogKey),
          );
          return Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 24,
            ),
            constraints: const BoxConstraints(
              maxWidth: MoonStatsLayout.dialogWidth,
            ),
            child: MoonGlassPanel(
              key: dialogKey,
              radius: 18,
              shadow: false,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [moon.statsDialogTop, moon.statsDialogBottom],
              ),
              borderColor: moon.statsDialogBorder,
              borderWidth: 1,
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(dialogContext).textTheme.titleLarge
                        ?.copyWith(fontSize: 20, color: Colors.white),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    style: Theme.of(dialogContext).textTheme.bodyMedium
                        ?.copyWith(color: const Color(0xFFEDF2FF), height: 1.8),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: const Color(0x2993B5FF),
                            side: const BorderSide(color: Color(0x85DCE8FF)),
                          ),
                          child: const Text('取消'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: const Color(0x616E9DF5),
                            side: const BorderSide(color: Color(0xD6DEEDFF)),
                          ),
                          child: Text(actionLabel),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
      if (mounted) {
        setState(() {
          _activeMoonOverlayKey = null;
          _moonOverlayRects = const [];
        });
      }
      return result ?? false;
    }

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _syncMoonOverlayClip(GlobalKey dialogKey) {
    if (!mounted || !identical(_activeMoonOverlayKey, dialogKey)) return;
    final dialogRenderObject = dialogKey.currentContext?.findRenderObject();
    final bodyRenderObject = _moonClipKey.currentContext?.findRenderObject();
    if (dialogRenderObject is! RenderBox || bodyRenderObject is! RenderBox) {
      return;
    }
    final dialogTopLeft = dialogRenderObject.localToGlobal(Offset.zero);
    final dialogBottomRight = dialogRenderObject.localToGlobal(
      dialogRenderObject.size.bottomRight(Offset.zero),
    );
    final localRect = Rect.fromPoints(
      bodyRenderObject.globalToLocal(dialogTopLeft),
      bodyRenderObject.globalToLocal(dialogBottomRight),
    );
    if (_moonOverlayRects.length == 1 &&
        _moonOverlayRects.single == localRect) {
      return;
    }
    setState(() => _moonOverlayRects = [localRect]);
  }

  Future<void> _runStatsAction(
    Future<void> Function() action,
    String message,
  ) async {
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('操作失败，请稍后重试')));
    }
  }

  String _fmtDur(int ms) {
    if (ms <= 0) return '0 分钟';
    if (ms < Duration.millisecondsPerMinute) return '不足1分钟';
    final h = ms ~/ 3600000, m = (ms % 3600000) ~/ 60000;
    return h > 0 ? '$h 小时 $m 分钟' : '$m 分钟';
  }

  String _fmtDurExact(int ms) {
    final duration = Duration(milliseconds: math.max(0, ms));
    final minutes = duration.inMinutes % Duration.minutesPerHour;
    final seconds = (duration.inMilliseconds % 60000 / 1000).toStringAsFixed(3);
    return '${duration.inHours} 小时 $minutes 分钟 $seconds 秒';
  }

  String _fmtWds(int w) {
    if (w <= 0) return '0 字';
    return w >= 10000 ? '${(w / 10000).toStringAsFixed(1)} 万字' : '$w 字';
  }

  @override
  Widget build(BuildContext context) {
    final isPrivateMode = context.select<PrivacyModeProvider, bool>(
      (provider) => provider.isPrivateMode,
    );
    final databaseLabel = isPrivateMode ? '隐私资料库 · 独立统计' : '公共资料库 · 独立统计';
    final moon = _moon;
    if (moon != null) return _buildMoonPage(databaseLabel, moon);
    return Scaffold(
      appBar: AppBar(
        backgroundColor:
            moon != null && MoonSceneScope.needsTextBackingOf(context)
            ? moon.textScrim
            : null,
        foregroundColor: moon?.ink,
        title: _copy(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('阅读统计'),
              Text(
                databaseLabel,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: '统计管理',
            icon: const Icon(Icons.more_vert),
            onSelected: _handleGlobalAction,
            itemBuilder: (context) => appPopupMenuEntries(const [
              PopupMenuItem(
                value: 'clear_time',
                child: ListTile(
                  leading: Icon(Icons.timer_off),
                  title: Text('清空总阅读时间'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'delete_all',
                child: ListTile(
                  leading: Icon(Icons.delete_sweep),
                  title: Text('删除全部记录'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'purge_hidden',
                child: ListTile(
                  leading: Icon(Icons.cleaning_services),
                  title: Text('彻底清理隐藏记录'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ]),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  // 核心指标卡片
                  Row(
                    children: [
                      Expanded(
                        child: _metricCard(
                          '连续阅读',
                          '$_continuousDays 天',
                          Icons.local_fire_department,
                          Colors.red,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _metricCard(
                          '阅读速度',
                          _calcSpeed(),
                          Icons.speed,
                          Colors.teal,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _bigCard(
                    '总阅读时间',
                    _fmtDur(_total['durationMs'] ?? 0),
                    Icons.timer,
                    Colors.blue,
                  ),
                  const SizedBox(height: 8),
                  _bigCard(
                    '总中文字数',
                    _fmtWds(_total['wordsRead'] ?? 0),
                    Icons.chrome_reader_mode,
                    Colors.green,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _smallCard(
                          '今日',
                          _fmtDur(_today['durationMs'] ?? 0),
                          Colors.orange,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _smallCard(
                          '本周',
                          _fmtDur(_weekly['durationMs'] ?? 0),
                          Colors.purple,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _smallCard(
                          '今日字数',
                          _fmtWds(_today['wordsRead'] ?? 0),
                          Colors.orange,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _smallCard(
                          '本周字数',
                          _fmtWds(_weekly['wordsRead'] ?? 0),
                          Colors.purple,
                        ),
                      ),
                    ],
                  ),
                  // 最近 7 天趋势图
                  if (_dailyStats.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _copy(
                      Text(
                        '最近 7 天',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _muted(Colors.grey[700]!),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildTrendChart(),
                  ],
                  // 各书记录
                  if (_perBook.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    _copy(
                      Text(
                        '各书记录',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _muted(Colors.grey[700]!),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._perBook.map(
                      (b) => _card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: moon?.selected ?? Colors.blue[50],
                            child: Icon(
                              Icons.book,
                              color: _accent(Colors.blue[400]!),
                              size: 20,
                            ),
                          ),
                          title: Text(
                            b['bookName'] as String? ?? '未知',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${_fmtDur(b['durationMs'] as int)} · ${_fmtWds(b['wordsRead'] as int)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: _muted(Colors.grey[500]!),
                            ),
                          ),
                          trailing: PopupMenuButton<String>(
                            tooltip: '管理记录',
                            onSelected: (action) =>
                                _handleBookAction(action, b),
                            itemBuilder: (context) =>
                                appPopupMenuEntries(const [
                                  PopupMenuItem(
                                    value: 'clear_book_time',
                                    child: ListTile(
                                      leading: Icon(Icons.timer_off),
                                      title: Text('清空本书时间'),
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete_book',
                                    child: ListTile(
                                      leading: Icon(Icons.delete_outline),
                                      title: Text('删除本书记录'),
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ),
                                ]),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  String _calcSpeed() {
    final totalMs = _total['durationMs'] ?? 0;
    final totalWords = _total['wordsRead'] ?? 0;
    if (totalMs <= 0 || totalWords <= 0) return '--';
    final minutes = totalMs / 60000.0;
    final speed = totalWords / minutes;
    return '${speed.round()} 字/分';
  }

  Widget _buildTrendChart() {
    // 填充最近 7 天数据（缺失的天补 0）
    final now = DateTime.now();
    final dayData = <Map<String, dynamic>>[];
    for (var i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final dateStr =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final existing = _dailyStats
          .where((d) => d['date'] == dateStr)
          .firstOrNull;
      dayData.add({
        'date': dateStr,
        'label': _weekdayLabel(date.weekday),
        'durationMs': existing?['durationMs'] ?? 0,
        'wordsRead': existing?['wordsRead'] ?? 0,
      });
    }

    final maxMs = dayData
        .map((d) => d['durationMs'] as int)
        .reduce((a, b) => a > b ? a : b);
    final maxHeight = maxMs > 0 ? maxMs : 1;

    return _card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            // 柱状图
            SizedBox(
              height: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: dayData.map((d) {
                  final ms = d['durationMs'] as int;
                  final ratio = ms / maxHeight;
                  final isToday =
                      d['date'] ==
                      '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (ms > 0)
                            Text(
                              _fmtDurShort(ms),
                              style: TextStyle(
                                fontSize: 9,
                                color: _muted(Colors.grey[500]!),
                              ),
                            ),
                          const SizedBox(height: 4),
                          Container(
                            height: (ratio * 80).clamp(
                              ms > 0 ? 4.0 : 0.0,
                              80.0,
                            ),
                            decoration: BoxDecoration(
                              color: isToday
                                  ? _accent(Colors.blue[400]!)
                                  : (_moon?.accent.withValues(alpha: .55) ??
                                        Colors.blue[200]),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),
            // 日期标签
            Row(
              children: dayData.map((d) {
                final isToday =
                    d['date'] ==
                    '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
                return Expanded(
                  child: Text(
                    d['label'] as String,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                      color: isToday
                          ? (_moon?.ink ?? Colors.blue[700])
                          : _muted(Colors.grey[500]!),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  String _weekdayLabel(int weekday) {
    const labels = ['一', '二', '三', '四', '五', '六', '日'];
    return '周${labels[weekday - 1]}';
  }

  String _fmtDurShort(int ms) {
    if (ms <= 0) return '';
    final m = ms ~/ 60000;
    if (m < 1) return '<1分';
    if (m >= 60) return '${(m / 60).toStringAsFixed(1)}h';
    return '$m分';
  }

  Widget _metricCard(String label, String value, IconData icon, Color color) =>
      _card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              Icon(icon, size: 28, color: _accent(color)),
              const SizedBox(height: 8),
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: _accent(color),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: _muted(Colors.grey[600]!),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _bigCard(String l, String v, IconData ic, Color c) {
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l,
          style: TextStyle(fontSize: 14, color: _muted(Colors.grey[600]!)),
        ),
        const SizedBox(height: 4),
        Text(
          v,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: _accent(c),
          ),
        ),
      ],
    );
    return _card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: [
            Icon(ic, size: 40, color: _accent(c)),
            const SizedBox(width: 16),
            if (_moon == null) copy else Expanded(child: copy),
          ],
        ),
      ),
    );
  }

  Widget _smallCard(String l, String v, Color c) => _card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Text(
            l,
            style: TextStyle(fontSize: 12, color: _muted(Colors.grey[600]!)),
          ),
          const SizedBox(height: 4),
          Text(
            v,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _accent(c),
            ),
          ),
        ],
      ),
    ),
  );
}
