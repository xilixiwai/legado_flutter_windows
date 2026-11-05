import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;
  late String filePath;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('legado_temp_progress');
    filePath = p.join(tempDir.path, 'temp_progress.json');
    TempProgressManager.pathOverrideForTesting = filePath;
    TempProgressManager().resetForTesting();
  });

  tearDown(() async {
    TempProgressManager().resetForTesting();
    TempProgressManager.pathOverrideForTesting = null;
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('TempProgressManager 落盘', () {
    test('保存后立即落盘，重启（重置）后可恢复', () async {
      await TempProgressManager().saveProgress('https://book/1', 5, 120, '第5章');
      await TempProgressManager().persistNow();

      expect(File(filePath).existsSync(), isTrue);
      expect(File(filePath).readAsStringSync(), contains('https://book/1'));

      // 模拟进程重启：清空内存重新加载
      TempProgressManager().resetForTesting();
      await TempProgressManager().ensureLoaded();

      expect(TempProgressManager().getChapterIndex('https://book/1'), 5);
      expect(TempProgressManager().getChapterPos('https://book/1'), 120);
    });

    test('clear 后落盘文件不再包含该书记录', () async {
      await TempProgressManager().saveProgress('https://book/1', 1, 0);
      await TempProgressManager().saveProgress('https://book/2', 2, 0);
      await TempProgressManager().persistNow();

      await TempProgressManager().clear('https://book/1');
      await TempProgressManager().persistNow();

      TempProgressManager().resetForTesting();
      await TempProgressManager().ensureLoaded();

      expect(TempProgressManager().hasProgress('https://book/1'), isFalse);
      expect(TempProgressManager().hasProgress('https://book/2'), isTrue);
    });

    test('全部清空后落盘会删除文件', () async {
      await TempProgressManager().saveProgress('https://book/1', 1, 0);
      await TempProgressManager().persistNow();
      expect(File(filePath).existsSync(), isTrue);

      await TempProgressManager().clear('https://book/1');
      await TempProgressManager().persistNow();

      expect(File(filePath).existsSync(), isFalse);
    });

    test('损坏文件加载失败并保留原文件，修复后可重试', () async {
      File(filePath).writeAsStringSync('{not valid json');
      await expectLater(
        TempProgressManager().ensureLoaded(),
        throwsFormatException,
      );

      expect(TempProgressManager().hasProgress('anything'), isFalse);
      await TempProgressManager().persistNow();
      expect(File(filePath).readAsStringSync(), '{not valid json');
      // 恢复有效文件后可以重试，不能自动覆盖读取失败的原文件。
      File(filePath).writeAsStringSync('{}');
      await TempProgressManager().saveProgress('https://book/1', 3, 1);
      await TempProgressManager().persistNow();
      TempProgressManager().resetForTesting();
      await TempProgressManager().ensureLoaded();
      expect(TempProgressManager().getChapterIndex('https://book/1'), 3);
    });

    test('防抖窗口内的多次保存合并为一次落盘', () async {
      await TempProgressManager().saveProgress('https://book/1', 1, 0);
      await TempProgressManager().saveProgress('https://book/1', 2, 0);
      await TempProgressManager().saveProgress('https://book/1', 3, 0);
      await TempProgressManager().persistNow();

      TempProgressManager().resetForTesting();
      await TempProgressManager().ensureLoaded();
      // 最终状态为最后一次保存
      expect(TempProgressManager().getChapterIndex('https://book/1'), 3);
    });
  });
}
