import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/dao/reading_session_dao.dart';
import '../../data/database/app_database.dart';
import '../../utils/logger.dart';

/// 阅读页的会话追踪：累计「读了多久」和「读了多少字」，定期落库。
///
/// 从 read_page.dart 抽出来的第一簇状态。抽出的前提是这簇状态对页面状态
/// 只有一处依赖——原来的 _countPageWords 直接去读 _pages[_currentPageIndex]。
/// 这里把依赖方向反过来：页面翻页后把当页文本推给会话（[addPageText]），
/// 会话不认识页面。所以这个类不依赖 Widget，可以直接测。
///
/// 落库语义是「增量」：每次 [save] 插一行，写的是距上次保存的时长与字数，
/// 不是会话总量。统计侧用 SUM 聚合，所以行数不等于会话数——读 90 秒本来就
/// 会产生 3 行加退出时补的 1 行。
class ReadingSessionController {
  ReadingSessionController({int Function()? elapsedMilliseconds})
    : _clock = elapsedMilliseconds ?? _monotonicClock();

  final int Function() _clock;
  final List<_SessionBuffer> _buffers = [];
  final Set<Future<void>> _inFlight = {};
  _SessionBuffer? _current;
  Timer? _timer;
  bool _foreground = true;
  bool _ttsPlaying = false;

  /// 少于这个时长的片段不落库，避免快速翻页刷出一堆空记录。
  static const _minSaveDuration = Duration(seconds: 1);
  static const _saveInterval = Duration(seconds: 30);

  bool get isActive => _current?.active ?? false;

  /// 距上次落库累计的字数，只给测试看。
  @visibleForTesting
  int get pendingWords => _buffers.fold(0, (sum, state) => sum + state.words);

  static int Function() _monotonicClock() {
    final stopwatch = Stopwatch()..start();
    return () => stopwatch.elapsedMilliseconds;
  }

  bool get _shouldTime => _foreground || _ttsPlaying;

  /// 前台视觉阅读和活跃朗读共用计时；暂停／准备朗读不算活跃朗读。
  void setActivity({required bool foreground, required bool ttsPlaying}) {
    final state = _current;
    if (state != null && state.active) _captureElapsed(state);
    _foreground = foreground;
    _ttsPlaying = ttsPlaying;
    if (state != null && state.active) {
      state.since = _shouldTime ? _clock() : null;
    }
  }

  void _captureElapsed(_SessionBuffer state) {
    final now = _clock();
    final since = state.since;
    if (since != null) {
      state.durationMs += (now - since).clamp(0, 1 << 62);
      state.since = now;
    }
  }

  /// 开始追踪。重复调用会被忽略——加载章节时每次都会调它，
  /// 而重入会把上次保存以来累计的时长和字数清零，等于静默丢数据。
  void start({
    required AppDatabase db,
    required String bookUrl,
    String? bookName,
  }) {
    if (isActive) return;
    final state = _SessionBuffer(db, bookUrl, bookName);
    state.since = _shouldTime ? _clock() : null;
    _current = state;
    _buffers.add(state);
    _timer = Timer.periodic(_saveInterval, (_) => unawaited(save()));
  }

  /// 以章节内 UTF-16 正文范围去重，页码和排版变化不改变已读内容身份。
  /// 调用方传真实显示文本；自动缩进、图片等排版占位不作为正文传入。
  void addPageText(
    String text, {
    required Object chapterKey,
    required int startOffset,
  }) {
    final state = _current;
    if (state == null || !state.active || !_shouldTime || text.isEmpty) return;
    final end = startOffset + text.length;
    final ranges = state.readRanges.putIfAbsent(chapterKey, () => []);
    var cursor = startOffset;
    for (final range in ranges) {
      if (range.$2 <= cursor) continue;
      if (range.$1 >= end) break;
      if (cursor < range.$1) {
        state.words += countChineseChars(
          text.substring(cursor - startOffset, range.$1 - startOffset),
        );
      }
      cursor = range.$2 > cursor ? range.$2 : cursor;
      if (cursor >= end) break;
    }
    if (cursor < end) {
      state.words += countChineseChars(text.substring(cursor - startOffset));
    }
    var mergedStart = startOffset;
    var mergedEnd = end;
    final merged = <(int, int)>[];
    var inserted = false;
    for (final range in ranges) {
      if (range.$2 < mergedStart) {
        merged.add(range);
      } else if (range.$1 > mergedEnd) {
        if (!inserted) {
          merged.add((mergedStart, mergedEnd));
          inserted = true;
        }
        merged.add(range);
      } else {
        if (range.$1 < mergedStart) mergedStart = range.$1;
        if (range.$2 > mergedEnd) mergedEnd = range.$2;
      }
    }
    if (!inserted) merged.add((mergedStart, mergedEnd));
    state.readRanges[chapterKey] = merged;
  }

