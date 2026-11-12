import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/ui/bookshelf/liquid_study_book_card.dart';
import 'package:legado_windows/ui/bookshelf/liquid_study_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/liquid_study_material.dart';
import '../../../tool/liquid_study/study_app.dart';

const items = [
  LiquidStudyItem(
    book: Book(bookUrl: 'one', name: '宋北云', author: '伴读小牧童'),
    status: '后记',
    isOnline: true,
  ),
  LiquidStudyItem(
    book: Book(bookUrl: 'two', name: '大数据时代', author: '维克托'),
    status: '本地 EPUB',
    isOnline: false,
  ),
  LiquidStudyItem(
    book: Book(bookUrl: 'three', name: '将夜', author: '猫腻'),
    status: '汇报三件事情',
    isOnline: true,
  ),
];

Widget host({
  bool dark = false,
  List<LiquidStudyItem> books = items,
  Key? pageKey,
}) => MaterialApp(
  theme: LiquidStudyColors(dark).theme,
  home: Scaffold(
    body: LiquidStudyPage(
      key: pageKey,
      items: books,
      onToggleBrightness: () {},
    ),
  ),
);

void main() {
  testWidgets(
    'search and source filters combine, clearing restores the shelf',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      expect(find.byType(LiquidStudyBookCard), findsNWidgets(3));
      await tester.enterText(find.byKey(const ValueKey('study-search')), '维克托');
      await tester.pumpAndSettle();
      expect(find.byType(LiquidStudyBookCard), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('study-filter-online')));
      await tester.pumpAndSettle();
      expect(find.text('没有符合条件的书籍'), findsOneWidget);
      await tester.tap(find.byTooltip('清空搜索'));
      await tester.tap(find.byKey(const ValueKey('study-filter-local')));
      await tester.pumpAndSettle();
      expect(find.text('大数据时代'), findsOneWidget);
      expect(find.text('将夜'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'mouse selection, select all and Escape use the same local state',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey<LiquidStudyPageState>();
      await tester.pumpWidget(host(pageKey: key));
      await tester.tap(find.byKey(const ValueKey('study-multiselect')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('study-card-one')));
      await tester.tap(find.byKey(const ValueKey('study-card-three')));
      await tester.pump();
      expect(key.currentState!.selectedIds, {'one', 'three'});
      await tester.tap(find.text('全选'));
      await tester.pump();
      expect(key.currentState!.selectedIds.length, 3);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(key.currentState!.selectedIds, isEmpty);
      expect(key.currentState!.selectionMode, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  for (final dark in [false, true]) {
    testWidgets(
      '${dark ? 'dark' : 'light'} text surface never overlaps the cover',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(host(dark: dark));
        await tester.pumpAndSettle();
        final cover = tester.getRect(
          find.byKey(const ValueKey('study-cover-one')),
        );
        final info = tester.getRect(
          find.byKey(const ValueKey('study-info-one')),
        );
        expect(info.top - cover.bottom, greaterThanOrEqualTo(5));
        // Blur exists only in the two fixed background surfaces, never per cover.
        expect(find.byType(BackdropFilter), findsNWidgets(2));
        expect(
          find.descendant(
            of: find.byType(LiquidStudyBookCard),
            matching: find.byType(BackdropFilter),
          ),
          findsNothing,
        );
        expect(tester.binding.transientCallbackCount, 0);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    '640px high DPI with large text, long metadata and missing covers stays usable',
    (tester) async {
      tester.view.physicalSize = const Size(960, 1080);
      tester.view.devicePixelRatio = 1.5;
      tester.platformDispatcher.textScaleFactorTestValue = 1.25;
      addTearDown(() {
        tester.view.reset();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
      final long = LiquidStudyItem(
        book: const Book(
          bookUrl: 'long',
          name: '框架思维（真正的高手都是框架思维者）',
          author: '克莱顿·克里斯坦森及其他作者',
        ),
        status: '本地 EPUB',
        isOnline: false,
      );
      await tester.pumpWidget(host(books: [long, ...items]));
      await tester.pumpAndSettle();
      expect(find.byTooltip(long.book.name), findsOneWidget);
      expect(find.byTooltip(long.book.author), findsOneWidget);
      final sortButton = tester.getRect(
        find.byKey(const ValueKey('study-sort')),
      );
      final sortLabel = tester.getRect(find.text('原书架顺序'));
      expect(sortLabel.top, greaterThanOrEqualTo(sortButton.top));
      expect(sortLabel.bottom, lessThanOrEqualTo(sortButton.bottom));
      expect(find.text('暂无封面'), findsWidgets);
      expect(tester.takeException(), isNull);
      final cover = tester.getRect(
        find.byKey(const ValueKey('study-cover-long')),
      );
      final info = tester.getRect(
        find.byKey(const ValueKey('study-info-long')),
      );
      expect(cover.height, greaterThan(70));
      expect(info.top - cover.bottom, greaterThanOrEqualTo(5));
    },
  );

  testWidgets('broken image falls back within the same cover geometry', (
    tester,
  ) async {
    final broken = LiquidStudyItem(
      book: const Book(bookUrl: 'broken', name: '图片失败回退', author: '作者'),
      cover: MemoryImage(Uint8List.fromList([0, 1, 2])),
      status: '本地 EPUB',
      isOnline: false,
    );
    await tester.pumpWidget(host(books: [broken]));
    await tester.pumpAndSettle();
    expect(find.text('暂无封面'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'large shelf stays lazy and repeat mount and theme changes dispose cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // Deliberate stress fixture, never used in the visual comparison images.
      final many = List.generate(
        500,
        (index) => LiquidStudyItem(
          book: Book(
            bookUrl: 'stress-$index',
            name: '测试书籍 $index',
            author: '测试作者',
          ),
          status: '本地 EPUB',
          isOnline: false,
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.pumpWidget(host(books: many, dark: i.isOdd));
        await tester.pumpAndSettle();
        expect(
          find.byType(LiquidStudyBookCard).evaluate().length,
          lessThan(40),
        );
        await tester.drag(
          find.byKey(const ValueKey('study-grid')),
          const Offset(0, -1300),
        );
        await tester.pumpAndSettle();
        expect(tester.binding.transientCallbackCount, 0);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
      expect(find.byType(LiquidStudyGlass), findsNothing);
    },
  );

  test(
    'information text remains legible over each glass state and light field',
    () {
      double contrast(Color a, Color b) {
        final l1 = a.computeLuminance(), l2 = b.computeLuminance();
        return ((l1 > l2 ? l1 : l2) + .05) / ((l1 < l2 ? l1 : l2) + .05);
      }

      for (final dark in [false, true]) {
        final c = LiquidStudyColors(dark);
        // Conservative bounding surfaces include the brightest light-mode field
        // and both dark-mode environment endpoints; covers never enter this mix.
        final fields = dark
            ? [const Color(0xFF091B29), const Color(0xFF28566A)]
            : [const Color(0xFFA6C9DE), const Color(0xFFF9FDFF)];
        for (final field in fields) {
          for (final glass in [
            c.glassTop,
            c.glassBottom,
            c.selected,
            c.selected.withValues(alpha: .4),
            c.glassTop.withValues(alpha: dark ? .79 : .78),
          ]) {
            final surface = Color.alphaBlend(
              c.information,
              Color.alphaBlend(glass, field),
            );
            expect(contrast(c.ink, surface), greaterThanOrEqualTo(7));
            expect(contrast(c.muted, surface), greaterThanOrEqualTo(4.5));
          }
        }
      }
    },
  );

  testWidgets('hover lifts only the tray and selection never tints the image', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    final cover = find.byKey(const ValueKey('study-cover-one'));
    final before = tester.getRect(cover);
    final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await pointer.addPointer(location: const Offset(-10, -10));
    await pointer.moveTo(before.center);
    await tester.pumpAndSettle();
    expect(tester.getRect(cover).top, before.top - 3);
    expect(tester.getRect(cover).size, before.size);
    await tester.tap(find.byKey(const ValueKey('study-card-one')));
    await tester.pump();
    expect(
      find.descendant(of: cover, matching: find.byType(ColorFiltered)),
      findsNothing,
    );
    expect(
      find.descendant(of: cover, matching: find.byType(BackdropFilter)),
      findsNothing,
    );
    await pointer.removePointer();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'brightness, resizing and sorting preserve search and selection',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = GlobalKey<StudyAppState>();
      await tester.pumpWidget(
        StudyApp(key: app, items: items, reviewControls: false),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('study-sort')));
      await tester.pumpAndSettle();
      final visible = tester.widgetList<LiquidStudyBookCard>(
        find.byType(LiquidStudyBookCard),
      );
      final names = visible.map((card) => card.item.book.name).toList();
      expect(names, [...names]..sort());
      await tester.tap(find.byKey(const ValueKey('study-card-one')));
      await tester.enterText(find.byKey(const ValueKey('study-search')), '宋');
      await tester.tap(find.byTooltip('深色外观'));
      await tester.pumpAndSettle();
      expect(app.currentState!.dark, isTrue);
      expect(app.currentState!.pageKey.currentState!.selectedIds, {'one'});
      expect(find.byType(LiquidStudyBookCard), findsOneWidget);
      tester.view.devicePixelRatio = 1.5;
      tester.view.physicalSize = const Size(960, 1080);
      tester.platformDispatcher.textScaleFactorTestValue = 1.25;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(app.currentState!.pageKey.currentState!.selectedIds, {'one'});
      expect(find.byType(LiquidStudyBookCard), findsOneWidget);
      await tester.tap(find.byTooltip('浅色外观'));
      await tester.pumpAndSettle();
      expect(app.currentState!.dark, isFalse);
      expect(app.currentState!.pageKey.currentState!.selectedIds, {'one'});
      expect(tester.takeException(), isNull);
    },
  );
}
