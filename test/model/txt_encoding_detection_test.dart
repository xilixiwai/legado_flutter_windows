import 'dart:convert';
import 'dart:io';

import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

/// TXT 编码检测专项测试。
///
/// 锁定 `TxtParser.detectEncoding`（lib/model/local_book/txt_parser.dart）
/// 在各种字节形态下的判定：BOM、无 BOM 主流格式、截断样本鲁棒性、
/// 代理对解码、检测→扫描→读取往返。历史上在此记录过的缺陷
/// （4096 采样相位误判、GBK 分支无校验、UTF-16 按单字节切行、
/// 代理对丢失）已于 2026-10-30 修复，断言均已翻转为正向。
void main() {
  group('detectEncoding - BOM 优先', () {
    test('UTF-8 BOM → utf8', () {
      final bytes = [0xEF, 0xBB, 0xBF, ...utf8.encode('第一章 测试\n正文内容')];
      expect(TxtParser.detectEncoding(bytes), TextEncodingType.utf8);
    });

    test('UTF-16LE BOM → utf16le', () {
      final bytes = [0xFF, 0xFE, ...utf16leBytes('第一章 测试')];
      expect(TxtParser.detectEncoding(bytes), TextEncodingType.utf16le);
    });

    test('UTF-16BE BOM → utf16be', () {
      final bytes = [0xFE, 0xFF, ...utf16beBytes('第一章 测试')];
      expect(TxtParser.detectEncoding(bytes), TextEncodingType.utf16be);
    });

    test('仅 2 字节 UTF-16LE BOM（空文件带 BOM）→ utf16le', () {
      expect(TxtParser.detectEncoding([0xFF, 0xFE]), TextEncodingType.utf16le);
    });
  });

  group('detectEncoding - 无 BOM 主流格式', () {
    test('UTF-8 无 BOM 中文（短文件，无截断）→ utf8', () {
      final bytes = utf8.encode('第一章 初入江湖\n${'山有木兮木有枝。' * 50}');
      expect(TxtParser.detectEncoding(bytes), TextEncodingType.utf8);
    });

    test('GBK 中文 → gb18030（GBK 解码成功即返回）', () {
      final bytes = gbk.encode('第一章 初入江湖\n${'山有木兮木有枝。' * 50}');
      expect(TxtParser.detectEncoding(bytes), TextEncodingType.gb18030);
    });

    test('无 BOM 纯中文 UTF-16LE → utf16le（GBK 分支不再无校验抢判）', () {
      // 修复前：UTF-16LE 中文字符的字节对恰好落在 GBK 合法首/次字节区，
      // GBK 分支先于 UTF-16 分支且无中文校验，解码成功即返回 → 整本书
      // 按 GBK 解码成乱码。修复后：GBK 分支要求解码结果含中文，纯中文
      // UTF-16LE 按 GBK 解出的不是中文，继续走到 UTF-16 分支正确判定。
      final bytes = utf16leBytes('第一章初入江湖${'山有木兮木有枝' * 100}');
      expect(
        TxtParser.detectEncoding(bytes),
        TextEncodingType.utf16le,
        reason: '无 BOM 纯中文 UTF-16LE 应正确判定（GBK 解码结果无中文须继续探测）',
      );
    });
  });

  group('detectEncoding - 截断样本鲁棒性（采样落在字符中间也不误判）', () {
    test('UTF-8 中文截断点落在三字节字符前两字节 → 裁尾重试后判 utf8', () {
      // 4094 个 ASCII + 「中」（E4 B8 AD），截取前 4096 字节恰好保留
      // 「中」的前两个字节：直接严格解码抛异常。修复后的实现会裁掉
      // 尾部 0-3 个悬空字节重试，裁尾后 UTF-8 解码成功且含中文 → utf8。
      // 修复前：GBK 分支把 (E4,B8) 当作合法 GBK 对解码成功 → 误判 gb18030，
      // 结果被持久化到 book.charset，整本书此后按 GBK 解码成乱码。
      final bytes = utf8.encode('a' * 4094 + '中');
      expect(bytes.length, 4097);
      final sample = bytes.sublist(0, 4096);
      expect(() => utf8.decode(sample), throwsA(anything),
          reason: '前置：截断样本确实无法直接严格按 UTF-8 解码');
      expect(
        TxtParser.detectEncoding(sample),
        TextEncodingType.utf8,
        reason: '裁尾重试应还原真实编码 utf8',
      );
    });

    test('ASCII 截断残留单字节 → 不落入 UTF-16LE 误判，回退 utf8', () {
      // 'a'*4095 + 0xE4（UTF-8「中」的首字节，模拟截断残留）：
      // utf8 直接解码抛异常；GBK 因末尾孤立首字节抛异常；
      // 修复前 UTF-16LE 分支把 'aa' 读成 U+6161（CJK 区间）误判 utf16le。
      // 修复后 UTF-16 探测要求高字节中文占比，纯 ASCII 对不满足 → utf8。
      final sample = <int>[...List.filled(4095, 0x61), 0xE4];
      expect(
        TxtParser.detectEncoding(sample),
        TextEncodingType.utf8,
        reason: '纯 ASCII 样本不应被误判为 UTF-16LE',
      );
    });

    test('UTF-8 英文文本（含弯引号）→ utf8', () {
      // 修复前：UTF-8 分支因「前 100 字符无中文」跳过，GBK 分支失败后
      // UTF-16LE 分支把 ASCII 对误读为 CJK 码位 → utf16le。
      // 修复后：UTF-8 严格解码成功即返回，不再要求短样本含中文。
      const text =
          'It was the best of times, it was the worst of times, it was the '
          'age of wisdom, it was the age of foolishness, "quoted" text '
          'with curly quotes — and an em dash.';
      expect(
        TxtParser.detectEncoding(utf8.encode(text)),
        TextEncodingType.utf8,
        reason: '英文 UTF-8 文本应判定 utf8，不落入 UTF-16 误判',
      );
    });
  });

  group('decode - UTF-16 代理对配对', () {
    test('增补平面字符（emoji）按代理对还原，不再丢失', () {
      // 修复前：解码器过滤 0xD800-0xDFFF，emoji 的代理对被整体丢弃。
      // 修复后：高代理与低代理配对还原为完整码位。
      final bytes = utf16leBytes('第一章 😊标题');
      final text = TextEncodingType.utf16le.decode(bytes);
      expect(text, contains('😊'), reason: 'emoji 代理对应配对还原');
      expect(text, contains('第一章'));
      expect(text, contains('标题'), reason: 'BMP 中文不受影响');
    });
  });

  group('检测 → 扫描 → 读取 往返（隔离临时目录）', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('enc_detect_test_');
    });

    tearDown(() async {
      await tempDir.delete(recursive: true);
    });

    Future<File> writeBook(String name, List<int> bytes) async {
      final file = File('${tempDir.path}${Platform.pathSeparator}$name');
      await file.writeAsBytes(bytes);
      return file;
    }

    /// 截断样本：模拟检测函数收到任意截断位字节序列的情形
    /// （检测必须对任何截断相位都稳健，不受采样大小影响）。
    List<int> sampleOf(List<int> bytes) =>
        bytes.sublist(0, bytes.length < 4096 ? bytes.length : 4096);

    test('UTF-8 带 BOM：检测 utf8，扫描与正文中文完整', () async {
      final content = '第一章 初入江湖\n${'山有木兮木有枝。' * 100}\n'
          '第二章 崭露头角\n${'心悦君兮君不知。' * 100}\n';
      final file = await writeBook(
          'utf8_bom.txt', [0xEF, 0xBB, 0xBF, ...utf8.encode(content)]);

      final bytes = await file.readAsBytes();
      final detected = TxtParser.detectEncoding(bytes.sublist(0, 4096));
      expect(detected, TextEncodingType.utf8);

      final offsets =
          await TxtParser.fullScanChapters(file.path, encoding: detected);
      expect(offsets.where((o) => !o.isVolume).length, 2);
      final body = await TxtParser.readChapterContent(
        file.path,
        offsets.first,
        encoding: detected,
      );
      expect(body, contains('山有木兮木有枝'));
      expect(body, isNot(contains('\uFFFD')));
    });

    test('GBK：检测 gb18030，扫描与正文中文完整', () async {
      final content = '第一章 初入江湖\n${'山有木兮木有枝。' * 100}\n'
          '第二章 崭露头角\n${'心悦君兮君不知。' * 100}\n';
      final file = await writeBook('gbk.txt', gbk.encode(content));

      final bytes = await file.readAsBytes();
      final detected = TxtParser.detectEncoding(sampleOf(bytes));
      expect(detected, TextEncodingType.gb18030);

      final offsets =
          await TxtParser.fullScanChapters(file.path, encoding: detected);
      expect(offsets.where((o) => !o.isVolume).length, 2);
      final body = await TxtParser.readChapterContent(
        file.path,
        offsets.first,
        encoding: detected,
      );
      expect(body, contains('山有木兮木有枝'));
    });

    test('UTF-16LE 带 BOM：检测正确，按字符域切行识别全部章节，正文完整', () async {
      final content = '第一章 初入江湖\n${'山有木兮木有枝。' * 100}\n'
          '第二章 崭露头角\n${'心悦君兮君不知。' * 100}\n';
      final file = await writeBook(
          'utf16le_bom.txt', [...utf16leBom(), ...utf16leBytes(content)]);

      final bytes = await file.readAsBytes();
      final detected = TxtParser.detectEncoding(sampleOf(bytes));
      expect(detected, TextEncodingType.utf16le);

      final offsets =
          await TxtParser.fullScanChapters(file.path, encoding: detected);
      // 修复前：fullScanChapters 按单字节 0x0A 切行；UTF-16 的换行是
      // 0A 00 两字节，切完后下一行从 00 开始，奇偶错位导致只有首章被
      // 识别，整本书并入第一章（巨型章节 → 19,000 页症状）。
      // 修复后：UTF-16 走独立的字符域扫描路径，两章全部识别。
      expect(
        offsets.where((o) => !o.isVolume).map((o) => o.title),
        ['第一章 初入江湖', '第二章 崭露头角'],
        reason: 'UTF-16LE 书籍应识别出全部 2 章',
      );
      final body = await TxtParser.readChapterContent(
        file.path,
        offsets.first,
        encoding: detected,
      );
      expect(body, contains('山有木兮木有枝'), reason: '首章正文解码正确');
      final body2 = await TxtParser.readChapterContent(
        file.path,
        offsets.last,
        encoding: detected,
      );
      expect(body2, contains('心悦君兮君不知'), reason: '次章正文解码正确（字节偏移按 UTF-16 折算）');
    });

    test('空文件：扫描返回单个「全文」章节；检测回退 utf8', () async {
      final file = await writeBook('empty.txt', <int>[]);
      expect(
        TxtParser.detectEncoding(<int>[]),
        TextEncodingType.utf8,
        reason: '空样本应回退默认 utf8（修复前落入无校验 GBK 分支判 gb18030）',
      );
      final offsets = await TxtParser.fullScanChapters(file.path);
      expect(offsets, hasLength(1));
      expect(offsets.first.title, '全文');
    });

    test('文件级相位敏感：仅差 2 个 ASCII 字节的两份同一本书，'
        '检测与章节识别均一致正确', () async {
      // 修复前：同一本 UTF-8 书，4096 截断相位不同导致检测结果分叉——
      // 文件 A 截断落在三字节汉字前 2 字节 → 误判 → 全书乱码 → 章节全丢。
      // 修复后：检测函数对截断样本裁尾重试，两个相位都正确判 utf8。
      final body = '山有木兮木有枝，心悦君兮君不知。' * 30;
      final contentA = '第一章 标题\n${'很' * 2000}\n第二章 继续\n$body\n';
      final bytesA = utf8.encode(contentA);
      // 前置校验 A 的相位：17 + 6000 = 6017 字节 > 4096；
      // 4096 - 17 = 4079 ≡ 2 (mod 3) → 2 个悬空字节。
      expect((4096 - utf8.encode('第一章 标题\n').length) % 3, 2);
      expect(bytesA.length, greaterThan(4096));

      final fileA = await writeBook('phase_a.txt', bytesA);
      final fileB = await writeBook('phase_b.txt',
          utf8.encode('x\n$contentA')); // +2 ASCII 字节 → 相位 0

      final detectedA = TxtParser.detectEncoding(sampleOf(bytesA));
      final bytesB = await fileB.readAsBytes();
      final detectedB = TxtParser.detectEncoding(sampleOf(bytesB));
      expect(detectedA, TextEncodingType.utf8,
          reason: '文件 A 悬空字节相位也应判 utf8（裁尾重试）');
      expect(detectedB, TextEncodingType.utf8, reason: '文件 B 相位干净，判定正确');

      final chaptersA = await TxtParser.fullScanChapters(
          fileA.path, encoding: detectedA);
      final chaptersB = await TxtParser.fullScanChapters(
          fileB.path, encoding: detectedB);
      expect(chaptersA.where((o) => !o.isVolume).length, 2,
          reason: '文件 A 章节识别正常（实际: ${chaptersA.map((o) => o.title).take(3)}）');
      expect(chaptersB.map((o) => o.title), ['前言', ...chaptersA.map((o) => o.title)],
          reason: '文件 B 应保留额外的两字节开篇，两个正式章节仍与 A 相同');
      expect(chaptersB.first.startByte, 0);
      expect(chaptersB.first.endByte, 2);
      final prefix = await TxtParser.readChapterContent(
        fileB.path, chaptersB.first, encoding: detectedB,
      );
      expect(prefix, 'x\n');
    });
  });

  group('charset 名称映射完整性', () {
    // read_page.dart:1759 `_encodingFromCharset` 与 read_page.dart:89
    // `_fullScanInIsolate` 是两份重复映射；read_page.dart:911 检测结果
    // 持久化是第三份反向映射。本组用与实现相同的映射验证往返完整性，
    // 并锁定「UI 不提供 UTF-16 选项」的现状（read_page.dart:3997）。
    expectCharsetRoundTrip(String name, TextEncodingType type) {
      expect(mapCharsetForTest(name), type, reason: name);
    }

    test('持久化名称 ↔ 枚举双向一致', () {
      expectCharsetRoundTrip('UTF-8', TextEncodingType.utf8);
      expectCharsetRoundTrip('UTF-16LE', TextEncodingType.utf16le);
      expectCharsetRoundTrip('UTF-16BE', TextEncodingType.utf16be);
      expectCharsetRoundTrip('GBK', TextEncodingType.gbk);
      expectCharsetRoundTrip('GB18030', TextEncodingType.gb18030);
      expectCharsetRoundTrip('Latin1', TextEncodingType.latin1);
      expect(mapCharsetForTest(''), isNull);
      expect(mapCharsetForTest(null), isNull);
      expect(mapCharsetForTest('UTF-16'), isNull,
          reason: '持久化名称只有带端序的 UTF-16LE/UTF-16BE；'
              '编码选择器提供的也是这两个具体选项');
    });
  });
}

/// 与 read_page.dart `_encodingFromCharset` 相同的映射（测试内复制，
/// 用于锁定映射行为；实现中两处重复定义本身是审计发现项）。
TextEncodingType? mapCharsetForTest(String? charset) {
  if (charset == null || charset.isEmpty) return null;
  return charset == 'UTF-8'
      ? TextEncodingType.utf8
      : charset == 'UTF-16LE'
          ? TextEncodingType.utf16le
          : charset == 'UTF-16BE'
              ? TextEncodingType.utf16be
              : charset == 'GB18030'
                  ? TextEncodingType.gb18030
                  : charset == 'GBK'
                      ? TextEncodingType.gbk
                      : charset == 'Latin1'
                          ? TextEncodingType.latin1
                          : null;
}

List<int> utf16leBom() => [0xFF, 0xFE];

List<int> utf16leBytes(String s) {
  final bytes = <int>[];
  for (final u in s.codeUnits) {
    bytes..add(u & 0xFF)..add((u >> 8) & 0xFF);
  }
  return bytes;
}

List<int> utf16beBytes(String s) {
  final bytes = <int>[];
  for (final u in s.codeUnits) {
    bytes..add((u >> 8) & 0xFF)..add(u & 0xFF);
  }
  return bytes;
}
