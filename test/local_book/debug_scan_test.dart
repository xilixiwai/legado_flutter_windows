@Skip('本地章节解析手动调试测试，不参与常规 flutter test。')
library;

// ignore_for_file: avoid_print, curly_braces_in_flow_control_structures

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

void main() {
  test('debug: regex match on specific lines', () async {
    // 使用和 TxtParser._chapterPatterns 相同的第一个正则
    final pattern = RegExp(r'^第[零一二三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟\d]+[章节回卷集部篇]', multiLine: true);

    final testLines = [
      '第一卷 风起云涌',
      '第一章 初入江湖',
      '第二章 客栈风波',
      '序章',
      '后记',
    ];

    for (final line in testLines) {
      final match = pattern.hasMatch(line);
      print('Pattern1 match "$line": $match');
    }

    // 测试 fullScanChapters 的完整流程
    final file = File('test/fixtures/sample_chapters.txt');
    final fileSize = await file.length();
    print('\nFile size: $fileSize bytes');

    final raf = await file.open(mode: FileMode.read);
    final allBytes = await raf.read(fileSize);
    await raf.close();

    // 检查换行符
    int lfCount = 0, crlfCount = 0;
    for (var i = 0; i < allBytes.length; i++) {
      if (allBytes[i] == 0x0A) lfCount++;
      if (allBytes[i] == 0x0D && i + 1 < allBytes.length && allBytes[i + 1] == 0x0A) crlfCount++;
    }
    print('LF count: $lfCount, CRLF count: $crlfCount');

    // 手动按 0x0A 拆行，检查关键行
    final encoding = TxtParser.detectEncoding(allBytes);
    var lineStart = 0;
    int lineNum = 0;
    for (var i = 0; i < allBytes.length; i++) {
      if (allBytes[i] == 0x0A) {
        final lineBytes = i > lineStart ? allBytes.sublist(lineStart, i) : <int>[];
        lineStart = i + 1;
        if (lineBytes.isNotEmpty) {
          final line = encoding.decode(lineBytes);
          final trimmed = line.trim();
          if (trimmed == '第一卷 风起云涌' || trimmed == '第一章 初入江湖' ||
              trimmed == '序章' || trimmed == '后记') {
            print('\n[$lineNum] "$trimmed" (len=${trimmed.length})');
            print('  bytes: ${lineBytes.take(20).toList()}');
            // 测试正则
            print('  pattern1: ${pattern.hasMatch(trimmed)}');
            final pattern6 = RegExp(r'^序章|^序言|^前言|^引子|^楔子|^尾声|^后记|^番外', multiLine: true);
            print('  pattern6: ${pattern6.hasMatch(trimmed)}');
          }
        }
        lineNum++;
      }
    }

    // 最终：调用 fullScanChapters
    final chapters = await TxtParser.fullScanChapters(file.path);
    print('\nfullScanChapters result: ${chapters.length} chapters');
    for (var i = 0; i < chapters.length; i++) {
      final ch = chapters[i];
      final titleBytes = ch.title.codeUnits;
      print('  [$i] titleLen=${ch.title.length} start=${ch.startByte} end=${ch.endByte} titleCodeUnits=${titleBytes.take(10).toList()}');
    }
  });
}
