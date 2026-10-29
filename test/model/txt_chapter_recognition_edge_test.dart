import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

/// TXT 章节识别边界测试（隔离临时目录，不触碰真实用户数据）。
///
/// 每个用例走真实的 fullScanChapters 全链路（切行 → 卷/章判定 → 300 字节
/// 近距合并 → 兜底切分）。断言的是**当前实现的实际行为**；标注「缺口」
/// 的是待修复项，修复后应同步改断言。
///
/// 注意：本文件所有扫描都显式传 encoding=utf8——编码检测自身的缺陷
/// （4096 截断相位敏感等）由 txt_encoding_detection_test.dart 单独固化，
/// 两个维度不混测。
void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('chapter_edge_test_');
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  Future<File> writeBook(String name, String content,
      {bool useLf = true}) async {
    final normalized = useLf ? content : content.replaceAll('\n', '\r\n');
    final file = File('${tempDir.path}${Platform.pathSeparator}$name');
    await file.writeAsString(normalized, encoding: utf8);
    return file;
  }

  Future<List<ChapterOffset>> scan(File file,
      {List<String> extraPatterns = const []}) {
    // 显式指定 utf8：把「章节识别」与「编码检测缺陷」（见
    // txt_encoding_detection_test.dart）解耦，本文件只验证识别逻辑本身。
    return TxtParser.fullScanChapters(file.path,
        extraPatterns: extraPatterns, encoding: TextEncodingType.utf8);
  }

  List<String> chapterTitles(List<ChapterOffset> offsets) =>
      offsets.where((o) => !o.isVolume).map((o) => o.title).toList();

  group('应识别的常见标题格式（正文 >300 字节避免近距合并）', () {
    test('中文章节号 + 各单位字（章/节/回/卷/集/篇）', () async {
      final body = '山有木兮木有枝，心悦君兮君不知。' * 18; // ≈870 字节
      final file = await writeBook('units.txt', [
        '第一章 初入江湖\n$body',
        '第1节 风起\n$body',
        '第一回 亮相\n$body',
        '第2集 登场\n$body',
        '第3篇 独白\n$body',
      ].join('\n'));
      final titles = chapterTitles(await scan(file));
      expect(titles, containsAll([
        '第一章 初入江湖',
        '第1节 风起',
        '第一回 亮相',
        '第2集 登场',
        '第3篇 独白',
      ]), reason: '实际: $titles');
    });

    test('阿拉伯数字 + 前导零 + 中文数字', () async {
      final body = '山有木兮木有枝，心悦君兮君不知。' * 18;
      final file = await writeBook('digits.txt', [
        '第1章 初入江湖\n$body',
        '第001章 崭露头角\n$body',
        '第一百零三章 江湖夜雨\n$body',
      ].join('\n'));
      final titles = chapterTitles(await scan(file));
      expect(titles, containsAll(['第1章 初入江湖', '第001章 崭露头角']),
          reason: '实际: $titles');
    });

    test('数字分隔符风格：1. / 001 空格 / 1、', () async {
      final body = '山有木兮木有枝，心悦君兮君不知。' * 18;
      final file = await writeBook('separator.txt', [
        '1. 初入江湖\n$body',
        '001 崭露头角\n$body',
        '1、风起\n$body',
      ].join('\n'));
      final titles = chapterTitles(await scan(file));
      expect(titles, hasLength(3), reason: '实际: $titles');
    });

    test('英文章节标题', () async {
      final body =
          'It was the best of times, it was the worst of times. ' * 18;
      final file = await writeBook('english.txt', [
        'Chapter 1: Beginning\n$body',
        'Chapter 12 The Beginning\n$body',
      ].join('\n'));
      final titles = chapterTitles(await scan(file));
      expect(titles, hasLength(2), reason: '实际: $titles');
    });

    test('全角空格缩进 + LF/CRLF 换行', () async {
      final lf = await writeBook('crlf_lf.txt', '　　第一章 缩进标题\n正文\n',
          useLf: true);
      final crlf = await writeBook('crlf.txt', '第一章 缩进标题\n正文\n',
          useLf: false);
      expect(chapterTitles(await scan(lf)), hasLength(1));
      expect(chapterTitles(await scan(crlf)), hasLength(1),
          reason: 'CRLF 应与 LF 等价');
    });
  });

  group('不应识别的正文行', () {
    test('句中「第一章」不再被兜底模式误判为章节（缺口已闭合）', () async {
      final file = await writeBook('body.txt', [
        '2013',
        '这一年的故事从这里开始',
        '他说第一章写完了明天继续',
        '回到屋里他翻开那本旧书第一章的内容早已泛黄春秋交替岁月无声',
      ].join('\n'));
      final offsets = await scan(file);
      // 旧兜底「^.{0,8}(章|卷|篇)[^。，；：]*$」允许行首 0-8 字符前缀后
      // 出现章/卷/篇就整行命中；该条已删除，兜底收紧为行首锚定的
      // 「第X章」结构词且排除黏连动词字，正文陈述句不再被捡走。
      expect(
        chapterTitles(offsets),
        isNot(contains('他说第一章写完了明天继续')),
        reason: '正文陈述句不应被识别（实际: ${offsets.map((o) => o.title)}）',
      );
    });
  });

  group('当前实现的已知缺口（记录行为）', () {
    test('全角数字「第１章」可识别', () async {
      // 修复前：字符类只有半角 \d，全角数字标题识别不出。
      // 修复后：全角 ０-９（及〇）已加入全部章节号字符类。
      final body = '山有木兮木有枝，心悦君兮君不知。' * 18; // ≈470 字节
      final file = await writeBook('fullwidth.txt', [
        '第１章 初入江湖\n$body',
        '第２０章 崭露头角\n$body',
      ].join('\n'));
      final titles = chapterTitles(await scan(file));
      expect(titles, containsAll(['第１章 初入江湖', '第２０章 崭露头角']),
          reason: '全角数字已加入字符类（实际: $titles）');
    });

    test('以「正文」开头的正文段落不再被误判为章节', () async {
      // 修复前：目录风格模式含裸「正文」替代项，与上一章间距 >300 字节
      // （躲开近距合并）时，任何以「正文」开头且不含句读的段落行都成为
      // 伪章节。修复后：「正文」后必须紧跟行尾/空白/特定标点才命中，
      // 「正文内容…」这类正文段落不再匹配。
      final body = '山有木兮木有枝，心悦君兮君不知。' * 18;
      final file = await writeBook(
          'zhengwen.txt', '第一章 甲\n$body\n正文内容从这里开始讲起\n$body\n');
      final titles = chapterTitles(await scan(file));
      expect(
        titles,
        ['第一章 甲'],
        reason: '正文段落不再成为伪章节（实际: $titles）',
      );
    });

    test('【缺口】以「第X章」开头的正文陈述句被当作章节标题（前缀匹配）', () async {
      // 模式 1 是 hasMatch 前缀匹配，不要求单位字后结束。修复范围外的
      // 已知缺口（兜底/目录风格模式未覆盖此场景），保留记录不改行为。
      final file = await writeBook('statement.txt',
          '第一章的内容很有趣\n${'山有木兮' * 60}\n');
      final titles = chapterTitles(await scan(file));
      expect(titles.map((t) => t.startsWith('第一章')), contains(isTrue),
          reason: '缺口记录：正文陈述句被误判（实际: $titles）');
    });
  });

  group('退化输入', () {
    test('空文件 → 单个「全文」章节', () async {
      final file =
          File('${tempDir.path}${Platform.pathSeparator}empty.txt');
      await file.writeAsString('');
      final offsets = await scan(file);
      expect(offsets, hasLength(1));
      expect(offsets.first.title, '全文');
    });

    test('仅空白文件 → 不产生伪章节', () async {
      final file =
          File('${tempDir.path}${Platform.pathSeparator}blank.txt');
      await file.writeAsString('\n\n　　\n  \n');
      final offsets = await scan(file);
      expect(offsets, hasLength(1), reason: '实际: ${offsets.map((o) => o.title)}');
    });

    test('无章节标记的纯文本 → 等长兜底切分', () async {
      final body = '这是正文段落，没有章节标题。' * 800; // ≈26MB？否：800×14字 ≈ 33KB
      final file = await writeBook('plain.txt', '$body\n');
      final offsets = await scan(file);
      expect(offsets.length, greaterThan(1),
          reason: '长文本应等长切分成多章而非单章（实际 ${offsets.length} 章）');
      expect(offsets.length, lessThan(20), reason: '5000 字/章的兜底粒度');
    });

    test('异常长行（1 万字符）不拖垮扫描', () async {
      final file =
          await writeBook('longline.txt', '第一章 标题\n${'很' * 10000}\n');
      final stopwatch = Stopwatch()..start();
      final offsets = await scan(file);
      stopwatch.stop();
      expect(chapterTitles(offsets), hasLength(1),
          reason: '实际: ${offsets.map((o) => o.title)}');
      expect(stopwatch.elapsedMilliseconds, lessThan(5000),
          reason: '耗时 ${stopwatch.elapsedMilliseconds}ms');
    });

    test('大量重复结构章节（50 章 × 约 1.6KB 正文）全部保留', () async {
      final body = '山有木兮木有枝，心悦君兮君不知。' * 50; // ≈1.6KB
      final buffer = StringBuffer('第1章 重复的结构\n$body\n');
      for (var i = 1; i < 50; i++) {
        buffer.writeln('第${i + 1}章 重复的结构');
        buffer.writeln(body);
      }
      final file = await writeBook('repeat.txt', buffer.toString());
      final titles = chapterTitles(await scan(file));
      expect(titles, hasLength(50),
          reason: '实际 ${titles.length} 章: ${titles.take(5)}');
    });
  });

  group('用户自定义规则路径', () {
    test('自定义规则命中时生效；未命中行回退基础内置规则', () async {
      final body = '山有木兮木有枝，心悦君兮君不知。' * 18;
      final file = await writeBook('custom.txt', [
        '◇第一节 甲\n$body',
        '◇第二节 乙\n$body',
        '第一章 内置格式\n$body',
      ].join('\n'));

      final withRule = await scan(file, extraPatterns: [r'^◇第.{1,6}节']);
      expect(chapterTitles(withRule), containsAll(['◇第一节 甲', '◇第二节 乙']),
          reason: '自定义规则应命中（实际: ${chapterTitles(withRule)}）');
      expect(chapterTitles(withRule), contains('第一章 内置格式'),
          reason: '基础规则兜底应保留');
    });

    test('无匹配时回退等长切分，不产生空目录', () async {
      final file = await writeBook('nomatch.txt', '正文一\n正文二\n正文三\n');
      final withRule = await scan(file, extraPatterns: [r'^完全不会匹配的格式$']);
      expect(withRule, hasLength(1), reason: '等长兜底（短文本）或空——不允许崩溃');
    });
  });
}
