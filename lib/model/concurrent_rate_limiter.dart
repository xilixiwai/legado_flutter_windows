import 'dart:async';
import 'dart:collection';

/// 通用并发限制器：限制同时执行的任务数，并可要求任务之间保持最小间隔。
///
/// 目前用于搜索时限制同时请求的书源数量。
///
/// 注意：这里跟书源的 `concurrentRate` 字段没有关系。书源声明的限流由
/// [SourceRateLimiter] 处理，它按书源分组、格式与上游一致。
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
