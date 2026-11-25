import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';
import 'package:legado_windows/ui/reader/chapter_word_count_controller.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/provider/chapter_provider.dart';
import 'package:legado_windows/utils/text_sanitizer.dart';

/// 大文本性能基准（打开书籍链路分阶段计时）。
///
/// 默认跳过（CI 不跑）；设环境变量 LEGADO_PERF=1 后运行：
/// `LEGADO_PERF=1 flutter test test/model/large_book_perf_test.dart`
///
/// 所有数字来自本机实测（ isolates 与主 isolate 同价：fullScanChapters
/// 在应用中经 compute() 跑，成本与此处相同；paginate 在应用中跑在
/// **主 isolate**——这里的耗时即界面冻结时长）。
void main() {
  final perfEnabled = Platform.environment['LEGADO_PERF'] == '1';

  test('打开链路分阶段基准：扫描 vs 解码 vs 分页', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final sw = Stopwatch();

    // ── 生成合成书：3000 章 × ~1280 字 ≈ 3.84M 字 / 11.5MB UTF-8 ──
    const chapters = 3000;
    const bodyLine = '山有木兮木有枝，心悦君兮君不知。';
    final perChapterBody = bodyLine * 80; // 1280 字
    final buffer = StringBuffer();
    for (var i = 0; i < chapters; i++) {
      buffer
        ..writeln('第${i + 1}章 测试章节标题')
        ..writeln(perChapterBody);
    }
    final bookText = buffer.toString();
    final bytes = utf8.encode(bookText);
    final mb = bytes.length / 1024 / 1024;
    stdout.writeln('【规模】章节=$chapters  字符=${bookText.length}  字节=${bytes.length} '
        '(${mb.toStringAsFixed(1)} MB)');

    final tempDir = await Directory.systemTemp.createTemp('perf_probe_');
    final file = File('${tempDir.path}${Platform.pathSeparator}big.txt');
    sw..reset()..start();
    await file.writeAsBytes(bytes);
    stdout.writeln('【写入】${sw.elapsedMilliseconds} ms（不计入链路）');

    // ── 阶段 1：编码检测（4096 字节采样） ──
    sw..reset()..start();
    final encoding = TxtParser.detectEncoding(bytes.sublist(0, 4096));
    stdout.writeln('【阶段1 编码检测】${sw.elapsedMicroseconds} µs → $encoding');

    // ── 阶段 2：全文章节扫描（应用中在 isolate 跑） ──
    sw..reset()..start();
    final offsets = await TxtParser.fullScanChapters(file.path,
        encoding: TextEncodingType.utf8);
    final scanMs = sw.elapsedMilliseconds;
    stdout.writeln('【阶段2 章节扫描】$scanMs ms → ${offsets.length} 章 '
        '(${(bookText.length / 1000 / scanMs).toStringAsFixed(0)} 千字/秒)');

    // ── 阶段 3-6：单章 = 整本书（章节识别失败时的巨型章节形态） ──
    // 应用中以下全部跑在主 isolate → 等于界面冻结时长。
    sw..reset()..start();
    final giantBytes = await _readRange(file, 0, bytes.length);
    stdout.writeln('【阶段3 章节读取】${sw.elapsedMilliseconds} ms '
        '(${(bytes.length / 1024 / 1024 / (sw.elapsedMilliseconds / 1000)).toStringAsFixed(0)} MB/s)');

    sw..reset()..start();
    final giantText = utf8.decode(giantBytes, allowMalformed: true);
    stdout.writeln('【阶段4 UTF-8 解码】${sw.elapsedMilliseconds} ms');

    // 使用阅读页的生产清洗入口，避免基准与真实行为分叉。
    sw..reset()..start();
    final sanitized = TextSanitizer.readerText(giantText);
    stdout.writeln('【阶段5 乱码清洗】${sw.elapsedMilliseconds} ms');

    sw..reset()..start();
    final words = ChapterWordCountController.countWords(sanitized);
    stdout.writeln('【阶段6 字数统计】${sw.elapsedMilliseconds} ms (字数=$words)');

    // ── 阶段 7：分页（主 isolate 同步执行 = 界面冻结） ──
    final provider = PageProvider(
      config: const ReadConfig(),
      pageWidth: 1200,
      pageHeight: 800,
    );
    sw..reset()..start();
    final pages = provider.paginate(
      content: sanitized,
      chapterIndex: 0,
      chapterTitle: '巨型章节',
    );
    final paginateMs = sw.elapsedMilliseconds;
    stdout.writeln('【阶段7 分页】$paginateMs ms → ${pages.length} 页 '
        '(${(sanitized.length / 1000 / paginateMs).toStringAsFixed(0)} 千字/秒)');

    // ── 线性度抽查：1M 字子集 ──
    final subset = sanitized.substring(0, 1000000);
    sw..reset()..start();
    provider.paginate(content: subset, chapterIndex: 1, chapterTitle: 'x');
    final subsetMs = sw.elapsedMilliseconds;
    stdout.writeln('【抽查 1M 字分页】$subsetMs ms');

    stdout.writeln('');
    stdout.writeln('════ 汇总（打开一本 ${(mb).toStringAsFixed(0)}MB 的书） ════');
    stdout.writeln('章节扫描（isolate，不冻 UI）: $scanMs ms');
    stdout.writeln('巨型章节总处理（主 isolate，冻 UI）: '
        '读+解码+清洗+字数+分页 ≈ 见上各行之和');
    await tempDir.delete(recursive: true);
  }, timeout: const Timeout(Duration(minutes: 15)),
      skip: perfEnabled
          ? false
          : '性能基准：设 LEGADO_PERF=1 后运行（CI 默认跳过）');
}

Future<List<int>> _readRange(File file, int start, int end) async {
  final raf = await file.open(mode: FileMode.read);
  try {
    await raf.setPosition(start);
    return await raf.read(end - start);
  } finally {
    await raf.close();
  }
}
