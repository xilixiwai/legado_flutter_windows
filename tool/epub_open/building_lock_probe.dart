// 锁定 .building 的截断重开验证（tool-only）：
// 场景模拟被 kill 的 worker 留下未关闭 IOSink 的 .building 文件，
// 下一次构建能否用 FileMode.write 截断打开并正常写入。
// ignore_for_file: avoid_print
import 'dart:io';

Future<void> main() async {
  final dir = await Directory.systemTemp.createTemp('legado_building_probe');
  final target = File('${dir.path}${Platform.pathSeparator}cache.txt.building');

  // “死掉的 worker”：打开 sink 写入前缀，故意不 close、不 flush 全部。
  final dead = target.openWrite(mode: FileMode.write);
  dead.add('stale-prefix-from-dead-worker'.codeUnits);
  await dead.flush();

  // 模拟下一次构建：截断打开（FileMode.write）。
  var reopened = false;
  String? content;
  try {
    final next = target.openWrite(mode: FileMode.write);
    next.add('fresh-build-content'.codeUnits);
    await next.flush();
    await next.close();
    reopened = true;
    content = await target.readAsString();
  } catch (e) {
    print('reopen error: $e');
  }
  print('truncate_reopen_on_locked_building=$reopened');
  print('content_after_reopen=$content');

  // 收尾：dead sink 无法正常关闭（模拟句柄残留），删除目录应失败。
  var dirDeleted = false;
  try {
    await dir.delete(recursive: true);
    dirDeleted = true;
  } catch (_) {
    dirDeleted = false;
  }
  print('residual_handle_locks_file=${!dirDeleted}');
  exit(0); // 不让收尾异常影响退出码
}
