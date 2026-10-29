import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

/// 巨型章节拆分守卫（F3）专项测试。
///
/// 背景：单个章节超过 1.5MB（TxtParser.maxChapterBytes，私有常量）时，
/// 打开书籍与窗口缩放都会在主 isolate 同步分页十几秒（诊断报告
/// DIAG_REPORT_OPEN_EXIT_2026-10-30.md E7/性能节）。修复在扫描收尾把
/// 超限章节按最近换行拆成虚拟分段（标题加「（续n）」），读取按段进行，
/// 分页量被限制在单段内。
void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('oversize_split_test_');
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  Future<File> writeBook(String name, String content) async {
    final file = File('${tempDir.path}${Platform.pathSeparator}$name');
    await file.writeAsString(content);
    return file;
  }

  /// 每行 16 个汉字（48 字节 UTF-8）+ 换行，保证任意截断点附近都有换行。
  final bodyLine = '山有木兮木有枝，心悦君兮君不知。\n';

  test('单章约 2.9MB → 拆成 2 段，每段不超上限，标题带（续n）', () async {
    // 约 290 万字节正文：target1 = start+1.5MB 处切一刀后，
    // 剩余约 1.4MB 小于「上限 − 尾部保留量」，不再切 → 恰好 2 段。
    final lineCount = 58000; // 49 字节/行 × 58000 ≈ 2.84MB
    final content =
        '第一章 巨型章节\n${bodyLine * lineCount}第二章 结尾\n故事到此为止\n';
    final file = await writeBook('oversize.txt', content);
    expect(await file.length(), greaterThan(2500000));

    final offsets =
        await TxtParser.fullScanChapters(file.path, encoding: TextEncodingType.utf8);
    final chapters = offsets.where((o) => !o.isVolume).toList();

    final giant =
        chapters.where((o) => o.title.startsWith('第一章')).toList();
    expect(giant.length, 2,
        reason: '巨型章应拆成 2 段（实际: ${chapters.map((o) => o.title)}）');
    expect(giant.first.title, '第一章 巨型章节', reason: '首段保留原标题');
    expect(giant.last.title, '第一章 巨型章节（续2）', reason: '后续段标题带（续n）');

    for (final part in giant) {
      // 拆分点对齐到最近换行（±4KB 窗口），允许比上限多出不到一个窗口。
      expect(part.length, lessThanOrEqualTo(1500000 + 8192),
          reason: '每段不得显著超过 maxChapterBytes（${part.title}: ${part.length}）');
    }

    // 拆分点必须是行首：前一段 endByte == 后一段 startByte（连续覆盖），
    // 且两段解码后无替换符（不会从多字节字符中间起读）。
    expect(giant.last.startByte, giant.first.endByte);
    final part1 = await TxtParser.readChapterContent(
        file.path, giant.first,
        encoding: TextEncodingType.utf8);
    final part2 = await TxtParser.readChapterContent(
        file.path, giant.last,
        encoding: TextEncodingType.utf8);
    expect(part1, isNot(contains('\uFFFD')));
    expect(part2, isNot(contains('\uFFFD')));
    expect(part1, contains('山有木兮木有枝'));
    expect(part2, contains('山有木兮木有枝'));
    expect(part2.trim(), endsWith('山有木兮木有枝，心悦君兮君不知。'),
        reason: '末段应包含原章节正文的结尾行');
  });

  test('未超限章节原样保留，不产生（续n）', () async {
    final lineCount = 10000; // ≈490KB < 1.5MB
    final content = '第一章 普通章节\n${bodyLine * lineCount}第二章 结尾\n故事到此为止\n';
    final file = await writeBook('normal.txt', content);

    final offsets =
        await TxtParser.fullScanChapters(file.path, encoding: TextEncodingType.utf8);
    final titles =
        offsets.where((o) => !o.isVolume).map((o) => o.title).toList();
    expect(titles, ['第一章 普通章节', '第二章 结尾'],
        reason: '未超限不应拆分（实际: $titles）');
  });
}
