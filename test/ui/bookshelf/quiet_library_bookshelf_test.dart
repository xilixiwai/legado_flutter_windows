import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/bookshelf/book_card_surface.dart';
import 'package:legado_windows/ui/bookshelf/bookshelf_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final dark in [false, true]) {
    testWidgets('书架 $dark 保留密度、搜索、右键、多选和窗口重排状态', (tester) async {
      SharedPreferences.setMockInitialValues({
        'bookshelf_grid_columns': 6,
        'app_dark_mode': dark,
      });
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await BookDao(db).insertOrUpdateEntities(
        List.generate(
          40,
          (i) => Book(
            bookUrl: 'local://$i',
            name: i == 0 ? '很长的书名用于验证两行显示和完整名称提示' : '书籍$i',
            author: '作者$i',
            totalChapterNum: 100,
            durChapterIndex: i,
          ),
        ),
      );
      final privacy = PrivacyModeProvider(
        preferences: await SharedPreferences.getInstance(),
        pbkdf2Iterations: 1,
      );
      await privacy.initialize();
      addTearDown(privacy.dispose);
      await tester.binding.setSurfaceSize(const Size(1188, 794));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ChangeNotifierProvider<PrivacyModeProvider>.value(
          value: privacy,
          child: AppDataScope(database: db),
        ),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(BookshelfPage));
      final state = tester.state(find.byType(BookshelfPage));
      final config = context.read<ReadConfigProvider>();
      final paper = config.globalConfig;
      final grid = tester.widget<GridView>(find.byType(GridView));
      expect(
        (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
            .crossAxisCount,
        6,
      );
      expect(
        (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
            .childAspectRatio,
        .7,
      );
      final cards = find.byType(BookCardSurface);
      final rect = tester.getRect(cards.first);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(rect.center);
      await tester.pumpAndSettle();
      expect(tester.getRect(cards.first), rect);
      await tester.tap(cards.first, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      for (final label in ['阅读', '书籍详情', '多选', '管理分组', '删除']) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('多选'));
      await tester.pumpAndSettle();
      await tester.tap(cards.at(1));
      await tester.pump();
      expect(
        tester
            .widgetList<BookCardSurface>(cards)
            .where((c) => c.selected)
            .length,
        2,
      );
      await config.setAppDarkMode(!dark);
      await tester.pumpAndSettle();
      expect(config.globalConfig, same(paper));
      expect(tester.state(find.byType(BookshelfPage)), same(state));
      expect(
        tester
            .widgetList<BookCardSurface>(cards)
            .where((c) => c.selected)
            .length,
        2,
      );
      await tester.tap(find.byTooltip('退出多选'));
      await tester.pump();
      await tester.binding.setSurfaceSize(const Size(800, 650));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(
        (tester.widget<GridView>(find.byType(GridView)).gridDelegate
                as SliverGridDelegateWithFixedCrossAxisCount)
            .crossAxisCount,
        5,
      );
      await tester.enterText(find.byType(TextField), '作者17');
      await tester.pumpAndSettle();
      expect(find.text('书籍17'), findsOneWidget);
      expect(cards, findsOneWidget);
      await tester.tap(find.byTooltip('清空搜索'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(GridView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await mouse.removePointer();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }
  testWidgets('卡片键盘焦点和回车不改变尺寸且只触发一次操作', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 140,
              height: 200,
              child: BookCardSurface(
                selected: true,
                onTap: () => taps++,
                onLongPress: () {},
                onSecondaryTap: () {},
                child: const Text('书名'),
              ),
            ),
          ),
        ),
      ),
    );
    final card = find.byType(BookCardSurface);
    final rect = tester.getRect(card);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.context, isNotNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(taps, 1);
    expect(tester.getRect(card), rect);
  });
}
