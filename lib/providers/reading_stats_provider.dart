import 'package:flutter/foundation.dart';
import '../data/database/app_database.dart';
import '../data/dao/reading_session_dao.dart';
import '../utils/logger.dart';

class ReadingStats {
  final int totalReadingTime;
  final int totalWords;
  final int todayReadingTime;
  final int todayWords;
  final int weeklyReadingTime;
  final int weeklyWords;
  final int totalBooks;

  const ReadingStats({
    this.totalReadingTime = 0,
    this.totalWords = 0,
    this.todayReadingTime = 0,
    this.todayWords = 0,
    this.weeklyReadingTime = 0,
    this.weeklyWords = 0,
    this.totalBooks = 0,
  });
}

class ReadingStatsProvider extends ChangeNotifier {
  final AppDatabase _database;
  late final ReadingSessionDao _dao;
  ReadingStats _stats = const ReadingStats();
  bool _isLoading = false;

  ReadingStatsProvider(this._database) { _dao = ReadingSessionDao(_database); }

  ReadingStats get stats => _stats;
  bool get isLoading => _isLoading;

  Future<void> loadStats() async {
    _isLoading = true;
    notifyListeners();
    try {
      final total = await _dao.getTotalStats();
      final today = await _dao.getTodayStats();
      final weekly = await _dao.getWeeklyStats();
      final perBook = await _dao.getStatsPerBook();
      _stats = ReadingStats(
        totalReadingTime: total['durationMs'] ?? 0,
        totalWords: total['wordsRead'] ?? 0,
        todayReadingTime: today['durationMs'] ?? 0,
        todayWords: today['wordsRead'] ?? 0,
        weeklyReadingTime: weekly['durationMs'] ?? 0,
        weeklyWords: weekly['wordsRead'] ?? 0,
        totalBooks: perBook.length,
      );
    } catch (e) {
      LogHelper.error('加载阅读统计失败', error: e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
