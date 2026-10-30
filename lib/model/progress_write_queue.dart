import '../utils/logger.dart';
import '../utils/close_diagnostics.dart';

/// 阅读进度写库任务的串行队列。
///
/// 所有通过"退出保存"路径（dispose / 关窗 / 返回书架）发起的进度写入都经
/// [enqueue] 排队，保证数据库写入顺序与调用顺序一致；窗口关闭流程通过
/// [flush] 等待队列排空，避免进程先于最后一次写入退出。
///
/// 队列内的任务失败只记日志、不中断后续任务——进度保存失败不应阻塞
/// 其他书籍的进度或关闭流程。
class ProgressWriteQueue {
  ProgressWriteQueue._();

  static Future<void> _tail = Future.value();
  static int _pendingCount = 0;

  /// 当前排队中的任务数（含正在执行的一个），供测试与诊断使用。
  static int get pendingCount => _pendingCount;

  /// 把一个写库任务追加到串行链上。任务在微任务中启动，调用方无需等待。
  static void enqueue(Future<void> Function() task) {
    final span = CloseDiagnostics.start(
      'progress_queue_item',
      fields: {'pendingBefore': _pendingCount},
    );
    _pendingCount++;
    _tail = _tail
        .then((_) => task())
        .catchError((Object e) {
          span.finish(
            result: 'failed',
            fields: {'errorType': e.runtimeType.toString()},
          );
          LogHelper.warning('[ProgressQueue] 进度写入任务失败', error: e);
        })
        .whenComplete(() {
          _pendingCount--;
          span.finish(
            fields: {
              'pendingAfter': _pendingCount,
              'innerResult': 'see_progress_sql',
            },
          );
        });
  }

  /// 等待队列排空：循环等待到「等待期间没有新任务入队」为止。
  ///
  /// 排空期间新入队的任务（如关闭瞬间发生的最后一次翻页保存）也会被
  /// 等到，避免 flush 捕获的链尾之后新追加的写入被进程退出截断。
  /// 关闭流程的调用点自带超时上限，最坏情况只延迟关闭、不会无限等待。
  static Future<void> flush() async {
    while (true) {
      final tail = _tail;
      await tail;
      if (_pendingCount == 0) return;
      // 等待期间又有任务入队：继续排空（新任务已在 _tail 上）。
    }
  }

  /// 仅供测试重置队列状态。
  static void resetForTesting() {
    _tail = Future.value();
    _pendingCount = 0;
  }
}
