import 'dart:async';

/// 按书源限制请求速率，对应上游 `ConcurrentRateLimiter`。
///
/// 书源的 `concurrentRate` 字段由书源作者声明，用来避免把站点请求得太频繁
/// 而被封。支持上游的两种写法：
///
/// - 纯数字，例如 `"1000"`：同一时刻只允许 1 个请求，且两次请求的开始时间
///   至少相隔 1000 毫秒。
/// - `次数/毫秒`，例如 `"100/1000"`：每 1000 毫秒的窗口内最多 100 次请求，
///   窗口内不限并发。
///
/// 空值、null 或 `"0"` 表示不限流。
///
/// 状态按书源 key 存在静态表里。限流必须跨请求共享状态才有意义——每个请求
/// 各自新建一份的话永远不会互相等待。
class SourceRateLimiter {
  /// 书源 key（用书源地址），null 表示不限流。
  final String? sourceKey;

  /// 书源声明的 `concurrentRate` 原文。
  final String? concurrentRate;

  static final Map<String, _RateRecord> _records = {};

  const SourceRateLimiter({this.sourceKey, this.concurrentRate});

  /// 在限流保护下执行 [task]。
  Future<T> withLimit<T>(Future<T> Function() task) async {
    final record = await _acquire();
    try {
      return await task();
    } finally {
      _release(record);
    }
  }

  /// 取得配额，必要时等待。返回 null 表示未启用限流。
  Future<_RateRecord?> _acquire() async {
    final spec = _RateSpec.parse(concurrentRate);
    final key = sourceKey;
    if (spec == null || key == null || key.isEmpty) return null;

    while (true) {
      final waitMs = _tryAcquire(key, spec);
      if (waitMs <= 0) return _records[key];
      await Future<void>.delayed(Duration(milliseconds: waitMs));
    }
  }

  /// 尝试取得配额，返回还需等待的毫秒数（0 表示放行）。
  int _tryAcquire(String key, _RateSpec spec) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final record = _records[key];
    if (record == null) {
      _records[key] = _RateRecord(
        isConcurrent: spec.isConcurrent,
        time: now,
        frequency: 1,
      );
      return 0;
    }

    if (!spec.isConcurrent) {
      // 间隔控制：同一时刻只允许 1 个请求。
      if (record.frequency > 0) return spec.intervalMs;
      final nextTime = record.time + spec.intervalMs;
      if (now >= nextTime) {
        record.time = now;
        record.frequency = 1;
        return 0;
      }
      return nextTime - now;
    }

    // 窗口计数：窗口内最多 spec.count 次。
    final nextTime = record.time + spec.intervalMs;
    if (now >= nextTime) {
      record.time = now;
      record.frequency = 1;
      return 0;
    }
    if (record.frequency > spec.count) return nextTime - now;
    record.frequency += 1;
    return 0;
  }

  /// 释放配额。只有间隔控制模式需要回收计数，窗口计数模式按时间窗自然过期。
  void _release(_RateRecord? record) {
    if (record == null || record.isConcurrent) return;
    if (record.frequency > 0) record.frequency -= 1;
  }

  /// 清空全部限流状态，仅供测试使用。
  static void resetForTest() => _records.clear();
}

/// 解析后的限流参数。
class _RateSpec {
  final bool isConcurrent;
  final int count;
  final int intervalMs;

  const _RateSpec({
    required this.isConcurrent,
    required this.count,
    required this.intervalMs,
  });

  /// 解析 `concurrentRate`，无效或表示不限流时返回 null。
  static _RateSpec? parse(String? raw) {
    final value = raw?.trim();
    if (value == null || value.isEmpty || value == '0') return null;

    final slash = value.indexOf('/');
    if (slash > 0) {
      final count = int.tryParse(value.substring(0, slash).trim());
      final interval = int.tryParse(value.substring(slash + 1).trim());
      if (count == null || interval == null || interval <= 0) return null;
      return _RateSpec(
        isConcurrent: true,
        count: count,
        intervalMs: interval,
      );
    }

    final interval = int.tryParse(value);
    if (interval == null || interval <= 0) return null;
    return _RateSpec(isConcurrent: false, count: 1, intervalMs: interval);
  }
}

/// 单个书源的限流记录，对应上游 `ConcurrentRecord`。
class _RateRecord {
  final bool isConcurrent;
  int time;
  int frequency;

  _RateRecord({
    required this.isConcurrent,
    required this.time,
    required this.frequency,
  });
}
