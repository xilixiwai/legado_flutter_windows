// ZIP 惰性解压真实验证探针（tool-only，不进产品代码）。
//
// 在真实《剑来》EPUB 上实证 archive 4.2.0 流式路径的四个事实，为
// _openPackage 从 decodeBytes 切换到 decodeStream 提供依据：
//   1. decodeBytes 路径整个压缩文件常驻内存；decodeStream 打开后只剩中央
//      目录与条目视图（惰性子视图共享同一 FileBuffer，逐条目按需解压）。
//   2. writeContent(discard, freeMemory: true) 只释放条目的已解压缓存
//      （_content），保留原始压缩流（_rawContent = ZipFile 文件子视图），
//      释放后重读字节一致 —— 条目可反复重读，这是替代 clear() 的关键。
//      clear() 会同时置空 _rawContent，readBytes 返回 null（永久逐出）。
//      释放生效的内存证据：释放后把全部条目再读一遍，RSS 不应再明显增长
//      （新缓存复用了被释放的堆）；对照不释放时同样重读 RSS 增长量。
//   3. 损坏条目（压缩数据破坏、中央目录完好）：decodeStream 成功、读取该
//      条目抛异常、其余条目仍可读且字节一致。
//   4. Windows 句柄实证：InputFileStream.close() 之前源文件不可改名，
//      close 之后可改名 —— 证明关闭路径真实释放句柄。
//
// 用法（三步依次执行，dump-dir 相同）：
//   dart run tool/epub_open/zip_lazy_probe.dart eager --epub <path> --dump-dir <dir>
//   dart run tool/epub_open/zip_lazy_probe.dart lazy  --epub <path> --dump-dir <dir>
//   dart run tool/epub_open/zip_lazy_probe.dart exceptions --epub <path> --dump-dir <dir>
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

const sampleCount = 10;

