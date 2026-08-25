import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/page_entities/text_char.dart';
import 'package:legado_windows/ui/reader/page_entities/text_line.dart';
import 'package:legado_windows/ui/reader/page_entities/text_page.dart';
import 'package:legado_windows/ui/reader/page_entities/page_flip_style.dart';
import 'package:legado_windows/ui/reader/read_view.dart';

void main() {
  group('ReadView gestures', () {
    testWidgets('left swipe turns to next page', (tester) async {
      var nextCount = 0;

      await tester.pumpWidget(
        _buildReadView(onNextPage: () => nextCount++, nextPage: _page('next')),
      );

      await _dragReadView(tester, const Offset(-180, 0), startXFactor: 0.8);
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

      await _dragReadView(tester, const Offset(180, 0), startXFactor: 0.2);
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

    testWidgets('center horizontal drag does not turn page', (tester) async {
      var nextCount = 0;

      await tester.pumpWidget(
        _buildReadView(onNextPage: () => nextCount++, nextPage: _page('next')),
      );

      await _dragReadView(tester, const Offset(-180, 0));
      await tester.pumpAndSettle();

      expect(nextCount, 0);
    });

    testWidgets('long press then drag selects text and shows actions', (
      tester,
    ) async {
      await tester.pumpWidget(_buildReadView(page: _selectionPage()));

      final origin = tester.getTopLeft(find.byType(ReadView));
      final gesture = await tester.startGesture(origin + const Offset(44, 50));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 280)),
      );
      await tester.pump();
      await gesture.moveBy(const Offset(24, 30));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(const Offset(8, 1));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.up();
      await tester.pump();

      expect(find.byIcon(Icons.copy), findsOneWidget);
    });

    testWidgets(
      'long press horizontal drag selects text instead of turning page',
      (tester) async {
        var nextCount = 0;
        await tester.pumpWidget(
          _buildReadView(
            page: _selectionPage(),
            nextPage: _page('next'),
            onNextPage: () => nextCount++,
          ),
        );

        final origin = tester.getTopLeft(find.byType(ReadView));
        final gesture = await tester.startGesture(
          origin + const Offset(44, 50),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 280)),
        );
        await tester.pump();
        await gesture.moveBy(const Offset(120, 2));
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.moveBy(const Offset(8, 1));
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(nextCount, 0);
        expect(find.byIcon(Icons.copy), findsOneWidget);
      },
    );

    testWidgets(
      'slight initial movement before a long press does not turn the page',
      (tester) async {
        var nextCount = 0;
        await tester.pumpWidget(
          _buildReadView(
            page: _selectionPage(),
            nextPage: _page('next'),
            onNextPage: () => nextCount++,
          ),
        );

        final origin = tester.getTopLeft(find.byType(ReadView));
        final gesture = await tester.startGesture(
          origin + const Offset(44, 50),
        );
        await gesture.moveBy(const Offset(-24, 0));
        await tester.pump(const Duration(milliseconds: 16));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 280)),
        );
        await tester.pump();
        await gesture.moveBy(const Offset(-80, 1));
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(nextCount, 0);
        expect(find.byIcon(Icons.copy), findsOneWidget);
      },
    );

    testWidgets('drag and mouse scroll report user interaction', (
      tester,
    ) async {
      var interactionCount = 0;

      await tester.pumpWidget(
        _buildReadView(onUserInteraction: () => interactionCount++),
      );

      await _dragReadView(tester, const Offset(-32, 0));
      await _scrollReadView(tester, 80);

      expect(interactionCount, 2);
    });

    testWidgets('scroll turn waits for an asynchronous chapter transition', (
      tester,
    ) async {
      final transition = Completer<void>();
      var nextCount = 0;

      await tester.pumpWidget(
        _buildReadView(
          onNextPage: () {
            nextCount++;
            return transition.future;
          },
          nextPage: _page('next'),
          flipStyle: PageFlipStyle.scroll,
        ),
      );

      await _scrollReadView(tester, 600);
      expect(nextCount, 1);

      await _scrollReadView(tester, 600);
      expect(nextCount, 1);

      transition.complete();
      await tester.pump();
    });

    testWidgets('vertical drag continuously turns pages in scroll mode', (
      tester,
    ) async {
      var nextCount = 0;

      await tester.pumpWidget(
        _buildReadView(
          onNextPage: () => nextCount++,
          nextPage: _page('next'),
          flipStyle: PageFlipStyle.scroll,
        ),
      );

      await _dragReadView(tester, const Offset(0, -60));
      await tester.pump();

      expect(nextCount, 1);
    });

    testWidgets('scroll mode paints the following page while idle', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildReadView(
          nextPage: _page('next'),
          flipStyle: PageFlipStyle.scroll,
        ),
      );

      final paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(ReadView),
          matching: find.byType(CustomPaint),
        ),
      );

      expect(paint.painter.runtimeType.toString(), '_ScrollPreviewPainter');
    });

    testWidgets(
      'idle scroll preloads the next chapter without popping it into view',
      (tester) async {
        var resolverCalls = 0;

        await tester.pumpWidget(
          _buildReadView(
            flipStyle: PageFlipStyle.scroll,
            resolveNextBoundaryPage: () async {
              resolverCalls++;
              return _page('next chapter', chapterIndex: 1);
            },
          ),
        );
        await tester.pump();

        expect(resolverCalls, 1);
        final paint = tester.widget<CustomPaint>(
          find.descendant(
            of: find.byType(ReadView),
            matching: find.byType(CustomPaint),
          ),
        );
        expect(paint.painter.runtimeType.toString(), 'TextPagePainter');
      },
    );

    testWidgets('scroll keeps a readable gap at a chapter boundary', (
      tester,
    ) async {
      var nextCount = 0;

      await tester.pumpWidget(
        _buildReadView(
          page: _page('current', chapterIndex: 0),
          nextPage: _page('next chapter', chapterIndex: 1),
          onNextPage: () => nextCount++,
          flipStyle: PageFlipStyle.scroll,
        ),
      );

      await _scrollReadView(tester, 600);
      expect(nextCount, 0);

      await _scrollReadView(tester, 600);
      expect(nextCount, 1);
    });

    testWidgets('upward scroll prepares the page before the previous page', (
      tester,
    ) async {
      var secondaryResolverCalls = 0;

      await tester.pumpWidget(
        _buildReadView(
          previousPage: _page('previous'),
          flipStyle: PageFlipStyle.scroll,
          resolvePreviousSecondaryBoundaryPage: () async {
            secondaryResolverCalls++;
            return _page('previous previous');
          },
        ),
      );

      await _scrollReadView(tester, -10);
      await tester.pump();

      expect(secondaryResolverCalls, 1);
    });

    testWidgets('upward scroll turn waits for an asynchronous transition', (
      tester,
    ) async {
      final transition = Completer<void>();
      var previousCount = 0;

      await tester.pumpWidget(
        _buildReadView(
          onPreviousPage: () {
            previousCount++;
            return transition.future;
          },
          previousPage: _page('previous'),
          flipStyle: PageFlipStyle.scroll,
        ),
      );

      await _scrollReadView(tester, -600);
      expect(previousCount, 1);

      await _scrollReadView(tester, -600);
      expect(previousCount, 1);

      transition.complete();
      await tester.pump();
    });
  });
}

