import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/page_entities/text_char.dart';
import 'package:legado_windows/ui/reader/page_entities/text_line.dart';
import 'package:legado_windows/ui/reader/page_entities/text_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';

void main() {
  testWidgets('点击居中 EPUB 脚注标记会触发内部链接回调', (tester) async {
    const target = 'OEBPS/chapter1.xhtml#fn1';
    String? tappedTarget;
    final line = TextLine(
      chars: [
        TextChar.fromChar('正', width: 20, height: 20),
        TextChar.fromChar('文', width: 20, height: 20),
        TextChar.fromChar(
          '注',
          // 生产分页器会把圆形注号和前后留白一并计入该 run 的宽度。
          width: 25,
          height: 14,
          isLink: true,
          linkTarget: target,
          isSuperscript: true,
        ),
        TextChar.fromChar('后', width: 20, height: 20),
      ],
      lineHeight: 40,
      lineWidth: 85,
      alignment: TextLineAlignment.center,
      isParagraphEnd: true,
      isEpubStyled: true,
    );
    final page = TextPage(
      lines: [line],
      pageIndex: 0,
      chapterIndex: 0,
      pageWidth: 400,
      pageHeight: 300,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 400,
            height: 300,
            child: ReadView(
              page: page,
              config: const ReadConfig(
                pagePaddingHorizontal: 20,
                pagePaddingVertical: 20,
              ),
              onLinkTap: (value) => tappedTarget = value,
            ),
          ),
        ),
      ),
    );

    final topLeft = tester.getTopLeft(find.byType(ReadView));
    final viewWidth = tester.getSize(find.byType(ReadView)).width;
    final lineStartX = 20 + (viewWidth - 40 - line.lineWidth) / 2;
    // 点击圆形标记右半部分，仍应命中脚注；注号宽度包含真实视觉留白。
    await tester.tapAt(topLeft + Offset(lineStartX + 58, 35));
    await tester.pump();

    expect(tappedTarget, target);

    tappedTarget = null;
    // 注号 run 已经包含尾部留白，点击后续正文时不能继续命中脚注。
    await tester.tapAt(topLeft + Offset(lineStartX + 70, 35));
    await tester.pump();

    expect(tappedTarget, isNull);
  });
}