bool _bytesEqual(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// 只释放条目的已解压缓存、保留原始压缩流的丢弃输出。
/// （与后续产品内实现完全同一模式，先在探针里实证语义。）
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

void releaseEntryCache(ArchiveFile entry) {
  if (entry.rawContent == null) return;
  entry.writeContent(_DiscardOutputStream(), freeMemory: true);
}

String _mib(int bytes) => '${(bytes / 1024 / 1024).toStringAsFixed(1)}MiB';

void rss(String tag) {
  print('[PROBE] $tag rss=${_mib(ProcessInfo.currentRss)}');
}

List<ArchiveFile> pickSampleEntries(Archive archive) {
  final entries = archive.files
      .where(
        (entry) =>
            entry.isFile &&
            (entry.name.endsWith('.xhtml') || entry.name.endsWith('.html')),
      )
      .toList();
  if (entries.length < sampleCount) {
    throw StateError('可采样章节条目不足: ${entries.length}');
  }
  return entries.sublist(0, sampleCount);
}

/// eager（现状路径）：readAsBytes + decodeBytes，压缩文件与全部解压缓存常驻。
Future<void> runEager(String epubPath, String dumpDir) async {
  Directory(dumpDir).createSync(recursive: true);
  rss('eager_start');
  final bytes = await File(epubPath).readAsBytes();
  rss('eager_bytes_held(${_mib(bytes.length)})');
  final archive = ZipDecoder().decodeBytes(bytes);
  final samples = pickSampleEntries(archive);
  final manifest = <Map<String, dynamic>>[];
  for (var i = 0; i < samples.length; i++) {
    final data = samples[i].readBytes();
    if (data == null) throw StateError('eager 读取失败: ${samples[i].name}');
    await File('$dumpDir/entry_$i.bin').writeAsBytes(data, flush: true);
    manifest.add({'index': i, 'name': samples[i].name, 'size': data.length});
  }
  await File('$dumpDir/manifest.json')
      .writeAsString(jsonEncode(manifest), flush: true);

  // 全量读取（模拟整书构建），对比 lazy 的同一步骤。
  final allXhtml = archive.files
      .where(
        (entry) =>
            entry.isFile &&
            (entry.name.endsWith('.xhtml') || entry.name.endsWith('.html')),
      )
      .toList();
  var total = 0;
  for (final entry in allXhtml) {
    total += entry.readBytes()?.length ?? 0;
  }
  rss('eager_readAll(entries=${allXhtml.length} '
      'decompressed=${_mib(total)})');
  print('[PROBE] eager_done files=${archive.files.length}');
}

/// lazy（目标路径）：decodeStream + 惰性条目 + 释放缓存 + 重读 A/B 对照。
Future<void> runLazy(String epubPath, String dumpDir) async {
  final manifestRaw =
      jsonDecode(await File('$dumpDir/manifest.json').readAsString()) as List;
  final expected = manifestRaw
      .map((item) => Map<String, dynamic>.from(item as Map))
      .toList();

  rss('lazy_start');
  final input = InputFileStream(epubPath, bufferSize: 1 << 20);
  final archive = ZipDecoder().decodeStream(input);
  rss('lazy_after_open(files=${archive.files.length})');

  final allXhtml = archive.files
      .where(
        (entry) =>
            entry.isFile &&
            (entry.name.endsWith('.xhtml') || entry.name.endsWith('.html')),
      )
      .toList();
  var total = 0;
  for (final entry in allXhtml) {
    final data = entry.readBytes();
    if (data == null) throw StateError('lazy 读取失败: ${entry.name}');
    if (data.length != entry.size) {
      throw StateError('解压长度与中央目录不符: ${entry.name}');
    }
    total += data.length;
  }
  rss('lazy_readAll(entries=${allXhtml.length} '
      'decompressed=${_mib(total)})');

  // 采样字节与 eager 路径逐字节对比（跨运行交叉验证）。
  for (final item in expected) {
    final entry = archive.findFile(item['name'] as String);
    if (entry == null) throw StateError('条目缺失: ${item['name']}');
    final data = entry.readBytes();
    final golden =
        await File('$dumpDir/entry_${item['index']}.bin').readAsBytes();
    if (data == null || !_bytesEqual(data, golden)) {
      throw StateError('字节不一致(eager vs lazy): ${item['name']}');
    }
  }
  print('[PROBE] sampled_bytes_identical_eager_vs_lazy=true');

  // 释放全部已解压缓存。
  final beforeRelease = ProcessInfo.currentRss;
  for (final entry in allXhtml) {
    releaseEntryCache(entry);
  }
  rss('lazy_releasedAll(deltaFromReadAll='
      '${_mib(ProcessInfo.currentRss - beforeRelease)})');

  // A/B 内存证明：重读全部条目会重新分配同等规模的解压缓存。
  // 若上一步释放真实生效，这次重读复用被释放的堆，RSS 不再明显增长；
  // 若未生效（缓存仍被持有），RSS 将再增长约一份解压总量。
  var reread = 0;
  var checked = 0;
  for (final entry in allXhtml) {
    final data = entry.readBytes();
    if (data == null) {
      throw StateError('释放缓存后不可重读(预期可读): ${entry.name}');
    }
    reread += data.length;
    final sample = expected.cast<Map<String, dynamic>?>().firstWhere(
          (item) => item!['name'] == entry.name,
          orElse: () => null,
        );
    if (sample != null) {
      final golden =
          await File('$dumpDir/entry_${sample['index']}.bin').readAsBytes();
      if (!_bytesEqual(data, golden)) {
        throw StateError('释放后重读字节不一致: ${entry.name}');
      }
      checked++;
    }
  }
  rss('lazy_rereadAll(reallocated=${_mib(reread)} verified=$checked)');
  print('[PROBE] reread_after_release_identical=true');

  // clear() 语义对照：置空原始流，永久不可读。
  final victim = archive.findFile(expected[0]['name'] as String)!;
  victim.clear();
  final cleared = victim.readBytes();
  print('[PROBE] clear_makes_read_return_null=${cleared == null}');

  await input.close();
  print('[PROBE] lazy_done');
}

/// 异常路径 + 句柄实证。所有破坏都发生在 dump-dir 下的副本上，
/// 原 EPUB 只读不改。
Future<void> runExceptions(String epubPath, String dumpDir) async {
  Directory(dumpDir).createSync(recursive: true);
  final corruptPath = '$dumpDir/corrupt.epub';

  // 用流式打开找到目标条目的本地头位置，再从副本字节里解析本地头的
  // fnLen/exLen（本地头与中央头的 extra 长度可能不同），在压缩数据
  // 中部破坏一个字节。
  final probeInput = InputFileStream(epubPath, bufferSize: 1 << 20);
  final probeArchive = ZipDecoder().decodeStream(probeInput);
  // 只破坏 deflate 压缩的条目：STORED 条目没有解压过程，字节破坏不会
  // 抛异常（无 CRC 校验），不能作为"读取失败可感知"的验证目标。
  final target = probeArchive.files.firstWhere(
    (entry) =>
        entry.isFile &&
        entry.name.endsWith('.xhtml') &&
        entry.compression == CompressionType.deflate &&
        entry.rawContent != null &&
        (entry.rawContent! as dynamic).compressedSize > 64,
  );
  final header = (target.rawContent as dynamic).header as dynamic;
  final localOffset = header.localHeaderOffset as int;
  final compressedSize = header.compressedSize as int;
  final corruptName = target.name;
  await probeInput.close();

  var raw = await File(epubPath).readAsBytes();
  final fnLen = raw[localOffset + 26] | (raw[localOffset + 27] << 8);
  final exLen = raw[localOffset + 28] | (raw[localOffset + 29] << 8);
  final dataStart = localOffset + 30 + fnLen + exLen;
  // 连续破坏 16 字节：单字节翻转可能恰好落在仍可解码的位模式上，
  // 大段破坏保证 deflate 流失效。
  for (var i = 0; i < 16; i++) {
    raw[dataStart + compressedSize ~/ 2 + i] ^= 0xFF;
  }
  await File(corruptPath).writeAsBytes(raw, flush: true);
  raw = Uint8List(0);
  print('[PROBE] corrupt_target name=$corruptName dataStart=$dataStart '
      'compressedSize=$compressedSize '
      'compression=${header.compressionMethod} '
      'uncompressedSize=${header.uncompressedSize}');

  // 中央目录完好：decodeStream 应成功。
  final input = InputFileStream(corruptPath, bufferSize: 1 << 20);
  final archive = ZipDecoder().decodeStream(input);
  print('[PROBE] corrupt_decodeStream_ok files=${archive.files.length}');

  // 读坏条目必须抛异常（可被调用方感知，而不是静默空数据）。
  final bad = archive.findFile(corruptName)!;
  Object? caught;
  try {
    bad.readBytes();
  } catch (e) {
    caught = e;
  }
  print('[PROBE] corrupt_read_threw=${caught != null} type=${caught.runtimeType}');

  // 与 eager（decodeBytes）路径对照：同一损坏文件、同一条目，行为必须一致
  // （都抛或都不抛）—— 流式路径不得吞掉或新增 eager 没有的错误。
  final eagerBytes = await File(corruptPath).readAsBytes();
  final eagerArchive = ZipDecoder().decodeBytes(eagerBytes);
  final eagerBad = eagerArchive.findFile(corruptName)!;
  Object? eagerCaught;
  try {
    eagerBad.readBytes();
  } catch (e) {
    eagerCaught = e;
  }
  print('[PROBE] eager_corrupt_read_threw=${eagerCaught != null} '
      'type=${eagerCaught.runtimeType}');

  // 其余条目仍可读且与 eager golden 一致。
  final manifestRaw =
      jsonDecode(await File('$dumpDir/manifest.json').readAsString()) as List;
  final goldenItem = manifestRaw
      .map((item) => Map<String, dynamic>.from(item as Map))
      .firstWhere((item) => item['name'] != corruptName);
  final good = archive.findFile(goldenItem['name'] as String)!;
  final data = good.readBytes();
  final golden =
      await File('$dumpDir/entry_${goldenItem['index']}.bin').readAsBytes();
  final identicalBytes = data != null && _bytesEqual(data, golden);
  print('[PROBE] other_entries_readable_after_corruption=$identicalBytes');

  // 句柄实证：close 之前改名必须失败（Windows 共享冲突），
  // close 之后必须成功 —— 证明关闭路径真实释放句柄。
  final renameTarget = '$dumpDir/corrupt-renamed.epub';
  var renamedBeforeClose = false;
  try {
    await File(corruptPath).rename(renameTarget);
    renamedBeforeClose = true;
    await File(renameTarget).rename(corruptPath);
  } catch (_) {
    renamedBeforeClose = false;
  }
  print('[PROBE] rename_before_close_succeeded=$renamedBeforeClose');
  await input.close();
  await File(corruptPath).rename(renameTarget);
  final renamedAfterClose = File(renameTarget).existsSync();
  print('[PROBE] rename_after_close_succeeded=$renamedAfterClose');

  final parity = (caught != null) == (eagerCaught != null);
  final ok = parity &&
      identicalBytes &&
      !renamedBeforeClose &&
      renamedAfterClose;
  print('[PROBE] exceptions_verdict=${ok ? 'PASS' : 'FAIL'} '
      '(parity=$parity, 要求：流式与 eager 对损坏条目行为一致)');
  if (!ok) exit(1);
}

/// 资产规模调查：CSS / XHTML / 图片条目的数量与解压总量（释放覆盖面依据）。
Future<void> runAssets(String epubPath) async {
  final input = InputFileStream(epubPath, bufferSize: 1 << 20);
  final archive = ZipDecoder().decodeStream(input);
  var cssTotal = 0, cssCount = 0;
  var cssMax = 0;
  var cssMaxName = '';
  var xhtmlTotal = 0, xhtmlCount = 0;
  var imgTotal = 0, imgCount = 0;
  for (final entry in archive.files) {
    if (!entry.isFile) continue;
    final name = entry.name.toLowerCase();
    final data = name.endsWith('.css') || name.endsWith('.xhtml') ||
            name.endsWith('.html')
        ? entry.readBytes()
        : null;
    final size = ((data?.length ?? entry.size) as num).toInt();
    if (name.endsWith('.css')) {
      cssCount++;
      cssTotal += size;
      if (size > cssMax) {
        cssMax = size;
        cssMaxName = entry.name;
      }
    } else if (name.endsWith('.xhtml') || name.endsWith('.html')) {
      xhtmlCount++;
      xhtmlTotal += size;
    } else if (name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.png') ||
        name.endsWith('.gif') ||
        name.endsWith('.webp')) {
      imgCount++;
      imgTotal += ((entry.size ?? 0) as num).toInt();
    }
  }
  print('[PROBE] css: count=$cssCount total=${_mib(cssTotal)} '
      'max=${(cssMax / 1024).toStringAsFixed(1)}KB ($cssMaxName)');
  print('[PROBE] xhtml: count=$xhtmlCount total=${_mib(xhtmlTotal)}');
  print('[PROBE] images: count=$imgCount total=${_mib(imgTotal)}');
  await input.close();
}

Future<void> main(List<String> args) async {
  if (args.length < 5) {
    print('用法: dart run tool/epub_open/zip_lazy_probe.dart '
        '<eager|lazy|exceptions> --epub <path> --dump-dir <dir>');
    exit(2);
  }
  final mode = args[0];
  final epubPath = args[args.indexOf('--epub') + 1];
  final dumpDir = args[args.indexOf('--dump-dir') + 1];
  switch (mode) {
    case 'eager':
      await runEager(epubPath, dumpDir);
    case 'lazy':
      await runLazy(epubPath, dumpDir);
    case 'exceptions':
      await runExceptions(epubPath, dumpDir);
    case 'assets':
      await runAssets(epubPath);
    default:
      print('未知模式: $mode');
      exit(2);
  }
}
