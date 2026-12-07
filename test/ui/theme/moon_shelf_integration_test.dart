import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    hide Book, BookGroup;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_group.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/model/progress_write_queue.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/bookshelf/bookshelf_page.dart';
import 'package:legado_windows/ui/bookshelf/moon_book_card.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_chrome.dart';
import 'package:legado_windows/ui/main_menu/moon_main_menu.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:legado_windows/ui/theme/moon_window_chrome.dart';
import 'package:legado_windows/ui/theme/app_background.dart';
import 'package:legado_windows/ui/theme/app_background_config.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/ui/reader/reading_stats_page.dart';
import 'package:legado_windows/ui/settings/app_background_settings.dart';
import 'package:legado_windows/ui/settings/settings_page.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/reader_lifecycle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const bookCount = 80;
  late AppDatabase database;
  late PrivacyModeProvider privacy;
  late TempProgressManager tempProgress;
  var scope = 0;
  var databaseClosed = false;
  Future<void> Function()? closeCurrentApp;
  const renderKey = ValueKey('moon-test-render');
  const transparencyOutput = String.fromEnvironment(
    'MOON_TRANSPARENT_EVIDENCE',
  );
  const visualOutput = String.fromEnvironment(
    'MOON_RENDER_EVIDENCE',
    defaultValue: transparencyOutput,
  );

  setUpAll(() async {
    if (visualOutput.isEmpty) return;
    for (final (family, file) in [
      ('Segoe UI', 'segoeui.ttf'),
      ('Microsoft YaHei UI', 'msyh.ttc'),
      ('Microsoft YaHei', 'msyh.ttc'),
      ('Roboto', 'msyh.ttc'),
    ]) {
      final bytes = await File('C:/Windows/Fonts/$file').readAsBytes();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    final fonts =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final entry in fonts) {
      final loader = FontLoader(entry['family']);
      for (final font in entry['fonts']) {
        loader.addFont(rootBundle.load(font['asset']));
      }
      await loader.load();
    }
    await Directory(visualOutput).create(recursive: true);
  });

  setUp(() async {
    expect(ProgressWriteQueue.pendingCount, 0);
    // A completed static tail still belongs to the previous FakeAsync zone.
    // Reset only after proving that the previous owner left no pending write.
    ProgressWriteQueue.resetForTesting();
    SharedPreferences.setMockInitialValues({
      'app_visual_profile': 'moonHiddenSea',
      'app_dark_mode': false,
      'bookshelf_grid_columns': 6,
      'subscription_builtin_source_suppressed': true,
    });
    ReadConfigProvider.clearAppearancePreload();
    database = AppDatabase.forTesting(NativeDatabase.memory());
    databaseClosed = false;
    await BookDao(database).insertOrUpdateEntities(
      List.generate(
        bookCount,
        (i) => Book(
          bookUrl: i.isEven
              ? 'https://moon.test.invalid/$i'
              : 'local://moon-$i',
          origin: i.isEven ? 'https://moon.test.invalid' : 'loc_book',
          name: '书籍 ${i.toString().padLeft(3, '0')}：用于验证真实书架的长书名',
          author: '作者 $i',
          order: i,
          totalChapterNum: 100,
          durChapterIndex: i == 0 ? 25 : 0,
          durChapterTime: i == 0 ? 1000 : 0,
          durChapterTitle: i == 0 ? '第二十五章' : null,
          latestChapterTitle: i.isEven ? '最新章节 $i' : null,
        ),
      ),
    );
    privacy = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    await privacy.initialize();
    // No read progress is written in these tests; the nonexistent path only
    // provides an isolated TempProgressManager scope for AppDataScope.
    tempProgress = TempProgressManager.forTesting(
      'build/moon-shelf-integration-${scope++}/progress.json',
    );
  });

  tearDown(() async {
    expect(ProgressWriteQueue.pendingCount, 0);
    ReadConfigProvider.clearAppearancePreload();
    tempProgress.resetForTesting();
    privacy.dispose();
    if (!databaseClosed) {
      await database.close().timeout(const Duration(seconds: 5));
    }
  });

  void shelfWidget(String description, WidgetTesterCallback callback) {
    testWidgets(description, (tester) async {
      closeCurrentApp = null;
      try {
        await callback(tester);
      } finally {
        await closeCurrentApp?.call();
      }
    });
  }

  Future<void> settle(WidgetTester tester) async {
    // Real SQLite/asset futures need event-loop time outside fake async.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  BookshelfProvider shelf(WidgetTester tester) =>
      tester.element(find.byType(MainPage)).read<BookshelfProvider>();

  ReadConfigProvider config(WidgetTester tester) =>
      tester.element(find.byType(MainPage)).read<ReadConfigProvider>();

  Finder shelfSearch() => find.byWidgetPredicate(
    (widget) =>
        widget is TextField && widget.decoration?.hintText == '搜索书名或作者…',
  );

  Finder appBackgroundButton() {
    final action = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.label == '应用背景',
    );
    return find.descendant(of: action, matching: find.byType(OutlinedButton));
  }

  Future<void> mount(WidgetTester tester, {bool reader = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);
    Future<void> closeApp() async {
      if (databaseClosed) return;
      try {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await pumpReaderTestTask(
          tester,
          ProgressWriteQueue.flush(),
          '阅读器退出进度必须在关闭数据库前完成',
        );
      } finally {
        await closeReaderTestDatabase(tester, database);
        databaseClosed = true;
      }
    }

    closeCurrentApp = closeApp;
    addTearDown(closeApp);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: privacy),
          if (reader)
            ChangeNotifierProvider(create: (_) => TtsProvider(database)),
        ],
        child: RepaintBoundary(
          key: renderKey,
          child: AppDataScope(database: database, tempProgress: tempProgress),
        ),
      ),
    );
    await settle(tester);
    for (
      var attempt = 0;
      attempt < 100 && shelfSearch().evaluate().isEmpty;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(shelf(tester).isLoading, isFalse);
    expect(shelfSearch(), findsOneWidget);
  }

  void closeOverlay(WidgetTester tester) {
    Navigator.of(tester.element(find.byType(MainPage))).pop();
  }

  shelfWidget('light background preserves the source scene without a wash', (
    tester,
  ) async {
    final directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('moon-scene-'),
    ))!;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() => directory.delete(recursive: true));
    });
    const source = Color(0xFF375E9B);
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(source, BlendMode.src);
    final picture = recorder.endRecording();
    final image = (await tester.runAsync(() => picture.toImage(16, 16)))!;
    final png = (await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.png),
    ))!;
    final file = File('${directory.path}/source.png');
    await tester.runAsync(() => file.writeAsBytes(png.buffer.asUint8List()));
    image.dispose();
    picture.dispose();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(128, 128);
    addTearDown(tester.view.reset);
    const key = ValueKey('source-scene-render');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
        home: RepaintBoundary(
          key: key,
          child: AppBackgroundImage(
            catalog: AppBackgroundCatalog.fallback,
            config: AppBackgroundConfig(userImagePath: file.path, dim: 0),
          ),
        ),
      ),
    );
    for (var attempt = 0; attempt < 100; attempt++) {
      final decoded = tester.widgetList<RawImage>(find.byType(RawImage));
      if (decoded.any((widget) => widget.image?.width == 16)) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(key),
    );
    final rendered = (await tester.runAsync(
      () => boundary.toImage(pixelRatio: 1),
    ))!;
    final pixels = (await tester.runAsync(
      () => rendered.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    for (final y in [16, 64, 112]) {
      final offset = (y * rendered.width + 64) * 4;
      for (final (channel, expected) in [(0, 0x37), (1, 0x5E), (2, 0x9B)]) {
        expect(
          pixels.getUint8(offset + channel),
          closeTo(expected, 1),
          reason: 'Light mode must retain source colors at top and bottom.',
        );
      }
    }
    rendered.dispose();
    expect(tester.takeException(), isNull);
  });

  for (final leaveFullscreen in [false, true]) {
    shelfWidget(
      'real reader return keeps shelf chrome stable fullscreen=$leaveFullscreen',
      (tester) async {
        final directory = (await tester.runAsync(
          () => Directory.systemTemp.createTemp('moon-reader-return-'),
        ))!;
        final originalRoot = PathUtils.projectRoot;
        final originalPrivate = PathUtils.isUsingPrivateStorage;
        PathUtils.init(projectRoot: directory.path);
        PathUtils.usePrivateStorage(false);
        tempProgress.resetForTesting();
        tempProgress = TempProgressManager.forTesting(
          '${directory.path}/progress.json',
        );
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        var fullscreen = false;
        messenger.setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          (call) async =>
              call.method == 'getLanguages' || call.method == 'getVoices'
              ? <dynamic>[]
              : 1,
        );
        messenger.setMockMethodCallHandler(
          const MethodChannel('window_manager'),
          (call) async {
            switch (call.method) {
              case 'isFullScreen':
                return fullscreen;
              case 'isMaximized':
                return false;
              case 'setFullScreen':
                fullscreen = call.arguments['isFullScreen'] as bool;
                // Native resize arrives after the async dispose restoration,
                // including when the plugin omits its fullscreen event.
                final size = Size(1280, fullscreen ? 801 : 800);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  tester.view.physicalSize = size;
                });
            }
            return null;
          },
        );
        addTearDown(() async {
          messenger.setMockMethodCallHandler(
            const MethodChannel('flutter_tts'),
            null,
          );
          messenger.setMockMethodCallHandler(
            const MethodChannel('window_manager'),
            null,
          );
          PathUtils.init(projectRoot: originalRoot);
          PathUtils.usePrivateStorage(originalPrivate);
          await tester.runAsync(() => directory.delete(recursive: true));
        });
        final file = File('${directory.path}/sample.txt');
        await tester.runAsync(
          () => file.writeAsString(
            List.generate(
              12,
              (i) => '第${i + 1}章 返回验证\n\n${'这是用于正文返回回归的合成内容。\n' * 30}',
            ).join('\n'),
          ),
        );
        await tester.runAsync(
          () => BookDao(database).insertOrUpdateEntities([
            Book(
              bookUrl: file.path,
              tocUrl: file.path,
              origin: 'loc_book',
              name: '书籍 本地返回验证',
              author: '作者 返回验证',
              durChapterTime: 2000,
            ),
          ]),
        );
        await mount(tester, reader: true);
        await tester.enterText(shelfSearch(), '书籍');
        await settle(tester);
        final controller = tester.widget<TextField>(shelfSearch()).controller!;
        final focus = tester.widget<TextField>(shelfSearch()).focusNode!;
        final searchRect = tester.getRect(shelfSearch());
        final scroll = tester
            .widget<CustomScrollView>(
              find.byKey(const ValueKey('moon-shelf-scroll')),
            )
            .controller!;
        scroll.jumpTo(220);
        await tester.pump();
        final card = find.byWidgetPredicate(
          (widget) =>
              widget is MoonBookCard && widget.book.bookUrl == file.path,
        );
        await tester.ensureVisible(card);
        await tester.pump();
        final scrollOffset = scroll.offset;
        await tester.tap(card);
        for (
          var attempt = 0;
          attempt < 400 && find.byType(ReadView).evaluate().isEmpty;
          attempt++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 10));
        }
        expect(find.byType(ReadPage), findsOneWidget);
        expect(
          find.byType(ReadView),
          findsOneWidget,
          reason: 'Production local loading and pagination must finish.',
        );
        Finder pageSearch() => find.descendant(
          of: find.byType(BookshelfPage, skipOffstage: false),
          matching: find.byType(TextField, skipOffstage: false),
          skipOffstage: false,
        );
        expect(
          pageSearch(),
          findsNothing,
          reason: 'A pushed reader must not insert a second shelf search row.',
        );
        expect(focus.hasFocus, isFalse);
        if (leaveFullscreen) {
          await tester.sendKeyEvent(LogicalKeyboardKey.f11);
          await settle(tester);
          expect(fullscreen, isTrue);
          expect(
            find.byKey(const ValueKey('moon-window-caption')),
            findsNothing,
          );
          // A route-level return exercises dispose restoring the fullscreen session.
          Navigator.of(tester.element(find.byType(ReadPage))).pop();
        } else {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        }
        for (var frame = 0; frame < 12; frame++) {
          await tester.pump(const Duration(milliseconds: 35));
          expect(
            pageSearch(),
            findsNothing,
            reason: 'No temporary page search during either pop transition.',
          );
          final fields = shelfSearch().evaluate();
          expect(fields.length, lessThanOrEqualTo(1));
        }
        await settle(tester);
        expect(fullscreen, isFalse);
        expect(find.byType(ReadPage), findsNothing);
        expect(pageSearch(), findsNothing);
        expect(shelfSearch(), findsOneWidget);
        expect(tester.getRect(shelfSearch()), searchRect);
        expect(
          tester.widget<TextField>(shelfSearch()).controller,
          same(controller),
        );
        expect(controller.text, '书籍');
        expect(shelf(tester).searchKeyword, '书籍');
        expect(scroll.offset, scrollOffset);
        expect(
          focus.hasFocus,
          isFalse,
          reason: 'Returning should not steal focus into the caption.',
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  shelfWidget(
    'caption search keeps one field, selection Escape and route focus',
    (tester) async {
      await mount(tester);
      expect(tester.getRect(shelfSearch()).bottom, lessThanOrEqualTo(52));
      expect(
        tester.getRect(find.byTooltip('关闭窗口')).right,
        greaterThan(tester.view.physicalSize.width - 16),
        reason: 'Window controls stay at the right edge on a wide caption.',
      );
      expect(
        find.ancestor(of: shelfSearch(), matching: find.byType(BookshelfPage)),
        findsNothing,
      );
      await tester.enterText(shelfSearch(), '书籍');
      await settle(tester);
      final controller = tester.widget<TextField>(shelfSearch()).controller;
      final focus = tester.widget<TextField>(shelfSearch()).focusNode!;
      await tester.tap(find.byKey(const ValueKey('moon-multiselect')));
      await tester.ensureVisible(find.byType(MoonBookCard).first);
      await tester.tap(find.byType(MoonBookCard).first);
      await tester.tap(shelfSearch());
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.text('已选择 1 本'), findsNothing);
      expect(shelf(tester).searchKeyword, '书籍');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(shelf(tester).searchKeyword, isEmpty);
      await tester.enterText(shelfSearch(), '作者 17');
      await settle(tester);
      final refresh = find.byTooltip('刷新书架');
      await tester.tap(refresh);
      await settle(tester);
      Focus.of(
        tester.element(
          find.descendant(of: refresh, matching: find.byType(Icon)),
        ),
      ).requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      final appearance = find.byTooltip('切换应用深浅模式');
      Focus.of(
        tester.element(
          find.descendant(of: appearance, matching: find.byType(Icon)),
        ),
      ).requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(shelf(tester).searchKeyword, isEmpty);
      expect(controller!.text, isEmpty);
      await tester.enterText(shelfSearch(), '作者 17');
      await settle(tester);
      await tester.tap(find.text('设置').first);
      await settle(tester);
      expect(shelfSearch(), findsNothing);
      expect(focus.hasFocus, isFalse);
      await tester.tap(find.byTooltip('返回'));
      await settle(tester);
      expect(
        tester.widget<TextField>(shelfSearch()).controller,
        same(controller),
      );
      expect(controller.text, '作者 17');
      await tester.tap(find.text('发现').first);
      await settle(tester);
      expect(shelfSearch(), findsNothing);
      expect(focus.hasFocus, isFalse);
      await tester.tap(find.text('书架').first);
      await settle(tester);
      expect(controller.text, '作者 17');
      expect(shelf(tester).books.single.author, '作者 17');
      expect(tester.takeException(), isNull);
    },
  );

  shelfWidget(
    'caption blank beside search drags without stealing text gestures',
    (tester) async {
      const channel = MethodChannel('window_manager');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'isFullScreen' || 'isMaximized' => false,
          _ => null,
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await mount(tester);
      tester.view.physicalSize = const Size(1200, 800);
      await settle(tester);
      final field = tester.getRect(shelfSearch());
      final rightBlank = tester.getRect(
        find.byKey(const ValueKey('moon-window-drag-space')),
      );
      final gap = Offset((field.right + rightBlank.left) / 2, field.center.dy);
      expect(gap.dx - field.right, greaterThan(30));
      calls.clear();
      await tester.dragFrom(gap, const Offset(50, 0));
      await tester.pumpAndSettle();
      expect(calls.map((call) => call.method), contains('startDragging'));
      calls.clear();
      await tester.tapAt(gap);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(gap);
      await tester.pumpAndSettle();
      expect(calls.map((call) => call.method), contains('maximize'));
      calls.clear();
      await tester.enterText(shelfSearch(), '书籍');
      await tester.drag(shelfSearch(), const Offset(50, 0));
      await settle(tester);
      expect(calls.any((call) => call.method == 'startDragging'), isFalse);
      expect(tester.widget<TextField>(shelfSearch()).controller!.text, '书籍');
      expect(tester.takeException(), isNull);
    },
  );

  shelfWidget(
    'fullscreen moves the single shelf field without losing its query',
    (tester) async {
      var fullscreen = false;
      const channel = MethodChannel('window_manager');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => switch (call.method) {
          'isFullScreen' => fullscreen,
          'isMaximized' => false,
          _ => null,
        },
      );
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await mount(tester);
      await tester.enterText(shelfSearch(), '作者 17');
      await settle(tester);
      final controller = tester.widget<TextField>(shelfSearch()).controller;
      fullscreen = true;
      tester.view.physicalSize = const Size(1280, 801);
      await settle(tester);
      expect(find.byKey(const ValueKey('moon-window-caption')), findsNothing);
      expect(shelfSearch(), findsOneWidget);
      expect(
        find.ancestor(of: shelfSearch(), matching: find.byType(BookshelfPage)),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(shelfSearch()).controller,
        same(controller),
      );
      fullscreen = false;
      tester.view.physicalSize = const Size(1280, 800);
      await settle(tester);
      expect(tester.getRect(shelfSearch()).bottom, lessThanOrEqualTo(52));
      expect(shelf(tester).searchKeyword, '作者 17');
      expect(tester.takeException(), isNull);
    },
  );

  shelfWidget('default scene keeps selected navigation readable with shadows', (
    tester,
  ) async {
    await mount(tester);
    tester.view.physicalSize = const Size(1280, 1000);
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    final navigation = find.text('书架').first;
    Future<void> inspect(String state) async {
      await settle(tester);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(renderKey),
      );
      final image = (await tester.runAsync(
        () => boundary.toImage(pixelRatio: 1),
      ))!;
      final pixels = (await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      ))!;
      final rect = tester.getRect(navigation);
      final point = rect.centerLeft - const Offset(2, 0);
      final offset = (point.dy.floor() * image.width + point.dx.floor()) * 4;
      final background = Color.fromARGB(
        255,
        pixels.getUint8(offset),
        pixels.getUint8(offset + 1),
        pixels.getUint8(offset + 2),
      ).computeLuminance();
      final paragraph = tester.renderObject<RenderParagraph>(navigation);
      final foreground = paragraph.text.style!.color!.computeLuminance();
      image.dispose();
      expect(
        (foreground + .05) / (background + .05),
        greaterThanOrEqualTo(4.5),
        reason: 'Default blue glass selected navigation: $state',
      );
    }

    await inspect('rest');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(1, 1));
    await mouse.moveTo(tester.getCenter(navigation));
    await inspect('hover');
    final focus = Focus.of(tester.element(navigation));
    focus.requestFocus();
    await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
    await inspect('focus');
    focus.unfocus();
    await mouse.removePointer();
    debugDisableShadows = true;
    expect(tester.takeException(), isNull);
  });

  shelfWidget(
    'responsive background preview follows the real window and preserves preferences',
    (tester) async {
      await mount(tester);
      final provider = config(tester);
      await provider.setAppBackground(
        provider.appBackground.copyWith(
          fit: AppBackgroundFit.contain,
          dim: .25,
        ),
      );
      final background = provider.appBackground;
      final reader = provider.globalConfig;
      final preferences = await SharedPreferences.getInstance();
      final saved = preferences.getString('app_background_preferences_v1');
      await tester.tap(find.text('设置').first);
      await settle(tester);
      final backgroundButton = appBackgroundButton();
      await tester.ensureVisible(backgroundButton);
      await settle(tester);
      await tester.tap(backgroundButton);
      await settle(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 1.25;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final size in [
        const Size(1280, 1000),
        const Size(640, 720),
        const Size(640, 1000),
      ]) {
        tester.view.physicalSize = size;
        await settle(tester);
        final scene = tester.getSize(
          find
              .descendant(
                of: find.byType(AppThemeBackdrop),
                matching: find.byType(AppBackgroundImage),
              )
              .first,
        );
        final preview = tester.getSize(
          find.byKey(const ValueKey('app-background-preview')),
        );
        expect(scene, size);
        expect(preview.aspectRatio, closeTo(scene.aspectRatio, .001));
        expect(preview.height, lessThanOrEqualTo(320.001));
        expect(provider.appBackground, background);
        expect(provider.globalConfig, same(reader));
        expect(preferences.getString('app_background_preferences_v1'), saved);
        expect(tester.takeException(), isNull);
      }
      await provider.setAppDarkMode(true);
      await settle(tester);
      expect(provider.appBackground, background);
      expect(preferences.getString('app_background_preferences_v1'), saved);
      expect(tester.takeException(), isNull);
    },
  );

  if (visualOutput.isNotEmpty && transparencyOutput.isEmpty) {
    shelfWidget('render responsive background samples', (tester) async {
      await mount(tester);
      const baseline = bool.fromEnvironment('MOON_RESPONSIVE_BASELINE');
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = true);
      Future<void> save(String name) async {
        await settle(tester);
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(renderKey),
        );
        final image = (await tester.runAsync(
          () => boundary.toImage(pixelRatio: 1),
        ))!;
        final png = await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.png),
        );
        File(
          '$visualOutput/$name.png',
        ).writeAsBytesSync(png!.buffer.asUint8List());
        image.dispose();
        expect(tester.takeException(), isNull);
      }

      for (final (name, size, fit, dark) in [
        (
          'wide-cover-1280x1000',
          const Size(1280, 1000),
          AppBackgroundFit.cover,
          false,
        ),
        (
          'narrow-cover-640x720',
          const Size(640, 720),
          AppBackgroundFit.cover,
          false,
        ),
        (
          'long-cover-640x1000',
          const Size(640, 1000),
          AppBackgroundFit.cover,
          false,
        ),
        (
          'long-contain-640x1000',
          const Size(640, 1000),
          AppBackgroundFit.contain,
          false,
        ),
        (
          'long-dark-cover-640x1000',
          const Size(640, 1000),
          AppBackgroundFit.cover,
          true,
        ),
      ]) {
        if (baseline && name != 'long-cover-640x1000') continue;
        tester.view.physicalSize = size;
        await config(tester).setAppBackground(
          config(tester).appBackground.copyWith(fit: fit, dim: .25),
        );
        await config(tester).setAppDarkMode(dark);
        await save(name);
      }
      await config(tester).setAppDarkMode(false);
      await config(tester).setAppBackground(
        config(tester).appBackground.copyWith(fit: AppBackgroundFit.contain),
      );
      tester.platformDispatcher.textScaleFactorTestValue = 1.25;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.tap(find.byTooltip('设置').first);
      await settle(tester);
      final backgroundButton = appBackgroundButton();
      await tester.ensureVisible(backgroundButton);
      await settle(tester);
      await tester.tap(backgroundButton);
      await save('settings-contain-long-125');
      debugDisableShadows = true;
    });

    shelfWidget('render current real-font shell samples', (tester) async {
      await mount(tester);
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = true);
      Future<void> save(String name) async {
        await settle(tester);
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(renderKey),
        );
        final image = (await tester.runAsync(
          () => boundary.toImage(pixelRatio: 1),
        ))!;
        final png = await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.png),
        );
        File(
          '$visualOutput/$name.png',
        ).writeAsBytesSync(png!.buffer.asUint8List());
        image.dispose();
        expect(tester.takeException(), isNull);
      }

      tester.view.physicalSize = const Size(1280, 1000);
      await save('258-default-light-1280x1000');
      await config(tester).setAppDarkMode(true);
      await save('258-default-dark-1280x1000');
      await config(tester).setAppDarkMode(false);
      tester.view.physicalSize = const Size(640, 720);
      tester.platformDispatcher.textScaleFactorTestValue = 1.25;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await save('258-narrow-light-640x720-125');
      expect(find.byType(MoonWindowChrome), findsOneWidget);
      debugDisableShadows = true;
    });
  }

  shelfWidget(
    'navigation transmits its scene without a wash even for custom images',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.reset);
      for (final dark in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: dark
                ? AppTheme.dark(profile: AppVisualProfile.moonHiddenSea)
                : AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
            home: MoonSceneScope(
              needsTextBacking: true,
              child: RepaintBoundary(
                key: renderKey,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Row(
                      children: List.generate(
                        128,
                        (i) => Expanded(
                          child: ColoredBox(
                            color: i.isEven
                                ? const Color(0xFF315784)
                                : const Color(0xFF8DABC7),
                          ),
                        ),
                      ),
                    ),
                    MoonFrame(
                      selectedIndex: 0,
                      onSelected: (_) {},
                      onOpenMenu: () {},
                      onSettings: () {},
                      onStats: () {},
                      onImport: () {},
                      privateMode: false,
                      child: const SizedBox.expand(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(BackdropFilter), findsNothing);
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(renderKey),
        );
        final image = (await tester.runAsync(
          () => boundary.toImage(pixelRatio: 1),
        ))!;
        final pixels = (await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
        ))!;
        for (final x in [40, 50, 60, 70]) {
          final inside = (580 * image.width + x) * 4;
          final outside = (580 * image.width + x + 200) * 4;
          expect(
            List.generate(4, (c) => pixels.getUint8(inside + c)),
            List.generate(4, (c) => pixels.getUint8(outside + c)),
            reason:
                'The navigation must preserve the same scene color and detail.',
          );
        }
        image.dispose();
        expect(tester.takeException(), isNull);
      }
    },
  );

  if (transparencyOutput.isNotEmpty) {
    shelfWidget('render transparent navigation on the actual home page', (
      tester,
    ) async {
      await mount(tester);
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = true);
      for (final (dark, size, name) in [
        (false, const Size(1280, 800), 'glass-home-light'),
        (true, const Size(1280, 800), 'glass-home-dark'),
        (false, const Size(640, 720), 'glass-home-narrow-125'),
      ]) {
        tester.view.physicalSize = size;
        tester.platformDispatcher.textScaleFactorTestValue = size.width < 1000
            ? 1.25
            : 1;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await config(tester).setAppDarkMode(dark);
        await settle(tester);
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(renderKey),
        );
        final image = (await tester.runAsync(
          () => boundary.toImage(pixelRatio: 1),
        ))!;
        final png = (await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.png),
        ))!;
        await tester.runAsync(() async {
          await File(
            '$transparencyOutput/$name.png',
          ).writeAsBytes(png.buffer.asUint8List());
        });
        image.dispose();
        expect(tester.takeException(), isNull);
      }
      debugDisableShadows = true;
    });
  }

  shelfWidget(
    'night presentation preserves background and only the title uses frost',
    (tester) async {
      await mount(tester);
      final background = config(tester).appBackground;
      final reader = config(tester).globalConfig;
      final saved = (await SharedPreferences.getInstance()).getString(
        'app_background_preferences_v1',
      );
      final filters = find.byType(BackdropFilter);
      expect(filters, findsOneWidget);
      final sizes = tester
          .renderObjectList<RenderBox>(filters)
          .map((box) => box.size);
      expect(sizes, contains(const Size(1280, 52)));
      expect(sizes, isNot(contains(const Size(183, 732))));
      expect(
        find.descendant(of: find.byType(MoonFrame), matching: filters),
        findsNothing,
      );
      expect(
        find.descendant(of: find.byType(BookshelfPage), matching: filters),
        findsNothing,
        reason: 'Scrolling cards must not each filter the scene.',
      );
      Future<double> sceneLight() async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(renderKey),
        );
        final image = (await tester.runAsync(
          () => boundary.toImage(pixelRatio: 1),
        ))!;
        final pixels = (await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
        ))!;
        final offset = (100 * image.width + 1000) * 4;
        final color = Color.fromARGB(
          255,
          pixels.getUint8(offset),
          pixels.getUint8(offset + 1),
          pixels.getUint8(offset + 2),
        );
        image.dispose();
        return color.computeLuminance();
      }

      final light = await sceneLight();
      await config(tester).setAppDarkMode(true);
      await settle(tester);
      expect(await sceneLight(), lessThan(light * .7));
      expect(config(tester).appBackground, background);
      expect(config(tester).globalConfig, same(reader));
      expect(
        (await SharedPreferences.getInstance()).getString(
          'app_background_preferences_v1',
        ),
        saved,
      );
      expect(tester.takeException(), isNull);
    },
  );

  shelfWidget('moon shelf keeps real filters, sort, list and batch actions', (
    tester,
  ) async {
    await mount(tester);
    expect(find.byType(MoonFrame), findsOneWidget);
    expect(shelf(tester).books, hasLength(bookCount));
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('moon-continue')))
          .onPressed,
      isNotNull,
    );

    await tester.enterText(shelfSearch(), '作者 17');
    await settle(tester);
    expect(shelf(tester).books.single.author, '作者 17');
    expect(find.byType(MoonBookCard), findsOneWidget);
    await tester.tap(find.byTooltip('清空搜索'));
    await settle(tester);
    expect(shelf(tester).books, hasLength(bookCount));

    await tester.tap(find.widgetWithText(ChoiceChip, '本地'));
    await settle(tester);
    expect(shelf(tester).selectedGroupId, BookGroup.idLocal);
    expect(shelf(tester).books, hasLength(bookCount ~/ 2));
    expect(
      shelf(tester).books.every((book) => book.origin == 'loc_book'),
      isTrue,
    );

    await tester.tap(find.byTooltip('书架排序'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is CheckedPopupMenuItem<BookshelfSort> &&
            widget.value == BookshelfSort.name,
      ),
    );
    await settle(tester);
    expect(shelf(tester).sortBy, BookshelfSort.name);
    expect(shelf(tester).books.first.name, startsWith('书籍 001'));
    expect(
      (await SharedPreferences.getInstance()).getInt('bookshelf_sort_mode'),
      BookshelfSort.name.index,
    );

    await tester.tap(find.byTooltip('列表视图'));
    await settle(tester);
    expect(shelf(tester).viewMode, BookshelfView.list);
    expect(find.byType(MoonBookCard), findsNothing);
    expect(
      find.widgetWithText(ListTile, shelf(tester).books.first.name),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('网格视图'));
    await settle(tester);

    await tester.ensureVisible(find.byType(MoonBookCard).first);
    await tester.tap(
      find.byType(MoonBookCard).first,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    for (final label in ['阅读', '书籍详情', '多选', '管理分组', '删除']) {
      expect(find.text(label), findsWidgets);
    }
    await tester.tap(find.text('多选').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(MoonBookCard).at(1));
    await tester.pump();
    expect(find.text('已选择 2 本'), findsWidgets);
    expect(
      tester
          .widgetList<MoonBookCard>(find.byType(MoonBookCard))
          .where((card) => card.selected),
      hasLength(2),
    );

    await tester.tap(find.byTooltip('批量移动到分组'));
    await settle(tester);
    expect(find.text('批量操作 2 本书'), findsOneWidget);
    closeOverlay(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('批量删除'));
    await tester.pumpAndSettle();
    expect(find.text('确定删除选中的 2 本书？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(await BookDao(database).getAllBooks(), hasLength(bookCount));

    await tester.tap(find.text('导入书籍'));
    await tester.pumpAndSettle();
    expect(find.text('导入文件（多选）'), findsOneWidget);
    expect(find.text('导入文件夹'), findsOneWidget);
    closeOverlay(tester);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  shelfWidget(
    'moon query, selection, state and scroll survive theme and tabs',
    (tester) async {
      await mount(tester);
      final originalState = tester.state(find.byType(BookshelfPage));
      await tester.enterText(shelfSearch(), '书籍');
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('moon-multiselect')));
      await tester.pump();
      await Scrollable.ensureVisible(
        tester.element(find.byType(MoonBookCard).first),
        alignment: .5,
      );
      await tester.pump();
      await tester.tap(find.byType(MoonBookCard).first);
      await tester.pump();
      final scroll = tester
          .widget<CustomScrollView>(
            find.byKey(const ValueKey('moon-shelf-scroll')),
          )
          .controller!;
      scroll.jumpTo(220);
      await tester.pump();

      await config(tester).setAppDarkMode(true);
      await settle(tester);
      expect(
        identical(originalState, tester.state(find.byType(BookshelfPage))),
        isTrue,
      );
      expect(shelf(tester).searchKeyword, '书籍');
      expect(scroll.offset, 220);
      await config(tester).setAppDarkMode(false);
      await settle(tester);
      expect(
        identical(originalState, tester.state(find.byType(BookshelfPage))),
        isTrue,
      );
      expect(tester.widget<TextField>(shelfSearch()).controller!.text, '书籍');
      expect(find.text('已选择 1 本'), findsWidgets);
      expect(scroll.offset, 220);

      await tester.tap(find.text('发现').first);
      await settle(tester);
      expect(tester.widget<MoonFrame>(find.byType(MoonFrame)).selectedIndex, 1);
      await tester.tap(find.text('书架').first);
      await settle(tester);
      expect(
        identical(originalState, tester.state(find.byType(BookshelfPage))),
        isTrue,
      );
      expect(shelf(tester).searchKeyword, '书籍');
      expect(scroll.offset, 220);
      expect(find.text('已选择 1 本'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  shelfWidget(
    'moon shelf stays lazy and fits 640 logical pixels at 125 percent',
    (tester) async {
      await mount(tester);
      expect(find.byType(MoonBookCard).evaluate().length, lessThan(30));
      tester.view.devicePixelRatio = 1.5;
      tester.view.physicalSize = const Size(960, 1080);
      tester.platformDispatcher.textScaleFactorTestValue = 1.25;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await config(tester).setAppDarkMode(true);
      await settle(tester);
      expect(find.byTooltip('书架'), findsOneWidget);
      expect(find.byType(MoonBookCard).evaluate().length, lessThan(30));
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('书架排序'));
      await tester.pumpAndSettle();
      expect(
        find.byType(CheckedPopupMenuItem<BookshelfSort>),
        findsNWidgets(4),
      );
      expect(tester.takeException(), isNull);
      closeOverlay(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('moon-multiselect')));
      await tester.pump();
      await Scrollable.ensureVisible(
        tester.element(find.byType(MoonBookCard).first),
        alignment: .5,
      );
      await tester.pump();
      await tester.tap(find.byType(MoonBookCard).first);
      await tester.pump();
      expect(find.text('已选择 1 本'), findsWidgets);
      expect(find.byTooltip('批量删除'), findsOneWidget);
      expect(
        tester.getRect(find.byTooltip('批量删除')).bottom,
        lessThanOrEqualTo(720),
      );
      expect(tester.takeException(), isNull);
    },
  );

  shelfWidget('moon navigation hit targets, keyboard focus and return routes', (
    tester,
  ) async {
    await mount(tester);
    for (final (label, index) in [('发现', 1), ('书源', 2), ('订阅', 3), ('书架', 0)]) {
      await tester.tap(find.text(label).first);
      await settle(tester);
      expect(
        tester.widget<MoonFrame>(find.byType(MoonFrame)).selectedIndex,
        index,
      );
      expect(tester.takeException(), isNull);
    }
    await tester.tap(shelfSearch());
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    expect(FocusManager.instance.primaryFocus, isNotNull);
    expect(
      tester.widget<TextField>(shelfSearch()).focusNode!.hasFocus,
      isFalse,
    );
    // Start from another shelf control so the shortcut is tested through focus,
    // rather than by calling its callback.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(tester.widget<TextField>(shelfSearch()).focusNode!.hasFocus, isTrue);
    await tester.enterText(shelfSearch(), '作者 17');
    await settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    expect(shelf(tester).searchKeyword, isEmpty);
    expect(shelf(tester).books, hasLength(bookCount));

    await tester.tap(find.text('设置').first);
    await settle(tester);
    final backgroundButton = appBackgroundButton();
    await tester.ensureVisible(backgroundButton);
    await settle(tester);
    await tester.tap(backgroundButton);
    await settle(tester);
    expect(find.byType(AppBackgroundSettingsPage), findsOneWidget);
    expect(find.byTooltip('关闭窗口'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await settle(tester);
    expect(find.byType(AppBackgroundSettingsPage), findsNothing);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.byType(MoonFrame), findsOneWidget);
    await tester.tap(find.text('统计').first);
    await settle(tester);
    expect(find.byType(ReadingStatsPage), findsOneWidget);
    expect(find.byTooltip('关闭窗口'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await settle(tester);
    await tester.tap(find.text('主菜单').first);
    await tester.pumpAndSettle();
    expect(find.byType(MoonMainMenu), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  shelfWidget(
    'moon main menu keeps supplementary tools at wide and compact widths',
    (tester) async {
      await mount(tester);
      for (final width in [1280.0, 640.0]) {
        tester.view.physicalSize = Size(width, 800);
        await tester.pumpAndSettle();
        final menu = width < 1060 ? find.byTooltip('主菜单') : find.text('主菜单');
        await tester.tap(menu.first);
        await tester.pumpAndSettle();
        final drawer = find.byType(MoonMainMenu);
        Finder inside(String value) =>
            find.descendant(of: drawer, matching: find.text(value));
        expect(inside('主要'), findsNothing);
        for (final section in ['书源与规则', '阅读工具', '系统']) {
          expect(inside(section), findsOneWidget);
        }
        for (final duplicate in ['书架', '发现', '书源', '订阅', '阅读统计', '设置']) {
          expect(inside(duplicate), findsNothing);
        }
        for (final tool in [
          '批量换源',
          '分组管理',
          '书源订阅',
          '替换规则',
          '章节规则',
          'RSS 阅读',
          'TTS 书源',
          '隐私模式',
          '日志查看',
          '关于',
        ]) {
          expect(inside(tool), findsOneWidget);
        }
        final scrollArea = find.descendant(
          of: drawer,
          matching: find.byType(ListView),
        );
        for (
          var attempt = 0;
          attempt < 8 && inside('关于').hitTestable().evaluate().isEmpty;
          attempt++
        ) {
          await tester.drag(scrollArea, const Offset(0, -180));
          await tester.pumpAndSettle();
        }
        expect(inside('关于').hitTestable(), findsOneWidget);
        await tester.tap(inside('关于'));
        await tester.pumpAndSettle();
        expect(find.text('关于 Legado'), findsOneWidget);
        closeOverlay(tester);
        await tester.pumpAndSettle();
        expect(find.byType(MoonFrame), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  shelfWidget('moon text stays readable over a bright custom background', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('moon-ui-white-');
    addTearDown(() => directory.deleteSync(recursive: true));
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.white, BlendMode.src);
    final picture = recorder.endRecording();
    final white = await tester.runAsync(() => picture.toImage(16, 16));
    final png = await tester.runAsync(
      () => white!.toByteData(format: ui.ImageByteFormat.png),
    );
    final file = File('${directory.path}/white.png')
      ..writeAsBytesSync(png!.buffer.asUint8List());
    white!.dispose();
    picture.dispose();
    await mount(tester);
    tester.view.physicalSize = const Size(1280, 1100);
    await tester.pump();
    final originalReader = config(tester).globalConfig;
    await config(tester).setAppBackground(
      config(tester).appBackground.copyWith(userImagePath: file.path, dim: -.2),
    );
    await settle(tester);
    final chosen = config(tester).appBackground;
    final findings = <String, double>{};
    double? lightScene;
    const evidence = String.fromEnvironment('MOON_UI_EVIDENCE');

    Future<void> inspect(
      String state,
      List<Finder> labels, {
      bool saveEvidence = false,
    }) async {
      await tester.pump();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(renderKey),
      );
      final image = (await tester.runAsync(
        () => boundary.toImage(pixelRatio: 1),
      ))!;
      final bytes = await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      Color pixel(Offset point) {
        final offset = (point.dy.floor() * image.width + point.dx.floor()) * 4;
        return Color.fromARGB(
          255,
          bytes!.getUint8(offset),
          bytes.getUint8(offset + 1),
          bytes.getUint8(offset + 2),
        );
      }

      if (saveEvidence && evidence.isNotEmpty) {
        final encoded = await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.png),
        );
        File(
          '$evidence/$state.png',
        ).writeAsBytesSync(encoded!.buffer.asUint8List());
      }
      final scene = pixel(const Offset(1000, 100)).computeLuminance();
      if (!config(tester).isAppDarkMode) {
        expect(
          scene,
          greaterThan(.8),
          reason: 'Light mode keeps a bright image.',
        );
        lightScene = scene;
      } else {
        expect(
          scene,
          lessThan(lightScene! * .7),
          reason: 'Night presentation changes exposure without changing dim.',
        );
      }
      for (final label in labels) {
        final paragraph = tester.renderObject<RenderParagraph>(label);
        final rect = tester.getRect(label);
        final foreground = paragraph.text.style!.color!;
        final background = pixel(rect.centerLeft - const Offset(2, 0));
        final a = foreground.computeLuminance(),
            b = background.computeLuminance();
        findings['$state: ${paragraph.text.toPlainText()}'] =
            (a > b ? a + .05 : b + .05) / (a > b ? b + .05 : a + .05);
      }
      image.dispose();
    }

    for (final dark in [false, true]) {
      await config(tester).setAppDarkMode(dark);
      await settle(tester);
      final card = find.byType(MoonBookCard).first;
      await inspect('bright-shelf-$dark', [
        find.text('在书中，\n遇见更大的世界'),
        find.text('阅读，是一场永不落幕的旅行'),
        find.text('共 ${shelf(tester).books.length} 本'),
        find.descendant(of: card, matching: find.textContaining('书籍')).first,
        find.descendant(of: card, matching: find.textContaining('作者')).first,
        find.text('发现').first,
        find.text('书架').first,
        find.text('搜索书名或作者…'),
      ], saveEvidence: true);
      final local = find.widgetWithText(ChoiceChip, '本地');
      await tester.tap(local);
      await settle(tester);
      expect(tester.widget<ChoiceChip>(local).selected, isTrue);
      await inspect('selected-$dark', [find.text('本地')]);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(1, 1));
      await mouse.moveTo(tester.getCenter(local));
      await tester.pumpAndSettle();
      await inspect('chip-hover-$dark', [find.text('本地')]);
      final chipFocus = Focus.of(tester.element(find.text('本地')));
      chipFocus.requestFocus();
      await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(chipFocus.hasFocus, isTrue);
      expect(
        FocusManager.instance.highlightMode,
        FocusHighlightMode.traditional,
      );
      await inspect('chip-focus-$dark', [find.text('本地')]);
      chipFocus.unfocus();
      final navigation = find.text('书架').first;
      await mouse.moveTo(tester.getCenter(navigation));
      await tester.pumpAndSettle();
      await inspect('nav-hover-$dark', [navigation]);
      final navigationFocus = Focus.of(tester.element(navigation));
      navigationFocus.requestFocus();
      await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(navigationFocus.hasFocus, isTrue);
      await inspect('nav-focus-$dark', [navigation]);
      navigationFocus.unfocus();
      await mouse.removePointer();
    }
    expect(config(tester).appBackground, chosen);
    expect(config(tester).globalConfig, same(originalReader));
    if (evidence.isNotEmpty) {
      File('$evidence/contrast.txt').writeAsStringSync(
        findings.entries
            .map((entry) => '${entry.key}: ${entry.value}')
            .join('\n'),
      );
    }
    for (final finding in findings.entries) {
      expect(finding.value, greaterThanOrEqualTo(4.5), reason: finding.key);
    }
    expect(tester.takeException(), isNull);
  });
}
