import 'dart:typed_data';

import 'package:archive/archive.dart';

/// 只释放条目已解压缓存、不落任何数据的丢弃输出。
class _DiscardOutputStream extends OutputStream {
  _DiscardOutputStream() : super(byteOrder: ByteOrder.littleEndian);

  @override
  int get length => 0;
  @override
  void clear() {}
  @override
  void flush() {}
  @override
  void writeByte(int value) {}
  @override
  void writeBytes(List<int> bytes, {int? length}) {}
  @override
  void writeStream(InputStream stream) {}
  @override
  Uint8List subset(int start, [int? end]) => Uint8List(0);
}

/// 释放单个 ZIP 条目的已解压缓存（`_content`），保留原始压缩流。
///
/// 必须用它而不是 [ArchiveFile.clear]：clear 会同时置空原始压缩流
/// （`_rawContent`），条目永久不可读；而 staged 淘汰重转、finishBuild
/// 全量重抽图片、跨章 range 重读都要重读条目。本函数走
/// `writeContent(freeMemory: true)`，只释放解压缓存——流式 ZIP 下条目
/// 从文件窗口按需重解压，释放后重读字节一致（已用真实剑来样本实证，
/// 见 build/task-tmp/zip-probe-20261114/PROBE.md）。
///
/// 仅在 `readBytes()` 之后调用：条目未读时 writeContent 会先做一次
/// 无谓解压。目录条目与已 clear 的条目直接跳过。
void releaseEpubEntryCache(ArchiveFile entry) {
  if (entry.rawContent == null) return;
  entry.writeContent(_DiscardOutputStream(), freeMemory: true);
}
