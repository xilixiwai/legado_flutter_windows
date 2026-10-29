import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

/// 流程一致性与等长兜底职责：
/// - 兜底条目必须带 isFallback 标记，不冒充正则识别结果；
/// - quickInit 与 fullScan 共用识别判定与结构整理（拆分/兜底），
///   首开与重扫结果一致。
void main() {
  Future<File> writeFile(String name, String content) async {
    final file = File('${Directory.systemTemp.path}/$name');
    await file.writeAsString(content);
    return file;
  }

  group('等长兜底标记', () {
    test('规则完全未命中 → 兜底条目全部带 isFallback', () async {
      final file = await writeFile(
        'fallback_none.txt',
        '这是一段没有章节标记的正文。\n' * 600,
      );
      try {
        final chapters = await TxtParser.fullScanChapters(file.path);
        expect(chapters, isNotEmpty);
        expect(
          chapters.every((c) => c.isFallback),
          isTrue,
          reason: '兜底切分的条目必须全部带 isFallback 标记',
        );
        expect(chapters.length, greaterThan(1));
      } finally {
        await file.delete();
      }
    });

    test('正常识别 → 条目不带 isFallback', () async {
      final file = await writeFile(
        'fallback_normal.txt',
        '第1章 开始\n\n正文内容。\n\n第2章 继续\n\n更多正文。\n',
      );
      try {
        final chapters = await TxtParser.fullScanChapters(file.path);
        expect(chapters.any((c) => c.isFallback), isFalse);
      } finally {
        await file.delete();
      }
    });

    test('splitByFixedLength 直接产出的条目带标记', () async {
      final chapters = TxtParser.splitByFixedLength(30 * 1024 * 1024);
      expect(chapters.every((c) => c.isFallback), isTrue);
    });
  });

  group('quickInit 与 fullScan 一致性', () {
    test('正常文件：quickScan 首章与 fullScan 首章起点一致', () async {
      final file = await writeFile(
        'consistency_normal.txt',
        '楔子\n\n开头内容。\n\n第1章 开始\n\n正文。\n\n第2章 继续\n\n正文。\n',
      );
      try {
        final quick = await TxtParser.quickScanFirstChapter(file.path);
        final full = await TxtParser.fullScanChapters(file.path);
        expect(quick, isNotNull);
        expect(quick!.startByte, full.first.startByte,
            reason: 'quickInit 与 fullScan 的首个条目应指向同一行');
      } finally {
        await file.delete();
      }
    });

    test('无章节标记文件：quickInit 兜底与 fullScan 兜底都是等长切分', () async {
      final body = '没有章节标记的正文。\n' * 300;
      final file = await writeFile('consistency_fallback.txt', body);
      try {
        final quick = await TxtParser.quickScanFirstChapter(file.path);
        expect(quick, isNull, reason: 'quickScan 找不到章节标记');

        // quickInit 路径：quickScan 为 null 时走 splitByFixedLength
        final quickFallback = TxtParser.splitByFixedLength(
          await file.length(),
        );
        final fullScan = await TxtParser.fullScanChapters(file.path);

        expect(
          quickFallback.every((c) => c.isFallback),
          isTrue,
        );
        expect(fullScan.every((c) => c.isFallback), isTrue);
        expect(
          quickFallback.length,
          fullScan.length,
          reason: '首开与重扫的兜底段数应一致',
        );
      } finally {
        await file.delete();
      }
    });

    test('超大首章：quickInit 与 fullScan 走同一套拆分', () async {
      // 单章 > 1.5MB：quickInit 首章拆分后，首段与 fullScan 首段一致
      final body = '${'正文内容没有换行。' * 100}\n' * 40000;
      final file = await writeFile('consistency_oversize.txt', '第1章 大章节\n$body');
      try {
        final quick = await TxtParser.quickScanFirstChapter(file.path);
        expect(quick, isNotNull);
        expect(
          quick!.length,
          greaterThan(TxtParser.maxChapterBytes),
          reason: '测试前提：首章超过拆分阈值',
        );

        final quickInitOffsets = await TxtParser.splitOversizeChapters(
          file.path,
          [quick],
          TxtParser.detectEncoding(await file.readAsBytes()),
        );
        final full = await TxtParser.fullScanChapters(file.path);

        expect(
          quickInitOffsets.length,
          greaterThan(1),
          reason: '超大首章应被拆分',
        );
        expect(
          quickInitOffsets.first.startByte,
          full.first.startByte,
          reason: 'quickInit 拆分后的首段与 fullScan 首段一致',
        );
        expect(
          quickInitOffsets.any((c) => c.isFallback),
          isFalse,
          reason: '超大拆分是结构整理，不是兜底',
        );
      } finally {
        await file.delete();
      }
    });
  });

  group('结构整理层不改变识别结论', () {
    test('拆分续段不冒充章节识别', () async {
      final body = '${'没有换行的长正文。' * 100}\n' * 40000;
      final file = await writeFile('oversize_split.txt', '第1章 大章节\n$body');
      try {
        final chapters = await TxtParser.fullScanChapters(file.path);
        expect(chapters.length, greaterThan(1));
        // 拆分产物标题带续段标记
        expect(chapters.first.title, contains('第1章'));
        expect(
          chapters.skip(1).every((c) => c.title.contains('续')),
          isTrue,
          reason: '续段标题应带（续n）标记',
        );
      } finally {
        await file.delete();
      }
    });
  });
}
