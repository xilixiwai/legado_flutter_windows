import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/page_entities/page_flip_style.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/page_entities/text_char.dart';
import 'package:legado_windows/ui/reader/page_entities/text_line.dart';
import 'package:legado_windows/ui/reader/page_entities/text_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';

const _config = ReadConfig(
  pagePaddingHorizontal: 20,
  pagePaddingVertical: 20,
  backgroundColor: Colors.white,
  enableIndent: false,
);

TextPage _page({bool anchors = true, int index = 0}) => TextPage(
  lines: List.generate(
    6,
    (i) => TextLine(
      chars: [TextChar.fromChar('文', width: 20, height: 20)],
      lineHeight: 40,
      lineWidth: 20,
      isParagraphEnd: i != 2,
    ),
  ),
  pageIndex: index,
  chapterIndex: 0,
  pageWidth: 400,
  pageHeight: 300,
  anchorLineIndices: anchors
      ? {
          'chapter.xhtml#top': 0,
          'chapter.xhtml#middle': 2,
          'chapter.xhtml#bottom': 5,
        }
      : {},
);

void main() {
  late ValueNotifier<String?> highlight;
  final boundaryKey = GlobalKey();

  setUp(() => highlight = ValueNotifier(null));
  tearDown(() => highlight.dispose());

  Future<void> open(
    WidgetTester tester, {
    PageFlipStyle style = PageFlipStyle.none,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: boundaryKey,
            child: SizedBox(
              width: 400,
              height: 300,
              child: ReadView(
                page: _page(),
                nextPage: _page(anchors: false, index: 1),
                previousPage: _page(anchors: false, index: -1),
                config: _config,
                flipStyle: style,
                epubLinkHighlight: highlight,
                searchKeyword: '文',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<Uint8List> pixels(WidgetTester tester) async {
    final boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    return (await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
      image.dispose();
      return bytes;
    }))!;
  }

  List<int> pixel(Uint8List bytes, int y) =>
      bytes.sublist((y * 400 + 350) * 4, (y * 400 + 350) * 4 + 4);

  dynamic painter(WidgetTester tester) => tester
      .widget<CustomPaint>(
        find.descendant(
          of: find.byType(ReadView),
          matching: find.byType(CustomPaint),
        ),
      )
      .painter;

  Future<void> scroll(WidgetTester tester, double delta) async {
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(find.byType(ReadView)),
        scrollDelta: Offset(0, delta),
      ),
    );
    await tester.pump();
  }

  testWidgets('短目标和多行段落按锚点绘制，替换及清除不改变搜索和排版', (tester) async {
    await open(tester);
    final before = await pixels(tester);
    highlight.value = 'chapter.xhtml#middle';
    await tester.pump();
    final middle = await pixels(tester);
    expect(pixel(middle, 110), isNot(pixel(before, 110)));
    expect(pixel(middle, 150), isNot(pixel(before, 150)));
    expect(pixel(middle, 70), pixel(before, 70));
    expect(pixel(middle, 190), pixel(before, 190));
    highlight.value = 'chapter.xhtml#top';
    await tester.pump();
    final top = await pixels(tester);
    expect(pixel(top, 30), isNot(pixel(before, 30)));
    expect(pixel(top, 110), pixel(before, 110));
    highlight.value = null;
    await tester.pump();
    expect(await pixels(tester), orderedEquals(before));
  });

  testWidgets('缺失或其他文档同名锚点不绘制成功高亮', (tester) async {
    await open(tester);
    final before = await pixels(tester);
    for (final target in ['chapter.xhtml#missing', 'other.xhtml#top']) {
      highlight.value = target;
      await tester.pump();
      expect(await pixels(tester), orderedEquals(before));
    }
  });

  testWidgets('滚动后可见引用仍按完整范围居中，清除仅移除高亮', (tester) async {
    await open(tester, style: PageFlipStyle.scroll);
    await scroll(tester, 60);
    final offset = painter(tester).offset as double;
    expect(offset, greaterThan(0));
    final before = await pixels(tester);
    highlight.value = 'chapter.xhtml#middle';
    await tester.pump();
    await tester.pump();
    expect(painter(tester).offset, -10);
    expect(painter(tester).searchKeyword, '文');
    final centered = await pixels(tester);
    expect(centered, isNot(orderedEquals(before)));
    highlight.value = null;
    await tester.pump();
    expect(painter(tester).offset, -10);
    final cleared = await pixels(tester);
    expect(pixel(centered, 150), isNot(pixel(cleared, 150)));
    expect(pixel(centered, 70), pixel(cleared, 70));
  });

  testWidgets('当前页目标被裁出上边界时恢复可见', (tester) async {
    await open(tester, style: PageFlipStyle.scroll);
    await scroll(tester, 100);
    expect(painter(tester).offset, greaterThan(20));
    highlight.value = 'chapter.xhtml#top';
    await tester.pump();
    await tester.pump();
    expect(painter(tester).offset, -110);
    expect(pixel(await pixels(tester), 150), isNot([255, 255, 255, 255]));
  });

  testWidgets('当前页目标被裁出下边界时居中且沿用页几何', (tester) async {
    await open(tester, style: PageFlipStyle.scroll);
    await scroll(tester, -100);
    final oldOffset = painter(tester).offset as double;
    expect(oldOffset, lessThan(0));
    highlight.value = 'chapter.xhtml#bottom';
    await tester.pump();
    await tester.pump();
    final offset = painter(tester).offset as double;
    expect(offset, greaterThan(oldOffset));
    expect(offset, 90);
    expect(220 - offset, greaterThanOrEqualTo(0));
    expect(260 - offset, lessThanOrEqualTo(300));
  });

  testWidgets('翻页动画期间清除反馈能立即重绘', (tester) async {
    await open(tester, style: PageFlipStyle.slide);
    highlight.value = 'chapter.xhtml#top';
    await tester.pump();
    await tester.tapAt(
      tester.getTopLeft(find.byType(ReadView)) + const Offset(380, 280),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(painter(tester).runtimeType.toString(), '_AnimationPainter');
    final active = await pixels(tester);
    highlight.value = null;
    await tester.pump();
    expect(await pixels(tester), isNot(orderedEquals(active)));
    await tester.pumpAndSettle();
  });
}