  /// 同步预留、立即进入 DAO 队列，成功后才扣减缓冲。
  /// 在途写入不阻止新增量排队，也不会让重复 save 提交同一增量。
  Future<void> save({bool force = false}) {
    final state = _current;
    if (state != null && state.active) _captureElapsed(state);
    return Future.wait([
      for (final buffer in List.of(_buffers)) _submit(buffer, force: force),
    ]);
  }

  Future<void> _submit(_SessionBuffer state, {required bool force}) {
    final duration = state.durationMs - state.reservedDurationMs;
    final words = state.words - state.reservedWords;
    if (duration == 0 && words == 0) return Future.value();
    if (!force && duration < _minSaveDuration.inMilliseconds) {
      return Future.value();
    }
    return _writeIncrement(state, duration: duration, words: words);
  }

  Future<void> _writeIncrement(
    _SessionBuffer state, {
    required int duration,
    required int words,
    bool retryOnEnd = true,
  }) {
    state.reservedDurationMs += duration;
    state.reservedWords += words;
    late final Future<void> write;
    write = ReadingSessionDao(state.db)
        .insertSession(
          bookUrl: state.bookUrl,
          bookName: state.bookName,
          durationMs: duration,
          wordsRead: words,
        )
        .then<void>(
          (_) {
            state.durationMs -= duration;
            state.words -= words;
            state.reservedDurationMs -= duration;
            state.reservedWords -= words;
            if (!state.active && state.durationMs == 0 && state.words == 0) {
              _buffers.remove(state);
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            state.reservedDurationMs -= duration;
            state.reservedWords -= words;
            LogHelper.warning(
              '[ReadingSession] 统计写入失败，保留待写增量',
              error: error,
              stackTrace: stackTrace,
            );
            // 每个失败段退出时最多重试一次，保留各自在途增量的身份。
            if (!state.active && retryOnEnd) {
              return _writeIncrement(
                state,
                duration: duration,
                words: words,
                retryOnEnd: false,
              );
            }
          },
        )
        .whenComplete(() => _inFlight.remove(write));
    _inFlight.add(write);
    return write;
  }

  /// 结束追踪，补最后一段。阅读页 dispose 时调用。
  Future<void> end() {
    final state = _current;
    if (state != null && state.active) {
      _captureElapsed(state);
      state.active = false;
      state.since = null;
    }
    _timer?.cancel();
    _timer = null;
    final saving = save(force: true);
    return Future.wait([saving, ..._inFlight]);
  }

  /// 统计中日韩汉字与全角标点，跳过空白和拉丁字母，
  /// 让「读了多少字」贴近中文读者的直觉。
  static int countChineseChars(String text) {
    if (text.isEmpty) return 0;
    int c = 0;
    for (final r in text.runes) {
      if ((r >= 0x4E00 && r <= 0x9FFF) ||
          (r >= 0x3400 && r <= 0x4DBF) ||
          (r >= 0x3000 && r <= 0x303F) ||
          (r >= 0xFF00 && r <= 0xFFEF)) {
        c++;
      }
    }
    return c;
  }
}

class _SessionBuffer {
  _SessionBuffer(this.db, this.bookUrl, this.bookName);

  final AppDatabase db;
  final String bookUrl;
  final String? bookName;
  final Map<Object, List<(int, int)>> readRanges = {};
  bool active = true;
  int? since;
  int words = 0;
  int durationMs = 0;
  int reservedWords = 0;
  int reservedDurationMs = 0;
}
