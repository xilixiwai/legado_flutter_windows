import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../data/database/app_database.dart';
import '../../data/dao/reading_session_dao.dart';
import 'package:drift/drift.dart' hide Column;

class ReadingStatsPage extends StatefulWidget {
  const ReadingStatsPage({super.key});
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
      final dao = ReadingSessionDao(db);
      _total = await dao.getTotalStats();
      _today = await dao.getTodayStats();
      _weekly = await dao.getWeeklyStats();
      _perBook = await dao.getStatsPerBook();
      _dailyStats = await dao.getDailyStats(7);
      _continuousDays = await dao.getContinuousDays();

      // 查询每本书的书名
      for (final book in _perBook) {
        final rows = await db.customSelect(
          'SELECT name FROM books WHERE book_url = ?',
          variables: [Variable.withString(book['bookUrl'] as String)],
        ).get();
        if (rows.isNotEmpty) {
          book['bookName'] = rows.first.read<String>('name');
        } else {
          final segs = (book['bookUrl'] as String).split(RegExp(r'[/\\]'));
          book['bookName'] = segs.lastWhere((s) => s.isNotEmpty, orElse: () => book['bookUrl'] as String);
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  String _fmtDur(int ms) {
    if (ms <= 0) return '0 分钟';
    final h = ms ~/ 3600000, m = (ms % 3600000) ~/ 60000;
    return h > 0 ? '$h 小时 $m 分钟' : '$m 分钟';
  }

  String _fmtWds(int w) {
    if (w <= 0) return '0 字';
    return w >= 10000 ? '${(w / 10000).toStringAsFixed(1)} 万字' : '$w 字';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('阅读统计'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  // 核心指标卡片
                  Row(children: [
                    Expanded(child: _metricCard('连续阅读', '$_continuousDays 天', Icons.local_fire_department, Colors.red)),
                    const SizedBox(width: 12),
                    Expanded(child: _metricCard('阅读速度', _calcSpeed(), Icons.speed, Colors.teal)),
                  ]),
                  const SizedBox(height: 12),
                  _bigCard('总阅读时间', _fmtDur(_total['durationMs'] ?? 0), Icons.timer, Colors.blue),
                  const SizedBox(height: 8),
                  _bigCard('总中文字数', _fmtWds(_total['wordsRead'] ?? 0), Icons.chrome_reader_mode, Colors.green),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _smallCard('今日', _fmtDur(_today['durationMs'] ?? 0), Colors.orange)),
                    const SizedBox(width: 12),
                    Expanded(child: _smallCard('本周', _fmtDur(_weekly['durationMs'] ?? 0), Colors.purple)),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: _smallCard('今日字数', _fmtWds(_today['wordsRead'] ?? 0), Colors.orange)),
                    const SizedBox(width: 12),
                    Expanded(child: _smallCard('本周字数', _fmtWds(_weekly['wordsRead'] ?? 0), Colors.purple)),
                  ]),
                  // 最近 7 天趋势图
                  if (_dailyStats.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Text('最近 7 天', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey[700])),
                    const SizedBox(height: 12),
                    _buildTrendChart(),
                  ],
                  // 各书记录
                  if (_perBook.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Text('各书记录', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey[700])),
                    const SizedBox(height: 8),
                    ..._perBook.map((b) => Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.blue[50],
                          child: Icon(Icons.book, color: Colors.blue[400], size: 20),
                        ),
                        title: Text(b['bookName'] as String? ?? '未知', maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          '${_fmtDur(b['durationMs'] as int)} · ${_fmtWds(b['wordsRead'] as int)}',
                          style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                        ),
                      ),
                    )),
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
      final dateStr = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final existing = _dailyStats.where((d) => d['date'] == dateStr).firstOrNull;
      dayData.add({
        'date': dateStr,
        'label': _weekdayLabel(date.weekday),
        'durationMs': existing?['durationMs'] ?? 0,
        'wordsRead': existing?['wordsRead'] ?? 0,
      });
    }

    final maxMs = dayData.map((d) => d['durationMs'] as int).reduce((a, b) => a > b ? a : b);
    final maxHeight = maxMs > 0 ? maxMs : 1;

    return Card(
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
                  final isToday = d['date'] == '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (ms > 0)
                            Text(
                              _fmtDurShort(ms),
                              style: TextStyle(fontSize: 9, color: Colors.grey[500]),
                            ),
                          const SizedBox(height: 4),
                          Container(
                            height: (ratio * 80).clamp(ms > 0 ? 4.0 : 0.0, 80.0),
                            decoration: BoxDecoration(
                              color: isToday ? Colors.blue[400] : Colors.blue[200],
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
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
                final isToday = d['date'] == '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
                return Expanded(
                  child: Text(
                    d['label'] as String,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                      color: isToday ? Colors.blue[700] : Colors.grey[500],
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
    return '${m}分';
  }

  Widget _metricCard(String label, String value, IconData icon, Color color) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          Icon(icon, size: 28, color: color),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
        ],
      ),
    ),
  );

  Widget _bigCard(String l, String v, IconData ic, Color c) => Card(child: Padding(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Row(children: [
      Icon(ic, size: 40, color: c),
      const SizedBox(width: 16),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l, style: TextStyle(fontSize: 14, color: Colors.grey[600])),
        const SizedBox(height: 4),
        Text(v, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: c)),
      ]),
    ]),
  ));

  Widget _smallCard(String l, String v, Color c) => Card(child: Padding(
    padding: const EdgeInsets.all(12),
    child: Column(children: [
      Text(l, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
      const SizedBox(height: 4),
      Text(v, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: c)),
    ]),
  ));
}
