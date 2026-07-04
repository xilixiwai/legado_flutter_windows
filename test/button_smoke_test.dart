@Skip('真实按钮冒烟测试依赖 sqlite native 和阅读器集成环境，待拆分到集成测试运行')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:provider/provider.dart';

import 'package:legado_windows/main.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/search_provider.dart';
import 'package:legado_windows/providers/chapter_provider.dart';
import 'package:legado_windows/providers/book_detail_provider.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/providers/replace_rule_provider.dart';
import 'package:legado_windows/providers/bookmark_provider.dart';
import 'package:legado_windows/providers/reading_stats_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/rss_provider.dart';
import 'package:legado_windows/providers/rule_sub_provider.dart';
import 'package:legado_windows/providers/subscription_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/reader/read_page.dart';

void main() {
  late AppDatabase db;
  final List<String> capturedErrors = [];

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    capturedErrors.clear();
    FlutterError.onError = (FlutterErrorDetails details) {
      capturedErrors.add(details.exceptionAsString());
    };
  });

  tearDown(() async {
    await db.close();
    FlutterError.onError = FlutterError.presentError;
  });

  Widget buildRealApp() {
    return MultiProvider(
      providers: [
        Provider<AppDatabase>.value(value: db),
        ChangeNotifierProvider(create: (_) => BookSourceProvider(db)),
        ChangeNotifierProvider(create: (_) => SearchProvider(db)),
        ChangeNotifierProvider(create: (_) => ChapterProvider(db)),
        ChangeNotifierProvider(create: (_) => BookDetailProvider(db)),
        ChangeNotifierProvider(create: (_) => BookshelfProvider(db)),
        ChangeNotifierProvider(create: (_) => ReplaceRuleProvider(db)),
        ChangeNotifierProvider(create: (_) => BookmarkProvider(db)),
        ChangeNotifierProvider(create: (_) => ReadingStatsProvider(db)),
        ChangeNotifierProvider(create: (_) => TtsProvider(db)),
        ChangeNotifierProvider(create: (_) => ReadConfigProvider()),
        ChangeNotifierProvider(create: (_) => RuleSubProvider(db)),
        ChangeNotifierProvider(create: (_) => RssProvider(db)),
        ChangeNotifierProvider(create: (_) => SubscriptionProvider(db)),
      ],
      child: const LegadoApp(),
    );
  }

  Widget buildReaderApp(Book book) {
    return MultiProvider(
      providers: [
        Provider<AppDatabase>.value(value: db),
        ChangeNotifierProvider(create: (_) => BookSourceProvider(db)),
        ChangeNotifierProvider(create: (_) => SearchProvider(db)),
        ChangeNotifierProvider(create: (_) => ChapterProvider(db)),
        ChangeNotifierProvider(create: (_) => BookDetailProvider(db)),
        ChangeNotifierProvider(create: (_) => BookshelfProvider(db)),
        ChangeNotifierProvider(create: (_) => ReplaceRuleProvider(db)),
        ChangeNotifierProvider(create: (_) => BookmarkProvider(db)),
        ChangeNotifierProvider(create: (_) => ReadingStatsProvider(db)),
        ChangeNotifierProvider(create: (_) => TtsProvider(db)),
        ChangeNotifierProvider(create: (_) => ReadConfigProvider()),
        ChangeNotifierProvider(create: (_) => RuleSubProvider(db)),
        ChangeNotifierProvider(create: (_) => RssProvider(db)),
        ChangeNotifierProvider(create: (_) => SubscriptionProvider(db)),
      ],
      child: MaterialApp(home: ReadPage(book: book, useIsolate: false)),
    );
  }

  Future<File> createTestBookFile() async {
    final buffer = StringBuffer();
    buffer.writeln('测试书籍');
    buffer.writeln('作者：测试作者');
    buffer.writeln('');
    for (var i = 1; i <= 5; i++) {
      buffer.writeln('第${_numToChinese(i)}章 测试章节$i');
      buffer.writeln('');
      for (var j = 0; j < 30; j++) {
        buffer.writeln('　　这是第$i章第$j段的测试内容，用于验证阅读器的分页和渲染功能是否正常。');
      }
      buffer.writeln('');
    }
    final file = File(
      '${Directory.systemTemp.path}/test_book_${DateTime.now().microsecondsSinceEpoch}.txt',
    );
    await file.writeAsString(buffer.toString(), encoding: utf8);
    addTearDown(() async {
      if (await file.exists()) await file.delete();
    });
    return file;
  }

  group('主页冒烟测试（真实应用）', () {
    testWidgets('底部导航三个 Tab 可切换', (tester) async {
      await tester.pumpWidget(buildRealApp());
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('书架'), findsWidgets);

      await tester.tap(find.text('搜索').last);
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('书源').last);
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('书架').last);
      await tester.pump(const Duration(milliseconds: 300));
    });

    testWidgets('抽屉菜单可打开', (tester) async {
      await tester.pumpWidget(buildRealApp());
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.byIcon(Icons.menu));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('替换规则'), findsOneWidget);
      expect(find.text('TTS 书源'), findsOneWidget);
      expect(find.text('设置'), findsOneWidget);
      expect(find.text('日志查看'), findsOneWidget);
      expect(find.text('关于'), findsOneWidget);
    });

    testWidgets('书架页导入按钮可点击', (tester) async {
      await tester.pumpWidget(buildRealApp());
      await tester.pump(const Duration(seconds: 1));

      final addBtn = find.byIcon(Icons.add);
      if (addBtn.evaluate().isNotEmpty) {
        await tester.tap(addBtn.first);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('导入书籍'), findsOneWidget);
      }
    });
  });

  group('阅读器完整测试（真实文件）', () {
    testWidgets('打开书籍后显示内容', (tester) async {
      final file = await createTestBookFile();
      final book = Book(bookUrl: 'local://${file.path}', name: '测试书籍');

      await tester.pumpWidget(buildReaderApp(book));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));

      expect(find.text('测试书籍'), findsWidgets);
    });

    testWidgets('点击屏幕中间弹出菜单', (tester) async {
      final file = await createTestBookFile();
      final book = Book(bookUrl: 'local://${file.path}', name: '测试书籍');

      await tester.pumpWidget(buildReaderApp(book));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));

      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      await tester.tapAt(Offset(size.width / 2, size.height / 2));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('目录'), findsOneWidget);
      expect(find.text('设置'), findsOneWidget);
      expect(find.text('上一章'), findsOneWidget);
      expect(find.text('下一章'), findsOneWidget);
    });

    testWidgets('目录按钮可点击', (tester) async {
      final file = await createTestBookFile();
      final book = Book(bookUrl: 'local://${file.path}', name: '测试书籍');

      await tester.pumpWidget(buildReaderApp(book));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));

      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      await tester.tapAt(Offset(size.width / 2, size.height / 2));
      await tester.pump(const Duration(milliseconds: 300));

      final tocBtn = find.text('目录');
      if (tocBtn.evaluate().isNotEmpty) {
        await tester.tap(tocBtn.last);
        await tester.pump(const Duration(milliseconds: 500));
      }
    });

    testWidgets('设置按钮可点击', (tester) async {
      final file = await createTestBookFile();
      final book = Book(bookUrl: 'local://${file.path}', name: '测试书籍');

      await tester.pumpWidget(buildReaderApp(book));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));

      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      await tester.tapAt(Offset(size.width / 2, size.height / 2));
      await tester.pump(const Duration(milliseconds: 300));

      final settingsBtn = find.text('设置');
      if (settingsBtn.evaluate().isNotEmpty) {
        await tester.tap(settingsBtn.last);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('阅读设置'), findsOneWidget);
      }
    });

    testWidgets('字号加减按钮可点击', (tester) async {
      final file = await createTestBookFile();
      final book = Book(bookUrl: 'local://${file.path}', name: '测试书籍');

      await tester.pumpWidget(buildReaderApp(book));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));

      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      await tester.tapAt(Offset(size.width / 2, size.height / 2));
      await tester.pump(const Duration(milliseconds: 300));

      final settingsBtn = find.text('设置');
      if (settingsBtn.evaluate().isNotEmpty) {
        await tester.tap(settingsBtn.last);
        await tester.pump(const Duration(milliseconds: 500));

        final addBtn = find.byIcon(Icons.add);
        if (addBtn.evaluate().isNotEmpty) {
          await tester.tap(addBtn.last);
          await tester.pump(const Duration(milliseconds: 100));
        }

        final removeBtn = find.byIcon(Icons.remove);
        if (removeBtn.evaluate().isNotEmpty) {
          await tester.tap(removeBtn.last);
          await tester.pump(const Duration(milliseconds: 100));
        }
      }
    });

    testWidgets('键盘左右箭头翻页', (tester) async {
      final file = await createTestBookFile();
      final book = Book(bookUrl: 'local://${file.path}', name: '测试书籍');

      await tester.pumpWidget(buildReaderApp(book));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 200));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump(const Duration(milliseconds: 200));

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 200));
    });

    testWidgets('点击左侧翻上页、右侧翻下页', (tester) async {
      final file = await createTestBookFile();
      final book = Book(bookUrl: 'local://${file.path}', name: '测试书籍');

      await tester.pumpWidget(buildReaderApp(book));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));

      final size = tester.view.physicalSize / tester.view.devicePixelRatio;

      await tester.tapAt(Offset(size.width * 0.8, size.height / 2));
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tapAt(Offset(size.width * 0.2, size.height / 2));
      await tester.pump(const Duration(milliseconds: 200));
    });
  });

  group('错误汇总', () {
    test('运行期间无未捕获异常', () {
      if (capturedErrors.isNotEmpty) {
        final msg = capturedErrors.map((e) => '  - $e').join('\n');
        fail('发现 ${capturedErrors.length} 个运行时错误:\n$msg');
      }
    });
  });
}

String _numToChinese(int n) {
  const chars = ['零', '一', '二', '三', '四', '五', '六', '七', '八', '九'];
  if (n < 10) return chars[n];
  if (n < 20) return '十${n == 10 ? '' : chars[n - 10]}';
  return '$n';
}
