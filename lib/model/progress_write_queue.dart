import '../utils/logger.dart';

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
    _pendingCount++;
    _tail = _tail
        .then((_) => task())
        .catchError((Object e) {
          LogHelper.warning('[ProgressQueue] 进度写入任务失败', error: e);
        })
        .whenComplete(() {
          _pendingCount--;
        });
  }

  /// 等待队列中已排入的任务全部完成。之后入队的任务不在此列——
  /// 关闭流程里 UI 已停止产生新写入，排空当前链即可。
  static Future<void> flush() => _tail;

  /// 仅供测试重置队列状态。
  static void resetForTesting() {
    _tail = Future.value();
    _pendingCount = 0;
  }
}
