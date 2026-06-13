import 'dart:async';
import 'dart:collection';

/// 并发速率限制器
/// 支持 concurrentRate 格式: "并发数,间隔毫秒" 例如 "100,200"
class ConcurrentRateLimiter {
  final int maxConcurrent;
  final int intervalMs;

  int _activeCount = 0;
  final Queue<Completer<void>> _waitQueue = Queue<Completer<void>>();
  DateTime _lastRequestTime = DateTime.fromMillisecondsSinceEpoch(0);

  ConcurrentRateLimiter({
    this.maxConcurrent = 5,
    this.intervalMs = 0,
  });

  /// 从 concurrentRate 字符串解析，格式: "并发数,间隔毫秒"
  factory ConcurrentRateLimiter.parse(String? concurrentRate) {
    if (concurrentRate == null || concurrentRate.isEmpty) {
      return ConcurrentRateLimiter(maxConcurrent: 5, intervalMs: 0);
    }

    final parts = concurrentRate.split(',');
    final maxConcurrent = int.tryParse(parts[0].trim()) ?? 5;
    final intervalMs = parts.length > 1 ? (int.tryParse(parts[1].trim()) ?? 0) : 0;

    return ConcurrentRateLimiter(
      maxConcurrent: maxConcurrent.clamp(1, 100),
      intervalMs: intervalMs.clamp(0, 10000),
    );
  }

  /// 获取一个执行许可，执行完成后必须调用 [release]
  Future<void> acquire() async {
    if (_activeCount < maxConcurrent) {
      _activeCount++;
      await _enforceInterval();
      return;
    }

    final completer = Completer<void>();
    _waitQueue.add(completer);
    await completer.future;
    _activeCount++;
    await _enforceInterval();
  }

  /// 释放一个执行许可
  void release() {
    if (_activeCount <= 0) return;
    _activeCount--;
    if (_waitQueue.isNotEmpty) {
      final next = _waitQueue.removeFirst();
      next.complete();
    }
  }

  /// 确保请求间隔
  Future<void> _enforceInterval() async {
    if (intervalMs <= 0) return;

    final now = DateTime.now();
    final elapsed = now.difference(_lastRequestTime).inMilliseconds;
    if (elapsed < intervalMs) {
      await Future.delayed(Duration(milliseconds: intervalMs - elapsed));
    }
    _lastRequestTime = DateTime.now();
  }

  /// 在限速器保护下执行任务
  Future<T> run<T>(Future<T> Function() task) async {
    await acquire();
    try {
      return await task();
    } finally {
      release();
    }
  }

  int get activeCount => _activeCount;
  int get waitingCount => _waitQueue.length;
}
