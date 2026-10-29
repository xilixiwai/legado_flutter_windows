import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/progress_write_queue.dart';

void main() {
  setUp(() {
    ProgressWriteQueue.resetForTesting();
  });

  group('ProgressWriteQueue', () {
    test('任务按入队顺序串行执行', () async {
      final order = <int>[];
      for (var i = 0; i < 5; i++) {
        final n = i;
        ProgressWriteQueue.enqueue(() async {
          // 人为制造乱序完成风险：越早入队的越慢
          await Future<void>.delayed(Duration(milliseconds: 50 - n * 10));
          order.add(n);
        });
      }

      await ProgressWriteQueue.flush();
      expect(order, [0, 1, 2, 3, 4]);
    });

    test('flush 等待全部已入队任务完成', () async {
      var completed = 0;
      for (var i = 0; i < 3; i++) {
        ProgressWriteQueue.enqueue(() async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          completed++;
        });
      }
      expect(completed, 0);

      await ProgressWriteQueue.flush();
      expect(completed, 3);
      expect(ProgressWriteQueue.pendingCount, 0);
    });

    test('单个任务失败不中断后续任务', () async {
      final executed = <int>[];
      ProgressWriteQueue.enqueue(() async {
        throw StateError('写入失败');
      });
      ProgressWriteQueue.enqueue(() async {
        executed.add(2);
      });

      await ProgressWriteQueue.flush();
      expect(executed, [2]);
    });

    test('无任务时 flush 立即完成', () async {
      await ProgressWriteQueue.flush();
      expect(ProgressWriteQueue.pendingCount, 0);
    });

    test('flush 等待期间新入队的任务也被排空（退出竞态防护）', () async {
      // 模拟「关闭流程进行中仍有组件提交进度写入」：首个任务执行中途
      // 又 enqueue 新任务。flush 必须排空到队列真正为空，而不是只等
      // 调用瞬间的尾部快照——否则新任务会在退出后丢失。
      final executed = <int>[];
      ProgressWriteQueue.enqueue(() async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        executed.add(1);
        ProgressWriteQueue.enqueue(() async {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          executed.add(2);
        });
      });

      await ProgressWriteQueue.flush();
      expect(executed, [1, 2],
          reason: 'flush 返回时等待期间入队的任务必须已完成');
      expect(ProgressWriteQueue.pendingCount, 0);
    });
  });
}
