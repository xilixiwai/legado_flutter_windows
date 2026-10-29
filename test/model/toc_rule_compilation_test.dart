import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

/// 第一阶段回归修复测试：用户目录规则的编译层。
///
/// 背景（DIAG/回归调查 2026-10-30）：旧实现 `_matchesExtraPattern` 每行
/// `RegExp(patternStr)` 且 `catch (_) {}`——Dart RegExp 不支持 `(?im)`
/// 内联标志，构造抛 FormatException 被静默吞掉，导致用户启用的
/// "通用规则"整条失效（《万族之劫》全书只剩 1 个伪章节）。
void main() {
  group('compileTocPatterns - 内联标志转换', () {
    test('(?im) 前缀剥除并映射为构造参数，命中 === 包裹标题', () {
      // 用户书库里真实启用的"通用规则"原文（sqlite book_toc_rules 副本）。
      const rule =
          r'(?im)^.{0,6}(?:[引楔]子|正文(?!完|结)|[引序前]言|[序终]章|扉页|[上中下][部篇卷]|卷首语|后记|尾声|番外|={2,4}|第\s{0,4}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|页[、 　]|集(?![合和])|部(?![分是门落])|篇(?!张))).{0,40}$|^.{0,6}[\d〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟a-z]{1,8}[、. 　].{0,20}$';
      final (ok, failed) = TxtParser.compileTocPatterns([rule]);
      expect(failed, isEmpty, reason: '真实用户规则必须能编译，而不是静默失效');
      expect(ok.single.regex.hasMatch('===第1章 父子==='), isTrue,
          reason: '修 (?im) 后 =2,4 分支应命中 === 包裹的章节标题');
      expect(ok.single.regex.hasMatch('第1章 初入江湖'), isTrue);
    });

    test('(?i) → caseSensitive:false', () {
      final (ok, failed) = TxtParser.compileTocPatterns([r'(?i)^chapter\s+\d+']);
      expect(failed, isEmpty);
      expect(ok.single.regex.hasMatch('Chapter 12 The Beginning'), isTrue);
    });

    test('(?s) → dotAll，点号跨行', () {
      final (ok, failed) = TxtParser.compileTocPatterns([r'(?s)^a.b$']);
      expect(failed, isEmpty);
      expect(ok.single.regex.hasMatch('a\nb'), isTrue);
    });

    test('负向关闭 (?i-i) 无法安全转换 → 进 failed 清单，不抛异常', () {
      final (ok, failed) = TxtParser.compileTocPatterns([r'(?i-i)^x']);
      expect(ok, isEmpty);
      expect(failed, hasLength(1));
    });

    test('模式中部内联标志 Dart 不支持 → 进 failed 清单', () {
      final (ok, failed) = TxtParser.compileTocPatterns([r'abc(?i)def']);
      expect(ok, isEmpty);
      expect(failed, hasLength(1));
    });

    test('未知标志 (?L) 不猜测语义 → 原样构造失败进 failed', () {
      final (ok, failed) = TxtParser.compileTocPatterns([r'(?L)^x']);
      expect(ok, isEmpty);
      expect(failed, hasLength(1));
    });

    test('(?: 非标志组不被误剥', () {
      final (ok, failed) = TxtParser.compileTocPatterns([r'^(?:a|b)$']);
      expect(failed, isEmpty);
      expect(ok.single.source, r'^(?:a|b)$');
      expect(ok.single.regex.hasMatch('a'), isTrue);
    });

    test('编译失败的规则不阻断其他规则', () {
      final (ok, failed) = TxtParser.compileTocPatterns([
        r'abc(?i)def', // 坏规则
        r'^第\d+章', // 好规则
      ]);
      expect(failed, hasLength(1));
      expect(ok, hasLength(1));
      expect(ok.single.regex.hasMatch('第3章 试炼'), isTrue);
    });
  });

  group('省略号结尾排除（正文列举行不再成为伪章节）', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('toc_compile_test_');
    });

    tearDown(() async {
      await tempDir.delete(recursive: true);
    });

    Future<File> writeBook(String name, String content) async {
      final file = File('${tempDir.path}${Platform.pathSeparator}$name');
      await file.writeAsString(content);
      return file;
    }

    Future<List<ChapterOffset>> scan(
      File file, {
      List<String> extraPatterns = const [],
    }) =>
        TxtParser.fullScanChapters(
          file.path,
          extraPatterns: extraPatterns,
          encoding: TextEncodingType.utf8,
        );

    List<String> titles(List<ChapterOffset> offsets) =>
        offsets.where((o) => !o.isVolume).map((o) => o.title).toList();

    test('正文列举行「74、75……」不再被数字序号兜底捡成章节', () async {
      // 缩减自真实样本（万族之劫）：正文行 4 空格缩进 + 数字顿号列举 + 省略号
      // 结尾，距前后章节标题都远超近距合并阈值（这里用 500 字节正文隔离）。
      final body = '山有木兮木有枝，心悦君兮君不知。' * 12;
      final file = await writeBook('ellipsis.txt', [
        '===第1章 父子===',
        body,
        '    74、75……',
        body,
        '===第2章 崭露头角===',
        body,
      ].join('\n'));

      // 用户规则路径（启用规则 + 基础兜底）。
      final withRule = await scan(file, extraPatterns: [
        r'(?im)^.{0,6}(?:={2,4}|第\s{0,4}[\d零一]+?\s{0,4}章).{0,40}$',
      ]);
      expect(titles(withRule), isNot(contains('74、75……')),
          reason: '省略号结尾的正文列举行不得成为伪章节（实际: ${titles(withRule)}）');
      expect(titles(withRule), containsAll(['===第1章 父子===', '===第2章 崭露头角===']),
          reason: '=== 包裹标题经 (?im) 规则正常识别');

      // 默认全规则路径同样不受影响。
      final defaults = await scan(file);
      expect(titles(defaults), isNot(contains('74、75……')));
    });

    test('顿号真标题「1、风起」仍被识别（排除规则不误伤）', () async {
      final body = '山有木兮木有枝，心悦君兮君不知。' * 12;
      final file = await writeBook('dunhao.txt', [
        '1、风起\n$body',
        '2、云涌\n$body',
      ].join('\n'));
      expect(titles(await scan(file)), hasLength(2),
          reason: '实际: ${titles(await scan(file))}');
    });

    test('含省略号但不以省略号结尾的真标题仍被识别', () async {
      final body = '山有木兮木有枝，心悦君兮君不知。' * 12;
      // 缩减自真实样本：===第299章 我爹说了……（万更求订阅月票）===
      final file = await writeBook('mid_ellipsis.txt', [
        '===第299章 我爹说了……（万更求订阅月票）===',
        body,
        '===第300章 大结局===',
        body,
      ].join('\n'));
      final t = titles(await scan(file));
      expect(t, contains('===第299章 我爹说了……（万更求订阅月票）==='),
          reason: '排除规则只针对省略号结尾，不误伤中间含省略号的标题');
      expect(t, contains('===第300章 大结局==='));
    });

    test('省略号结尾：正文列举被拒，真标题按正则判定接受', () async {
      final body = '山有木兮木有枝，心悦君兮君不知。' * 12;
      final file = await writeBook('tail_ellipsis.txt', [
        '第一章 甲\n$body',
        '第三章 未完待续……\n$body',
        '第四章 丙\n$body',
        '74、75……\n$body',
      ].join('\n'));
      final t = titles(await scan(file));
      // 识别层不再有独立的省略号过滤：「第X章 …」结构词命中目录风格
      // 正则即接受（真实书样本 ===第299章 我爹说了……（万更求订阅月票）===
      // 同理）；数字列举由数字序号正则自带的省略号尾排除拦截。
      expect(t, contains('第三章 未完待续……'));
      expect(t, containsAll(['第一章 甲', '第四章 丙']));
      expect(t, isNot(contains('74、75……')));
    });
  });
}
