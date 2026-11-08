import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/page_entities/page_flip_style.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/page_entities/text_char.dart';
import 'package:legado_windows/ui/reader/page_entities/text_line.dart';
import 'package:legado_windows/ui/reader/page_entities/text_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';

const target = 'Text/notes.xhtml#note';

TextPage page(int index, {int count = 8, int? start, int? end}) => TextPage(
  pageIndex: index,
  chapterIndex: 0,
  pageWidth: 400,
  pageHeight: 300,
  lines: List.generate(
    count,
    (i) => TextLine(
      chars: [TextChar.fromChar('$i', width: 20, height: 20)],
      lineHeight: 30,
      lineWidth: 20,
      isParagraphEnd: true,
    ),
  ),
  anchorLineIndices: start == null ? {} : {target: start},
  anchorHighlightRanges: start == null
      ? {}
      : {target: (start: start, end: end!, listMarker: true)},
);

double offset(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(ReadView),
      matching: find.byType(CustomPaint),
    ),
  );
  if (paint.painter.runtimeType.toString() != '_ScrollPreviewPainter') return 0;
  return (paint.painter as dynamic).offset as double;
}

void main() {
  late ValueNotifier<String?> highlight;
  setUp(() => highlight = ValueNotifier(null));
  tearDown(() => highlight.dispose());

  Future<void> show(
    WidgetTester tester,
    TextPage current, {
    TextPage? next,
    TextPage? secondary,
    TextPage? previous,
    PageFlipStyle style = PageFlipStyle.scroll,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 400,
            height: 300,
            child: ReadView(
              page: current,
              nextPage: next,
              nextNextPage: secondary,
              previousPage: previous,
              flipStyle: style,
              config: const ReadConfig(pagePaddingVertical: 20),
              epubLinkHighlight: highlight,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> reveal(WidgetTester tester) async {
    highlight.value = target;
    await tester.pump();
    await tester.pump();
  }

  testWidgets('底部多行引用按完整范围居中，清除高亮不改变位置', (tester) async {
    final current = page(0, start: 6, end: 8);
    await show(tester, current, next: page(1));
    await reveal(tester);
    expect(offset(tester), 80);
    expect(tester.widget<ReadView>(find.byType(ReadView)).page, same(current));
    highlight.value = null;
    await tester.pump();
    expect(offset(tester), 80);
  });

  testWidgets('跨页引用把续页高亮计入中心', (tester) async {
    await show(
      tester,
      page(0, start: 7, end: 8),
      next: page(1, start: 0, end: 3),
      secondary: page(2),
    );
    await reveal(tester);
    expect(offset(tester), 140);
  });

  testWidgets('超过视区的引用保留开头，不滚到长引用中段', (tester) async {
    await show(
      tester,
      page(0, start: 7, end: 8),
      next: page(1, start: 0, end: 8),
      secondary: page(2, start: 0, end: 8),
    );
    await reveal(tester);
    expect(offset(tester), 210);
  });

  testWidgets('正文末尾按最大滚动量限制且不新增空白', (tester) async {
    await show(tester, page(0, start: 6, end: 8), next: page(1, count: 1));
    await reveal(tester);
    expect(offset(tester), 10);
    highlight.value = null;
    await show(tester, page(1, start: 6, end: 8));
    await reveal(tester);
    expect(offset(tester), 0);
  });

  testWidgets('页首引用复用上一页空间，书首不制造空白', (tester) async {
    await show(tester, page(1, start: 0, end: 2), previous: page(0));
    await reveal(tester);
    expect(offset(tester), -100);
    highlight.value = null;
    await show(tester, page(0, start: 0, end: 2));
    await reveal(tester);
    expect(offset(tester), 0);
  });

  testWidgets('跳转重建后才定位，普通换页不重复定位', (tester) async {
    await show(tester, page(0));
    highlight.value = target;
    await show(tester, page(1, start: 6, end: 8), next: page(2));
    expect(offset(tester), 80);
    await show(tester, page(2, start: 6, end: 8), next: page(3));
    expect(offset(tester), 0);
  });

  testWidgets('分页模式和没有引用事件的跳转保持原位', (tester) async {
    await show(tester, page(0, start: 6, end: 8), next: page(1));
    expect(offset(tester), 0);
    await show(
      tester,
      page(0, start: 6, end: 8),
      next: page(1),
      style: PageFlipStyle.cover,
    );
    await reveal(tester);
    expect(offset(tester), 0);
  });
}
