import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/page_entities/text_char.dart';
import 'package:legado_windows/ui/reader/page_entities/text_line.dart';
import 'package:legado_windows/ui/reader/page_entities/text_page.dart';
import 'package:legado_windows/ui/reader/tts_page_tracker.dart';

/// ⑦-9 抽出 TtsPageTracker 时钉住的行为。
/// 现状测试：锁住抽取前 read_page.dart 里 `_syncReaderPageWithTts` 的表现。
void main() {
  TextLine line(String text) => TextLine(
        chars: text.split('').map((c) => TextChar(char: c)).toList(),
      );

  /// 造一页，每行一句。`pageText` 是各行用 `\n` 连起来。
  TextPage page(List<String> lines, {int startOffset = 0, int index = 0}) =>
      TextPage(
        lines: lines.map(line).toList(),
        pageIndex: index,
        chapterIndex: 0,
        startOffset: startOffset,
      );

  /// 3 页，每页 2 句，起始偏移 0 / 100 / 200。
  List<TextPage> threePages() => [
        page(['第一句', '第二句'], startOffset: 0, index: 0),
        page(['第三句', '第四句'], startOffset: 100, index: 1),
        page(['第五句', '第六句'], startOffset: 200, index: 2),
      ];

  const sixSentences = ['第一句', '第二句', '第三句', '第四句', '第五句', '第六句'];

  /// 默认换算：偏移 0/100/200 → 页 0/1/2。
  int resolve(int offset) => offset ~/ 100;

  int? ask(
    TtsPageTracker tracker, {
    required List<TextPage> pages,
    required List<String> sentences,
    required int sentenceIndex,
    required int currentPageIndex,
    int Function(int)? resolveStartPage,
  }) {
    return tracker.pageForCurrentSentence(
      pages: pages,
      sentences: sentences,
      currentSentenceIndex: sentenceIndex,
      currentPageIndex: currentPageIndex,
      resolveStartPage: resolveStartPage ?? resolve,
    );
  }

  group('跟随停用的情况', () {
    test('没 beginFrom 过：一律不翻页', () {
      final tracker = TtsPageTracker();
      expect(tracker.startOffset, isNull);
      expect(
        ask(tracker,
            pages: threePages(),
            sentences: sixSentences,
            sentenceIndex: 2,
            currentPageIndex: 0),
        isNull,
      );
    });

    test('beginFrom(null)：跟随整体停用', () {
      final tracker = TtsPageTracker()..beginFrom(null);
      expect(
        ask(tracker,
            pages: threePages(),
            sentences: sixSentences,
            sentenceIndex: 2,
            currentPageIndex: 0),
        isNull,
      );
    });

    test('分页为空 / 句子为空：不翻页，也不调换算回调', () {
      final tracker = TtsPageTracker()..beginFrom(0);
      var resolveCalls = 0;
      int counting(int offset) {
        resolveCalls++;
        return resolve(offset);
      }

      expect(
        ask(tracker,
            pages: const [],
            sentences: sixSentences,
            sentenceIndex: 1,
            currentPageIndex: 0,
            resolveStartPage: counting),
        isNull,
      );
      expect(
        ask(tracker,
            pages: threePages(),
            sentences: const [],
            sentenceIndex: 1,
            currentPageIndex: 0,
            resolveStartPage: counting),
        isNull,
      );
      expect(resolveCalls, 0);
    });
  });

  group('句子换算成页码', () {
    test('从第 0 页起读：句子落到各自所在页', () {
      final tracker = TtsPageTracker()..beginFrom(0);
      final pages = threePages();

      // 第 3 句（index 2）在第 1 页
      expect(
        ask(tracker,
            pages: pages,
            sentences: sixSentences,
            sentenceIndex: 2,
            currentPageIndex: 0),
        1,
      );
      // 第 5 句（index 4）在第 2 页
      expect(
        ask(tracker,
            pages: pages,
            sentences: sixSentences,
            sentenceIndex: 4,
            currentPageIndex: 1),
        2,
      );
    });

    test('从第 1 页起读：页码是绝对的，不是相对起始页', () {
      final tracker = TtsPageTracker()..beginFrom(100);
      final pages = threePages();
      // 从第 1 页起读时朗读文本只有第 3-6 句，index 0 对应第 3 句、在第 1 页
      final sentences = sixSentences.sublist(2);

      expect(
        ask(tracker,
            pages: pages,
            sentences: sentences,
            sentenceIndex: 2,
            currentPageIndex: 1),
        2,
      );
    });

    test('目标页就是当前页：返回 null，不做无谓翻页', () {
      final tracker = TtsPageTracker()..beginFrom(0);
      final pages = threePages();

      expect(
        ask(tracker,
            pages: pages,
            sentences: sixSentences,
            sentenceIndex: 0,
            currentPageIndex: 0),
        isNull,
      );
    });

    test('句子序号越界或为负：返回 null', () {
      final tracker = TtsPageTracker()..beginFrom(0);
      final pages = threePages();

      expect(
        ask(tracker,
            pages: pages,
            sentences: sixSentences,
            sentenceIndex: -1,
            currentPageIndex: 0),
        isNull,
      );
      expect(
        ask(tracker,
            pages: pages,
            sentences: sixSentences,
            sentenceIndex: 99,
            currentPageIndex: 0),
        isNull,
      );
    });

    test('同一句重复回调：只认第一次', () {
      final tracker = TtsPageTracker()..beginFrom(0);
      final pages = threePages();

      expect(
        ask(tracker,
            pages: pages,
            sentences: sixSentences,
            sentenceIndex: 2,
            currentPageIndex: 0),
        1,
      );
      // 引擎重复报同一句：即使当前页码还没跟上也不再返回
      expect(
        ask(tracker,
            pages: pages,
            sentences: sixSentences,
            sentenceIndex: 2,
            currentPageIndex: 0),
        isNull,
      );
    });

    test('句子比页多时全部落在唯一那一页，不越界', () {
      final tracker = TtsPageTracker()..beginFrom(0);
      final onePage = [page(['第一句', '第二句'], startOffset: 0)];

      // 代码里对目标页码做了 clamp。按 TtsPageSync 的契约（返回值不超过
      // pageTexts.length - 1）这个 clamp 够不到，属跨模块防御，留着不删。
      // 这条测试验的是「句子多于页时不抛越界」，不是 clamp 本身。
      for (var i = 0; i < sixSentences.length; i++) {
        expect(
          ask(tracker,
              pages: onePage,
              sentences: sixSentences,
              sentenceIndex: i,
              currentPageIndex: 0,
              resolveStartPage: (_) => 0),
          isNull,
          reason: '第 $i 句：只有一页，不该翻页',
        );
      }
    });
  });

  group('映射缓存', () {
    test('同一对分页与句子只算一次映射', () {
      final tracker = TtsPageTracker()..beginFrom(0);
      final pages = threePages();
      var resolveCalls = 0;
      int counting(int offset) {
        resolveCalls++;
        return resolve(offset);
      }

      for (var i = 0; i < 6; i++) {
        ask(tracker,
            pages: pages,
            sentences: sixSentences,
            sentenceIndex: i,
            currentPageIndex: 0,
            resolveStartPage: counting);
      }
      expect(resolveCalls, 1);
    });

    test('分页换了实例就重算——内容一样也重算', () {
      final tracker = TtsPageTracker()..beginFrom(0);
      var resolveCalls = 0;
      int counting(int offset) {
        resolveCalls++;
        return resolve(offset);
      }

      ask(tracker,
          pages: threePages(),
          sentences: sixSentences,
          sentenceIndex: 1,
          currentPageIndex: 0,
          resolveStartPage: counting);
      // threePages() 每次造新 List，内容相同但实例不同：重排后页边界可能变，
      // 必须重算，这是刻意用 identical 比对的结果。
      ask(tracker,
          pages: threePages(),
          sentences: sixSentences,
          sentenceIndex: 1,
          currentPageIndex: 0,
          resolveStartPage: counting);
      expect(resolveCalls, 2);
    });

    test('句子列表换了实例就重算', () {
      final tracker = TtsPageTracker()..beginFrom(0);
      final pages = threePages();
      var resolveCalls = 0;
      int counting(int offset) {
        resolveCalls++;
        return resolve(offset);
      }

      ask(tracker,
          pages: pages,
          sentences: sixSentences,
          sentenceIndex: 1,
          currentPageIndex: 0,
          resolveStartPage: counting);
      ask(tracker,
          pages: pages,
          sentences: List<String>.of(sixSentences),
          sentenceIndex: 1,
          currentPageIndex: 0,
          resolveStartPage: counting);
      expect(resolveCalls, 2);
    });

    test('重算映射后同一句能再次生效', () {
      final tracker = TtsPageTracker()..beginFrom(0);

      expect(
        ask(tracker,
            pages: threePages(),
            sentences: sixSentences,
            sentenceIndex: 2,
            currentPageIndex: 0),
        1,
      );
      // 分页重排（新实例）后，同一句应该重新给出目标页，
      // 否则重排后正文会停在旧页不动
      expect(
        ask(tracker,
            pages: threePages(),
            sentences: sixSentences,
            sentenceIndex: 2,
            currentPageIndex: 0),
        1,
      );
    });

    test('beginFrom 重置去重状态', () {
      final tracker = TtsPageTracker()..beginFrom(0);
      final pages = threePages();

      expect(
        ask(tracker,
            pages: pages,
            sentences: sixSentences,
            sentenceIndex: 2,
            currentPageIndex: 0),
        1,
      );
      tracker.beginFrom(0);
      expect(tracker.startOffset, 0);
      expect(
        ask(tracker,
            pages: pages,
            sentences: sixSentences,
            sentenceIndex: 2,
            currentPageIndex: 0),
        1,
      );
    });
  });

  group('换章自动续读', () {
    test('默认不续读', () {
      expect(TtsPageTracker().takeAutoStartRequest(), isFalse);
    });

    test('置位后取一次为真，第二次为假', () {
      final tracker = TtsPageTracker()..requestAutoStartAfterChapterLoad();
      expect(tracker.takeAutoStartRequest(), isTrue);
      expect(tracker.takeAutoStartRequest(), isFalse);
    });

    test('重复置位不累积', () {
      final tracker = TtsPageTracker()
        ..requestAutoStartAfterChapterLoad()
        ..requestAutoStartAfterChapterLoad();
      expect(tracker.takeAutoStartRequest(), isTrue);
      expect(tracker.takeAutoStartRequest(), isFalse);
    });

    test('beginFrom 不碰续读意图', () {
      // 续读的顺序是：置位 → 切章 → 加载正文 → 启动朗读 → beginFrom。
      // 如果 beginFrom 清了意图，顺序没问题；但反过来若某天 beginFrom 提前到
      // 切章途中，清掉意图就会静默丢掉续读。这两件事本来无关，钉住。
      final tracker = TtsPageTracker()..requestAutoStartAfterChapterLoad();
      tracker.beginFrom(100);
      expect(tracker.takeAutoStartRequest(), isTrue);
    });
  });
}
