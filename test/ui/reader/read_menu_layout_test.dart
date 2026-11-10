import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/providers/bookmark_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/reading_stats_provider.dart';
import 'package:legado_windows/providers/replace_rule_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/ui/reader/tts_control_bar.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';

/// 阅读菜单的按钮归属回归。
///
/// 朗读和听书悬浮窗的开关属于底部菜单（对齐上游把「朗读」放在底部行的做法），
/// 顶栏只留刷新、缓存、书签这些偶尔用一次的操作。这里断言的是「在哪一栏」，
/// 用纵向位置判断，不依赖具体图标或文案。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late File bookFile;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('read_menu_test');
    bookFile = File('${tempDir.path}/sample.txt');
    await bookFile.writeAsString(
      List.generate(
        30,
        (i) => '第${i + 1}章 测试章节\n\n这是第${i + 1}章的正文内容。' * 3,
      ).join('\n\n'),
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> pumpReader(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);

    final book = Book(
      bookUrl: bookFile.path,
      name: '测试书籍',
      author: '测试作者',
      origin: 'loc_book',
      originName: '本地书籍',
      tocUrl: bookFile.path,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: database),
          ChangeNotifierProvider(create: (_) => BookshelfProvider(database)),
          ChangeNotifierProvider(create: (_) => BookmarkProvider(database)),
          ChangeNotifierProvider(create: (_) => ReadingStatsProvider(database)),
          ChangeNotifierProvider(create: (_) => ReplaceRuleProvider(database)),
          ChangeNotifierProvider(create: (_) => ReadConfigProvider()..load()),
          ChangeNotifierProvider(create: (_) => TtsProvider(database)),
        ],
        child: Consumer<ReadConfigProvider>(
          builder: (context, config, _) => MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: config.isAppDarkMode ? ThemeMode.dark : ThemeMode.light,
            home: ReadPage(book: book, useIsolate: false),
          ),
        ),
      ),
    );
    // 本地书解析和分页都是异步的。不能用 pumpAndSettle：加载指示器会一直
    // 排帧，永远等不到静止。改成推进固定时长。
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('朗读与悬浮窗开关位于底部菜单，不在顶栏', (tester) async {
    await pumpReader(tester);

    // 菜单默认收起，先点正文中央唤出。
    await tester.tapAt(const Offset(600, 450));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final slider = find.byType(Slider);
    expect(slider, findsOneWidget, reason: '底部菜单应已展开');
    final sliderY = tester.getCenter(slider).dy;

    for (final label in ['朗读', '悬浮窗']) {
      final button = find.text(label);
      expect(button, findsOneWidget, reason: '$label 开关应出现在菜单里');
      expect(
        tester.getCenter(button).dy,
        greaterThan(sliderY),
        reason: '$label 应在进度条下方的底部按钮行，而不是顶栏',
      );
    }
  });

  testWidgets('切换外壳只改变菜单颜色，正文配置与分页对象保持', (tester) async {
    await pumpReader(tester);
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (find.byType(ReadView).evaluate().isNotEmpty) break;
    }
    expect(find.byType(ReadView), findsOneWidget);
    final config = tester
        .element(find.byType(ReadPage))
        .read<ReadConfigProvider>();
    await config.updateGlobalConfig(
      config.globalConfig.copyWith(backgroundColor: const Color(0xFFF6ECD5)),
    );
    await tester.pump();
    final before = tester.widget<ReadView>(find.byType(ReadView));
    await tester.tapAt(const Offset(600, 450));
    await tester.pump();
    await config.setAppDarkMode(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final after = tester.widget<ReadView>(find.byType(ReadView));
    expect(after.config.effectiveBackgroundColor, const Color(0xFFF6ECD5));
    expect(after.config.showNightModeColors, isFalse);
    expect(after.page, same(before.page));
    final back = tester.widget<Icon>(
      find
          .descendant(of: find.byTooltip('返回书架'), matching: find.byType(Icon))
          .first,
    );
    expect(back.color, AppTheme.dark().colorScheme.onSurface);
    expect(find.byType(Slider), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('上一章下一章移到进度条行，与图标行分开', (tester) async {
    await pumpReader(tester);

    await tester.tapAt(const Offset(600, 450));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final sliderY = tester.getCenter(find.byType(Slider)).dy;
    final catalogY = tester.getCenter(find.text('目录')).dy;

    for (final label in ['上一章', '下一章']) {
      final button = find.text(label);
      expect(button, findsOneWidget);
      final y = tester.getCenter(button).dy;
      expect(y, greaterThan(sliderY), reason: '$label 在进度条下方');
      expect(y, lessThan(catalogY), reason: '$label 应在图标行上方的章节行，不再挤在图标行里');
    }
  });

  testWidgets('底部图标行是六个按钮', (tester) async {
    await pumpReader(tester);

    await tester.tapAt(const Offset(600, 450));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    for (final label in ['目录', '详情', '搜索', '朗读', '悬浮窗', '设置']) {
      expect(find.text(label), findsOneWidget, reason: '$label 应在底部图标行');
    }
  });

  testWidgets('连续点击下一章并跨越加载重建时菜单保持可用', (tester) async {
    await pumpReader(tester);
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (find.byType(ReadView).evaluate().isNotEmpty) break;
    }
    expect(find.byType(ReadView), findsOneWidget);
    await tester.tapAt(const Offset(600, 450));
    await tester.pump(const Duration(milliseconds: 100));
    final next = find.widgetWithText(TextButton, '下一章');
    expect(next, findsOneWidget);
    final point = tester.getCenter(next);
    for (var i = 0; i < 15; i++) {
      await tester.tapAt(point);
      // 第二次按下横跨加载完成，覆盖真实连续点击的按下/松开时序。
      await tester.pump();
      final pointer = await tester.startGesture(point);
      for (var tick = 0; tick < 12; tick++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      await pointer.up();
      await tester.pump();
      expect(find.byType(Slider), findsOneWidget, reason: '连续点击 $i 后菜单被隐藏');
    }
    // 正文原有收起行为仍保留。
    await tester.tapAt(const Offset(600, 450));
    await tester.pump();
    expect(find.byType(Slider), findsNothing);
    // 等待已触发的 IO 完成，再销毁 Reader，排空临时进度的延迟保存。
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpWidget(const SizedBox.shrink());
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('朗读控制条不遮挡底部菜单', (tester) async {
    await pumpReader(tester);

    await tester.tapAt(const Offset(600, 450));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    // 点「朗读」会同步把控制条打开（TTS 本身在测试环境里起不来，不影响这里）。
    await tester.tap(find.text('朗读'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final controlBar = find.byType(TtsControlBar);
    if (controlBar.evaluate().isEmpty) {
      // 测试环境拿不到 TTS 引擎时控制条可能不出现，跳过而不是假装通过。
      markTestSkipped('测试环境未能打开朗读控制条');
      return;
    }

    // 控制条与底部菜单必须纵向分开：控制条整体位于图标行上方。
    final controlBarRect = tester.getRect(controlBar);
    final catalogRect = tester.getRect(find.text('目录'));
    expect(
      controlBarRect.bottom,
      lessThanOrEqualTo(catalogRect.top),
      reason: '控制条压住了底部按钮行，收起它的开关会点不到',
    );
  });

  testWidgets('未朗读时不显示控制条开关', (tester) async {
    await pumpReader(tester);

    await tester.tapAt(const Offset(600, 450));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    // 控制条开关只在朗读时有意义，不该常驻占一个位置。
    expect(find.text('控制条'), findsNothing);
  });
}
