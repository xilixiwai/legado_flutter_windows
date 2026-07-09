import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/page_entities/text_char.dart';
import 'package:legado_windows/ui/reader/page_entities/text_line.dart';
import 'package:legado_windows/ui/reader/page_entities/text_page.dart';
import 'package:legado_windows/ui/reader/page_view/page_view.dart';
import 'package:legado_windows/ui/reader/read_view.dart';

void main() {
  group('ReadView gestures', () {
    testWidgets('left swipe turns to next page', (tester) async {
      var nextCount = 0;

      await tester.pumpWidget(
        _buildReadView(onNextPage: () => nextCount++, nextPage: _page('next')),
      );

      await _dragReadView(tester, const Offset(-180, 0));
      await tester.pumpAndSettle();

      expect(nextCount, 1);
    });

    testWidgets('right swipe turns to previous page', (tester) async {
      var previousCount = 0;

      await tester.pumpWidget(
        _buildReadView(
          onPreviousPage: () => previousCount++,
          previousPage: _page('previous'),
        ),
      );

      await _dragReadView(tester, const Offset(180, 0));
      await tester.pumpAndSettle();

      expect(previousCount, 1);
    });

    testWidgets('short horizontal drag does not turn page', (tester) async {
      var nextCount = 0;

      await tester.pumpWidget(
        _buildReadView(onNextPage: () => nextCount++, nextPage: _page('next')),
      );

      await _dragReadView(tester, const Offset(-32, 0));
      await tester.pumpAndSettle();

      expect(nextCount, 0);
    });
  });
}

Future<void> _dragReadView(WidgetTester tester, Offset offset) async {
  final center = tester.getCenter(find.byType(ReadView));
  final gesture = await tester.startGesture(center);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveBy(offset / 3);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveBy(offset / 3);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveBy(offset / 3);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.up();
}

Widget _buildReadView({
  VoidCallback? onNextPage,
  VoidCallback? onPreviousPage,
  TextPage? nextPage,
  TextPage? previousPage,
}) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 800,
        height: 600,
        child: ReadView(
          page: _page('current'),
          nextPage: nextPage,
          previousPage: previousPage,
          config: const ReadConfig(flipStyle: PageFlipStyle.slide),
          flipStyle: PageFlipStyle.slide,
          onNextPage: onNextPage,
          onPreviousPage: onPreviousPage,
        ),
      ),
    ),
  );
}

TextPage _page(String text) {
  return TextPage(
    lines: [
      TextLine(
        chars: text
            .split('')
            .map((char) => TextChar.fromChar(char, width: 12, height: 18))
            .toList(),
        lineHeight: 24,
        lineWidth: text.length * 12,
      ),
    ],
    pageIndex: 0,
    chapterIndex: 0,
    pageHeight: 600,
    pageWidth: 800,
  );
}
