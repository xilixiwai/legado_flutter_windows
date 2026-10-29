import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

/// 章节识别职责边界：正则命中即接受，识别层不再有独立的标点/长度/
/// 关键词过滤。样本取自《万族之劫》真实数据的实测结论。
///
/// 「通用规则」文本与 BookTocRuleDao 内置种子保持一致（v4 收紧版）。
void main() {
  const genericRule =
      r'^[^\u4e00-\u9fa5]{0,2}(?:(?:[引楔]子|[引序前]言|[序终]章|扉页|卷首语|后记|尾声|番外)(?![，。])|={2,4}|第\s{0,4}[\d０-９〇零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟]+?\s{0,4}(?:章|节(?!课)|卷|页[、 　]|集(?![合和])|部(?![分是门落])|篇(?!张))(?![的着了是在地和与把就又])).{0,38}$|^[^\u4e00-\u9fa5]{0,2}[\d０-９零一二两三四五六七八九十百千万壹贰叁肆伍陆柒捌玖拾佰仟a-z]{1,8}[、. 　][^…]{1,20}$';

  Future<List<String>> scan(List<String> lines, {List<String>? rules}) async {
    final file = File(
      '${Directory.systemTemp.path}/boundary_${DateTime.now().microsecondsSinceEpoch}.txt',
    );
    await file.writeAsString('${lines.join('\n')}\n');
    try {
      final chapters = await TxtParser.fullScanChapters(
        file.path,
        extraPatterns: rules ?? const [],
      );
      return chapters.map((c) => c.title).toList();
    } finally {
      await file.delete();
    }
  }

  group('正例：正则命中即接受（含标点标题）', () {
    final positives = <String, List<String>>{
      '等号壳普通标题': ['===第1章 父子==='],
      '等号壳含叹号': ['===第27章 镇定！==='],
      '等号壳含问号': ['===第88章 你敢？==='],
      '等号壳标题本体含逗号': ['===第67章 突袭，反杀==='],
      '等号壳括号注记': ['===第100章 月考，养性（两万更求订阅求月票）==='],
      '等号壳省略号本体': ['===第299章 我爹说了……（万更求订阅月票）==='],
      '书名号壳': ['【第一章 决战！】'],
      '裸章节标题': ['第1章 初入江湖'],
      '黏连标题': ['第一章风起云涌'],
      '数字序号': ['1、风起'],
      '作者感言分节（等号壳）': ['===感谢支持，2月份你们最帅！==='],
      'Chapter': ['Chapter 5 The Beginning'],
      '短特殊标题': ['序章', '楔子', '番外'],
    };

    for (final entry in positives.entries) {
      for (final line in entry.value) {
        test('${entry.key}: $line（无规则=内置）', () async {
          // 单行文件；若未识别会落入等长兜底（标题“第 1 章”），
          // contains 断言能区分“识别出该行”与“兜底”
          final titles = await scan([line]);
          expect(titles, contains(line), reason: '应识别: $line');
        });
        test('${entry.key}: $line（用户规则=通用规则）', () async {
          final titles = await scan([line], rules: [genericRule]);
          expect(titles, contains(line), reason: '应识别: $line');
        });
      }
    }
  });

  group('反例：正文行不因零过滤混入（规则文本自带防误报）', () {
    final negatives = <String>[
      '中部混乱之地，妖族联军出动，威逼西部防线！',
      '74、75……',
      '1，代表敌夏派。',
      '30，50',
      '玄九、玄十七、地十八、黄九。',
      '扉页，简单介绍了一下情况。',
      '苏宇见他前言不搭后语的，知道他大概真的累了。',
      '《雷元刀》第一篇，千钧篇！',
      '五分钟后，第一篇读完了。',
      '第三章的比试马上就要开始了，苏宇看着手中的长刀。',
      '感谢小西瓜2c、╲\\＂馫灬、山坡上的小牛掌门打赏。',
      '今年快到尾声了，他都没提这茬。',
      '插一句，我最近在用的看书app， \\app \\ 书源多，书籍全，更新快！',
    ];

    for (final line in negatives) {
      test('拒绝: $line（内置）', () async {
        final titles = await scan([line]);
        // 未识别时文件落入等长兜底，标题是“第 1 章”而非正文行本身
        expect(titles, isNot(contains(line)), reason: '正文行不应被识别为章节');
      });
      test('拒绝: $line（通用规则）', () async {
        final titles = await scan([line], rules: [genericRule]);
        expect(titles, isNot(contains(line)), reason: '正文行不应被识别为章节');
      });
    }
  });

  group('职责边界：用户规则命中不受任何语义过滤否决', () {
    test('超长行命中用户规则仍被接受', () async {
      // 规则允许的长度由规则文本决定；识别层不再设 100 字上限
      final rule = r'^MARK-.{0,200}$';
      final long = 'MARK-${'长' * 60}';
      final titles = await scan([long], rules: [rule]);
      expect(titles, contains(long));
    });

    test('含全部句读的行命中用户规则仍被接受', () async {
      final rule = r'^NOTE-.+$';
      final line = 'NOTE-他说：\"走吧。，！？……\"';
      final titles = await scan([line], rules: [rule]);
      expect(titles, contains(line));
    });

    test('用户规则未命中时内置兜底仍然生效', () async {
      // 用户规则只认 CUSTOM，兜底应接住"第1章"
      final titles = await scan(
        ['第1章 初入江湖'],
        rules: [r'^CUSTOM-.+$'],
      );
      expect(titles, contains('第1章 初入江湖'));
    });
  });

  group('真实书回归样本：同书两种配置都应零伪行', () {
    test('混合样本批量识别', () async {
      // 标题行之间垫正文，模拟真实章节间距（避免近距合并干扰）
      final body = List.filled(6, '这是正文内容，用来拉开章节之间的字节距离。');
      List<String> book(List<String> heads) {
        final out = <String>[];
        for (final h in heads) {
          out.add(h);
          out.addAll(body);
        }
        return out;
      }

      final lines = book([
        '===第1章 父子===',
        '===第67章 突袭，反杀===',
        '===第27章 镇定！===',
        '===感谢支持，2月份你们最帅！===',
        '===完本感言===',
        '第1章 初入江湖',
        '1、风起',
        '序章',
        '中部混乱之地，妖族联军出动，威逼西部防线！',
        '74、75……',
        '扉页，简单介绍了一下情况。',
        '玄九、玄十七、地十八、黄九。',
      ]);
      final byBuiltin = await scan(lines);
      final byGeneric = await scan(lines, rules: [genericRule]);

      // 内置与用户规则两条路径的识别结论一致（quickInit/fullScan 共用判定）
      expect(byBuiltin.length, byGeneric.length,
          reason: '两配置识别数应一致：$byBuiltin vs $byGeneric');

      // 伪行一个都不允许出现
      for (final pseudo in [
        '中部混乱之地，妖族联军出动，威逼西部防线！',
        '74、75……',
        '扉页，简单介绍了一下情况。',
        '玄九、玄十七、地十八、黄九。',
      ]) {
        expect(byBuiltin, isNot(contains(pseudo)), reason: '伪行不应被识别');
        expect(byGeneric, isNot(contains(pseudo)), reason: '伪行不应被识别');
      }
      // 真标题一个都不能少
      for (final real in [
        '===第1章 父子===',
        '===第67章 突袭，反杀===',
        '===第27章 镇定！===',
      ]) {
        expect(byBuiltin, contains(real), reason: '真标题不应被过滤');
        expect(byGeneric, contains(real), reason: '真标题不应被过滤');
      }
    });
  });
}
