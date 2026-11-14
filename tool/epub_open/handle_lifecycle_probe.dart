// 句柄生命周期决定性验证（tool-only）：
// isolate 退出（正常返回 / 被 kill）后，其打开的 InputFileStream 文件句柄
// 是否被 OS 释放 —— 以 Windows 上"删除源文件是否成功"为判据。
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:isolate';
import 'package:archive/archive.dart';

Future<void> main() async {
  final dir = await Directory.systemTemp.createTemp('legado_handle_probe');
  final file = File(
    '${dir.path}${Platform.pathSeparator}sample.epub',
  );
  await file.writeAsBytes(List<int>.generate(4096, (i) => i & 0xFF));

  // 场景 A：isolate 打开流后正常返回（自然退出）。
  final exitA = ReceivePort();
  await Isolate.spawn(
    (path) {
      final input = InputFileStream(path, bufferSize: 1 << 16);
      ZipDecoder().decodeStream(input);
      // 故意不 close，直接返回。
    },
    file.path,
    onExit: exitA.sendPort,
  );
  await exitA.first;
  var a = false;
  try {
    await file.delete();
    a = true;
  } catch (e) {
    print('scenarioA delete error: $e');
  }
  print('scenarioA_exit_then_delete=$a');

  // 场景 B：isolate 打开流后被 kill(immediate)。
  final fileB = File('${dir.path}${Platform.pathSeparator}b.epub');
  await fileB.writeAsBytes(List<int>.generate(4096, (i) => i & 0xFF));
  final exitB = ReceivePort();
  final isoB = await Isolate.spawn(
    (path) async {
      final input = InputFileStream(path, bufferSize: 1 << 16);
      ZipDecoder().decodeStream(input);
      // 模拟构建中长驻：持流空转。
      await Future<void>.delayed(const Duration(seconds: 60));
    },
    fileB.path,
    onExit: exitB.sendPort,
  );
  await Future<void>.delayed(const Duration(milliseconds: 200));
  isoB.kill(priority: Isolate.immediate);
  await exitB.first;
  var b = false;
  try {
    await fileB.delete();
    b = true;
  } catch (e) {
    print('scenarioB delete error: $e');
  }
  print('scenarioB_kill_then_delete=$b');

  await dir.delete(recursive: true);
  print('verdict: normalExit=$a killExit=$b');
}