Future<void> _dragReadView(
  WidgetTester tester,
  Offset offset, {
  double startXFactor = 0.5,
}) async {
  final rect = tester.getRect(find.byType(ReadView));
  final start = Offset(
    rect.left + rect.width * startXFactor,
    rect.top + rect.height / 2,
  );
  final gesture = await tester.startGesture(start);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveBy(offset / 3);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveBy(offset / 3);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveBy(offset / 3);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.up();
}

Future<void> _scrollReadView(WidgetTester tester, double deltaY) async {
  final center = tester.getCenter(find.byType(ReadView));
  await tester.sendEventToBinding(
    PointerScrollEvent(position: center, scrollDelta: Offset(0, deltaY)),
  );
  await tester.pump();
}

Widget _buildReadView({
  PageTurnCallback? onNextPage,
  PageTurnCallback? onPreviousPage,
  TextPage? nextPage,
  TextPage? previousPage,
  BoundaryPageResolver? resolveNextBoundaryPage,
  BoundaryPageResolver? resolvePreviousSecondaryBoundaryPage,
  PageFlipStyle flipStyle = PageFlipStyle.slide,
  VoidCallback? onUserInteraction,
  TextPage? page,
}) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 800,
        height: 600,
        child: ReadView(
          page: page ?? _page('current'),
          nextPage: nextPage,
          previousPage: previousPage,
          resolveNextBoundaryPage: resolveNextBoundaryPage,
          resolvePreviousSecondaryBoundaryPage:
              resolvePreviousSecondaryBoundaryPage,
          config: ReadConfig(flipStyle: flipStyle),
          flipStyle: flipStyle,
          onNextPage: onNextPage,
          onPreviousPage: onPreviousPage,
          onUserInteraction: onUserInteraction,
        ),
      ),
    ),
  );
}

TextPage _page(String text, {int chapterIndex = 0}) {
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
    chapterIndex: chapterIndex,
    pageHeight: 600,
    pageWidth: 800,
  );
}

TextPage _selectionPage() {
  return TextPage(
    lines: [
      for (final text in ['first line', 'second line'])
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
