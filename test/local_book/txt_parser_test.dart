import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

void main() {
  late File sampleFile;

  setUpAll(() async {
    sampleFile = File('test/fixtures/sample_chapters.txt');
    if (!await sampleFile.exists()) {
      fail('测试样本文件不存在: test/fixtures/sample_chapters.txt');
    }
  });

  group('fullScanChapters - 章节识别准确率', () {
    late List<ChapterOffset> chapters;

    setUpAll(() async {
      chapters = await TxtParser.fullScanChapters(sampleFile.path);
    });

    test('应识别出正确数量的章节', () {
      // 样本文件中应被识别的章节标题：
      //  1. 第一卷 风起云涌
      //  2. 第一章 初入江湖
      //  3. 第二章 客栈风波
      //  4. 第三章 剑出鞘
      //  5. 第一百零三章 封星诀
      //  6. 第一百零四章 暗流涌动
      //  7. ===第1014章 最终决战===
      //  7.5 第二十五章！天命难违（含！真标题，正则命中即接受）
      //  8. Chapter 1 The Beginning
      //  9. Chapter 2 The Journey
      // 10. 序章
      // 11. 楔子
      // 12. 番外 少年时光
      // 13. 卷二 剑指苍穹
      // 14. 第十五集 万剑归宗
      // 15. 【卷名】第二十章 逆转乾坤
      // 16. 第二十二话 天命难违
      // 17. 后记
      expect(chapters.length, 19,
        reason: '18 个识别标题之前的实际文字应保留为独立前言');
      expect(chapters.first.title, '前言');
      expect(chapters.first.isVolume, isFalse);
      expect(chapters.skip(1).map((c) => c.title), [
        '第一卷 风起云涌', '第一章 初入江湖', '第二章 客栈风波', '第三章 剑出鞘',
        '第一百零三章 封星诀', '第一百零四章 暗流涌动', '===第1014章 最终决战===',
        'Chapter 1 The Beginning', 'Chapter 2 The Journey',
        '序章', '楔子', '番外 少年时光', '卷二 剑指苍穹', '第十五集 万剑归宗',
        '【卷名】第二十章 逆转乾坤', '第二十二话 天命难违', '第二十五章！天命难违', '后记',
      ]);
    });

    test('首标题前的样本文字可完整读取', () async {
      final content = await TxtParser.readChapterContent(
        sampleFile.path, chapters.first, encoding: TextEncodingType.utf8,
      );
      expect(content, contains('本书由xxx整理'));
      expect(content, contains('更多精彩小说请访问www.example.com'));
      expect(content, isNot(contains('第一卷 风起云涌')));
      expect(chapters.first.endByte, chapters[1].startByte);
    });

    test('基本格式：第X章', () {
      final titles = chapters.map((c) => c.title).toList();
      expect(titles, contains('第一章 初入江湖'));
      expect(titles, contains('第二章 客栈风波'));
      expect(titles, contains('第三章 剑出鞘'));
    });

    test('中文数字：第一百零三章', () {
      final titles = chapters.map((c) => c.title).toList();
      expect(titles, contains('第一百零三章 封星诀'));
      expect(titles, contains('第一百零四章 暗流涌动'));
    });

    test('符号分隔格式：===第X章===', () {
      final titles = chapters.map((c) => c.title).toList();
      // 1014 没有中文标点，应被识别
      expect(titles, contains('===第1014章 最终决战==='),
        reason: '不含中文标点的符号格式应被识别');
    });

    test('感叹号标题：正则命中即接受，不再被标点过滤否决', () {
      final titles = chapters.map((c) => c.title).toList();
      expect(titles, contains('第二十五章！天命难违'),
        reason: '含！的真标题应被识别（识别层无标点过滤）');
    });

    test('英文章节：Chapter N', () {
      final titles = chapters.map((c) => c.title).toList();
      expect(titles, contains('Chapter 1 The Beginning'));
      expect(titles, contains('Chapter 2 The Journey'));
    });

    test('特殊词汇：序章、楔子、番外、后记', () {
      final titles = chapters.map((c) => c.title).toList();
      expect(titles, contains('序章'));
      expect(titles, contains('楔子'));
      expect(titles, contains('番外 少年时光'));
      expect(titles, contains('后记'));
    });

    test('卷/集/话格式', () {
      final titles = chapters.map((c) => c.title).toList();
      expect(titles, contains('第一卷 风起云涌'));
      expect(titles, contains('卷二 剑指苍穹'));
      expect(titles, contains('第十五集 万剑归宗'));
      expect(titles, contains('第二十二话 天命难违'));
    });

    test('括号格式：【卷名】第X章', () {
      final titles = chapters.map((c) => c.title).toList();
      expect(titles, contains('【卷名】第二十章 逆转乾坤'));
    });

    test('不应被识别为章节的行', () {
      final titles = chapters.map((c) => c.title).toList();

      // 关键词排除
      expect(titles, isNot(contains('参考文献如下：《xxx》《yyy》《zzz》')),
        reason: '含"参考"应被关键词过滤');
      expect(titles, isNot(contains('参见第三章相关内容')),
        reason: '含"参见"应被关键词过滤');
      expect(titles, isNot(contains('备注：本文纯属虚构')),
        reason: '含"备注"应被关键词过滤');
      expect(titles, isNot(contains('标签：武侠 仙侠 玄幻')),
        reason: '含"标签"应被关键词过滤');
      expect(titles, isNot(contains('搜索更多相关内容请访问网站')),
        reason: '含"搜索"应被关键词过滤');
      expect(titles, isNot(contains('收藏本书方便下次阅读')),
        reason: '含"收藏"应被关键词过滤');

      // 标点排除
      expect(titles, isNot(contains('他说道："你来了。"然后转身离去。')),
        reason: '含"。"应被标点过滤');
      expect(titles, isNot(contains('你来了，我等你很久了。')),
        reason: '含"，"应被标点过滤');
      expect(titles, isNot(contains('这是测试感叹号的行！看看会不会被误识别。')),
        reason: '含"！"和"。"应被标点过滤');
      expect(titles, isNot(contains('这是测试问号的行？看看会不会被误识别。')),
        reason: '含"？"和"。"应被标点过滤');

      // 长度过滤
      expect(titles, isNot(contains('ab')),
        reason: '长度 < 3 应被过滤');

      // 普通正文
      expect(titles, isNot(contains('这是一个普通的段落，没有任何章节特征。少年走在路上，看到了一个老人。')),
        reason: '普通正文段落不应被识别');
    });

    test('章节顺序应与文件中的出现顺序一致', () {
      final titles = chapters.map((c) => c.title).toList();
      final idx1 = titles.indexOf('第一章 初入江湖');
      final idx2 = titles.indexOf('第二章 客栈风波');
      final idx3 = titles.indexOf('第三章 剑出鞘');
      expect(idx1, lessThan(idx2));
      expect(idx2, lessThan(idx3));
    });

    test('章节偏移量应合理（startByte < endByte）', () {
      for (final ch in chapters) {
        expect(ch.startByte, lessThan(ch.endByte),
          reason: '${ch.title}: startByte 应小于 endByte');
      }
    });
  });

  group('quickScanFirstChapter - 快速扫描', () {
    test('首屏应保留第一个章节标题前的文字', () async {
      final result = await TxtParser.quickScanFirstChapter(sampleFile.path, scanBytes: 2000);
      expect(result, isNotNull);
      expect(result!.title, '前言');
      expect(result.startByte, 0);
      final content = await TxtParser.readChapterContent(
        sampleFile.path, result, encoding: TextEncodingType.utf8,
      );
      expect(content, contains('本书由xxx整理'));
      expect(content, isNot(contains('第一卷 风起云涌')));
    });
  });

  group('fullScanChapters - 用户自定义规则', () {
    test('extraPatterns 应能匹配自定义格式', () async {
      // 创建包含自定义格式的临时文件
      final tmpDir = Directory.systemTemp;
      final tmpFile = File('${tmpDir.path}/test_custom_pattern.txt');
      await tmpFile.writeAsString('''
楔子

第一章 标准章节

CUSTOM-001 自定义格式标题

这是一段正文内容。

CUSTOM-002 另一个自定义标题

更多正文。
''');

      try {
        final chapters = await TxtParser.fullScanChapters(
          tmpFile.path,
          extraPatterns: [r'^CUSTOM-\d+\s+.+'],
        );
        final titles = chapters.map((c) => c.title).toList();
        expect(titles, contains('CUSTOM-001 自定义格式标题'),
          reason: 'extraPatterns 应能匹配自定义格式');
        expect(titles, contains('CUSTOM-002 另一个自定义标题'),
          reason: 'extraPatterns 应能匹配自定义格式');
      } finally {
        await tmpFile.delete();
      }
    });
  });
}
