import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/bookmark.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/text_search_service.dart';
import 'package:legado_windows/ui/reader/reader_drawer.dart';

ChapterInfo localChapter(
  int index, {
  bool fallback = false,
  bool volume = false,
}) => ChapterInfo(
  title: '第${index + 1}章${index == 1 ? '（续2）' : ''}',
  startByte: index * 100,
  endByte: (index + 1) * 100,
  isFallback: fallback,
  isVolume: volume,
);

void main() {
  Future<void> pumpDrawer(
    WidgetTester tester, {
    List<dynamic> chapters = const [],
    bool scanning = false,
    double width = 320,
    double textScale = 1,
    ThemeMode themeMode = ThemeMode.light,
    int currentIndex = -1,
    List<Bookmark> bookmarks = const [],
    void Function(int)? onChapterTap,
    void Function(Bookmark)? onBookmarkTap,
    VoidCallback? onClose,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light(),
        darkTheme: ThemeData.dark(),
        themeMode: themeMode,
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: width,
                child: ReaderDrawer(
                  chapters: chapters,
                  isScanningChapters: scanning,
                  currentChapterIndex: currentIndex,
                  bookmarks: bookmarks,
                  onClose: onClose ?? () {},
                  onChapterTap: onChapterTap ?? (_) {},
                  onBookmarkTap: onBookmarkTap ?? (_) {},
                  onBookmarkDelete: (_) {},
                  initialSearchKeyword: '测试',
                  initialSearchResults: const [
                    SearchHit(
                      chapterIndex: 0,
                      chapterTitle: '搜索章节',
                      startOffset: 0,
                      endOffset: 2,
                      matchedText: '测试',
                      contextPreview: '测试结果',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (scanning) {
      await tester.pump(const Duration(milliseconds: 400));
    } else {
      await tester.pumpAndSettle();
    }
  }

  testWidgets('空目录不被误标为兜底，扫描状态优先显示当前数量', (tester) async {
    await pumpDrawer(tester);
    expect(find.text('目录概况'), findsOneWidget);
    expect(find.text('章节目录 · 暂无章节'), findsOneWidget);
    expect(find.textContaining('临时目录'), findsNothing);

    await pumpDrawer(tester, scanning: true);
    expect(find.text('正在扫描 · 当前 0 项'), findsOneWidget);
  });

  testWidgets('普通条目包含续段时按项计数，不冒充原书章节数', (tester) async {
    await pumpDrawer(tester, chapters: [localChapter(0), localChapter(1)]);
    expect(find.text('共 2 项'), findsOneWidget);
    expect(find.text('第2章（续2）'), findsOneWidget);
    expect(find.byTooltip('按当前目录条目统计，包含卷标题和拆分续段，不等同于原书章节数。'), findsOneWidget);
  });

  testWidgets('卷数从当前列表派生，条目总数包含卷标题', (tester) async {
    await pumpDrawer(
      tester,
      chapters: [
        localChapter(0, volume: true),
        localChapter(1),
        localChapter(2),
      ],
    );
    expect(find.text('共 3 项（1 卷）'), findsOneWidget);
  });

  testWidgets('兜底只认实际标记，混合目录和在线目录安全计数', (tester) async {
    await pumpDrawer(
      tester,
      chapters: [
        localChapter(0, fallback: true),
        localChapter(1, fallback: true),
      ],
    );
    expect(find.text('临时目录 · 共 2 段'), findsOneWidget);

    await pumpDrawer(
      tester,
      chapters: [localChapter(0, fallback: true), localChapter(1)],
    );
    expect(find.text('共 2 项'), findsOneWidget);

    await pumpDrawer(
      tester,
      chapters: const [
        BookChapter(
          url: 'test:1',
          title: '第 1 章',
          baseUrl: '',
          bookUrl: 'test:',
          index: 0,
        ),
      ],
    );
    expect(find.text('共 1 项'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('预览到完整目录及同长度换规则时无需重建抽屉即可更新', (tester) async {
    await pumpDrawer(tester, chapters: [localChapter(0)], scanning: true);
    expect(find.text('正在扫描 · 当前 1 项'), findsOneWidget);

    await pumpDrawer(tester, chapters: List.generate(8, localChapter));
    expect(find.text('共 8 项'), findsOneWidget);

    // 编码或规则重扫即使数量不变，标记变化也必须立即显示。
    await pumpDrawer(
      tester,
      chapters: List.generate(8, (i) => localChapter(i, fallback: true)),
    );
    expect(find.text('临时目录 · 共 8 段'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpDrawer(
      tester,
      chapters: List.generate(8, (i) => localChapter(i, fallback: true)),
    );
    expect(find.text('临时目录 · 共 8 段'), findsOneWidget);
  });

  testWidgets('数量行仅在目录页签显示，章节和书签回调保持原值', (tester) async {
    const bookmark = Bookmark(id: 1, bookUrl: 'test:', chapterName: '书签章节');
    int? tappedChapter;
    Bookmark? tappedBookmark;
    var closed = 0;
    await pumpDrawer(
      tester,
      chapters: [localChapter(0), localChapter(1)],
      bookmarks: [bookmark],
      onChapterTap: (index) => tappedChapter = index,
      onBookmarkTap: (value) => tappedBookmark = value,
      onClose: () => closed++,
    );
    expect(find.text('目录概况').hitTestable(), findsOneWidget);
    expect(find.text('共 2 项').hitTestable(), findsOneWidget);
    await tester.tap(find.text('第2章（续2）'));
    expect(tappedChapter, 1);
    expect(closed, 1);

    await tester.tap(find.text('书签'));
    await tester.pumpAndSettle();
    expect(find.text('目录概况').hitTestable(), findsNothing);
    expect(find.text('共 2 项').hitTestable(), findsNothing);
    await tester.tap(find.text('书签章节'));
    expect(tappedBookmark, same(bookmark));
    expect(closed, 2);

    await tester.tap(find.text('搜索'));
    await tester.pumpAndSettle();
    expect(find.text('目录概况').hitTestable(), findsNothing);
    expect(find.text('共 2 项').hitTestable(), findsNothing);
    expect(find.textContaining('测试结果', findRichText: true), findsWidgets);
    await tester.tap(find.text('目录'));
    await tester.pumpAndSettle();
    expect(find.text('目录概况').hitTestable(), findsOneWidget);
    expect(find.text('共 2 项').hitTestable(), findsOneWidget);
  });

  testWidgets('仅扫描文案更新不改变目录滚动位置和当前选择', (tester) async {
    final chapters = List.generate(100, localChapter);
    await pumpDrawer(
      tester,
      chapters: chapters,
      currentIndex: 3,
      scanning: true,
    );
    await tester.pump(const Duration(milliseconds: 400));
    final list = find
        .descendant(
          of: find.byType(ReaderDrawer),
          matching: find.byType(ListView),
        )
        .first;
    await tester.drag(list, const Offset(0, -700));
    await tester.pump(const Duration(milliseconds: 400));
    final controller = tester.widget<ListView>(list).controller!;
    final before = controller.offset;
    expect(before, greaterThan(0));

    await pumpDrawer(tester, chapters: chapters, currentIndex: 3);
    expect(controller.offset, before);
    expect(find.text('共 100 项'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  for (final width in [280.0, 320.0, 420.0]) {
    for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('$width 像素侧栏 / ${themeMode.name} / 200% 字体数量行不溢出', (
        tester,
      ) async {
        await pumpDrawer(
          tester,
          chapters: List.generate(20, (i) => localChapter(i, volume: i < 2)),
          width: width,
          textScale: 2,
          themeMode: themeMode,
        );
        final summary = find.text('共 20 项（2 卷）');
        final rect = tester.getRect(summary);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(width));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
