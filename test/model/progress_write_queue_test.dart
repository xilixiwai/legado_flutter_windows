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
  });
}
