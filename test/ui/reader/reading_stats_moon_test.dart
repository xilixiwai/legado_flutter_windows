import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/config/app_constants.dart';
import 'package:legado_windows/data/dao/reading_session_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/ui/reader/reading_stats_page.dart';
import 'package:legado_windows/ui/theme/app_background.dart';
import 'package:legado_windows/ui/theme/app_background_config.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _renderKey = ValueKey('moon-reading-stats-render');
const _renderDirectory = String.fromEnvironment('MOON_READER_RENDER_EVIDENCE');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase database;
  late PrivacyModeProvider privacy;

  setUpAll(() async {
    if (_renderDirectory.isEmpty) return;
    for (final family in ['Microsoft YaHei UI', 'Microsoft YaHei', 'Roboto']) {
      final bytes = await File('C:/Windows/Fonts/msyh.ttc').readAsBytes();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final entry in manifest) {
      final loader = FontLoader(entry['family']);
      for (final font in entry['fonts']) {
        loader.addFont(rootBundle.load(font['asset']));
      }
      await loader.load();
    }
    await Directory(_renderDirectory).create(recursive: true);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    privacy = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    await privacy.initialize();
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
    privacy.dispose();
  });

  Future<void> mount(
    WidgetTester tester, {
    AppDatabase? scopedDatabase,
    AppVisualProfile profile = AppVisualProfile.moonHiddenSea,
    bool dark = false,
    bool bright = false,
    Size size = const Size(1280, 1000),
    double textScale = 1,
    ValueNotifier<bool>? pageVisible,
    ValueNotifier<Offset>? sceneOffset,
    bool solid = false,
    ValueNotifier<bool>? denseVisible,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    await tester.pumpWidget(
      _app(
        database: scopedDatabase ?? database,
        privacy: privacy,
        profile: profile,
        dark: dark,
        bright: bright,
        textScale: textScale,
        pageVisible: pageVisible,
        sceneOffset: sceneOffset,
        solid: solid,
        denseVisible: denseVisible,
      ),
    );
    if (denseVisible != null) {
      await tester.tap(find.text('打开统计'));
      // DAO I/O must advance outside fake time before waiting for the route
      // animation; its loading spinner intentionally keeps scheduling frames.
      await tester.pump();
    }
    await _waitForLoaded(tester);
    if ((_renderDirectory.isNotEmpty || sceneOffset != null) &&
        !bright &&
        !solid &&
        profile == AppVisualProfile.moonHiddenSea) {
      await _waitForSceneImage(tester);
    }
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      tester.view.reset();
    });
  }

  Future<Color> readRootPixel(WidgetTester tester, Offset point) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_renderKey),
    );
    final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1));
    final data = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    final bytes = data!.buffer.asUint8List();
    const width = 1280;
    final offset = (point.dy.toInt() * width + point.dx.toInt()) * 4;
    final color = Color.fromARGB(
      bytes[offset + 3],
      bytes[offset],
      bytes[offset + 1],
      bytes[offset + 2],
    );
    image!.dispose();
    return color;
  }

  for (final viewport in [
    (const Size(800, 600), 1.0),
    (const Size(640, 900), 1.5),
  ]) {
    testWidgets(
      'U1 keeps the header fixed and back clickable after scrolling at $viewport',
      (tester) async {
        final denseVisible = ValueNotifier(false);
        addTearDown(denseVisible.dispose);
        await tester.runAsync(() async {
          final dao = ReadingSessionDao(database);
          for (var index = 0; index < 16; index++) {
            await dao.insertSession(
              bookUrl: 'fixture:fixed-header-$index',
              bookName: '固定页头样本 $index',
              durationMs: 60000 - index,
              wordsRead: 100,
            );
          }
        });
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = viewport.$1;
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          tester.view.reset();
        });
        // Reserve the production chrome's 52 logical pixels above the page.
        await tester.pumpWidget(
          Padding(
            padding: const EdgeInsets.only(top: MoonWindowLayout.captionHeight),
            child: _app(
              database: database,
              privacy: privacy,
              profile: AppVisualProfile.moonHiddenSea,
              dark: false,
              bright: true,
              textScale: viewport.$2,
              denseVisible: denseVisible,
            ),
          ),
        );
        await tester.tap(find.text('打开统计'));
        await tester.pump();
        await _waitForLoaded(tester);
        final back = find.widgetWithText(TextButton, '返回');
        final title = find.text('阅读统计');
        final scope = find.textContaining('公共资料库 · 独立统计');
        final manage = find.widgetWithText(OutlinedButton, '统计管理');
        final fixed = [back, title, scope, manage];
        final rects = fixed.map(tester.getRect).toList();
        expect(
          rects.first.top,
          greaterThanOrEqualTo(MoonWindowLayout.captionHeight),
        );
        final list = find.byKey(const ValueKey('moon-stats-scroll'));
        expect(
          find.descendant(of: list, matching: back),
          findsNothing,
          reason: 'The back control belongs to the fixed header, not the list.',
        );
        await tester.drag(list, const Offset(0, -420));
        await tester.pumpAndSettle();
        for (var index = 0; index < fixed.length; index++) {
          expect(tester.getRect(fixed[index]), rects[index]);
        }
        await tester.ensureVisible(find.text('固定页头样本 15'));
        await tester.pumpAndSettle();
        final scrollable = tester.state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        );
        expect(scrollable.position.pixels, greaterThan(0));
        for (var index = 0; index < fixed.length; index++) {
          expect(tester.getRect(fixed[index]), rects[index]);
        }
        expect(back.hitTestable(), findsOneWidget);
        await tester.tap(back);
        await tester.pumpAndSettle();
        expect(find.byType(ReadingStatsPage), findsNothing);
        expect(find.text('打开统计'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final duration in [
    (0, '0 分钟', '0 小时 0 分钟 0.000 秒'),
    (1, '不足1分钟', '0 小时 0 分钟 0.001 秒'),
    (59999, '不足1分钟', '0 小时 0 分钟 59.999 秒'),
    (60000, '1 分钟', '0 小时 1 分钟 0.000 秒'),
    (3600000, '1 小时 0 分钟', '1 小时 0 分钟 0.000 秒'),
    (3661999, '1 小时 1 分钟', '1 小时 1 分钟 1.999 秒'),
  ]) {
    testWidgets(
      'duration ${duration.$1}ms has the correct label and precise hover tooltip',
      (tester) async {
        await tester.runAsync(
          () => ReadingSessionDao(database).insertSession(
            bookUrl: 'fixture:duration',
            bookName: '时长边界样本',
            durationMs: duration.$1,
            wordsRead: 1,
          ),
        );
        await mount(tester, bright: true);
        final metric = find.byKey(const ValueKey('moon-stats-metric-2'));
        expect(
          find.descendant(
            of: metric,
            matching: find.text(duration.$2, findRichText: true),
          ),
          findsOneWidget,
        );
        final exact = find.descendant(
          of: metric,
          matching: find.byTooltip(duration.$3),
        );
        expect(exact, findsOneWidget);
        final mouse = await tester.createGesture(
          kind: ui.PointerDeviceKind.mouse,
        );
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(exact));
        await tester.pump(const Duration(milliseconds: 800));
        expect(find.text(duration.$3), findsOneWidget);
        await mouse.removePointer();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('statistics loading waits for an already pending session flush', (
    tester,
  ) async {
    final delayed = (await tester.runAsync(
      () async => _DelayedSessionDatabase(),
    ))!;
    await tester.runAsync(database.close);
    database = delayed;
    Future<void>? write;
    addTearDown(() async {
      if (!delayed.releaseInsert.isCompleted) delayed.releaseInsert.complete();
      await tester.runAsync(() async {
        await write;
      });
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
    await tester.runAsync(() async {
      final dao = ReadingSessionDao(database);
      await dao.ensureReady();
      write = dao.insertSession(
        bookUrl: 'fixture:pending-session',
        bookName: '等待落盘样本',
        durationMs: const Duration(minutes: 12).inMilliseconds,
        wordsRead: 120,
      );
      await delayed.insertStarted.future;
    });
    await tester.pumpWidget(
      _app(
        database: database,
        privacy: privacy,
        profile: AppVisualProfile.moonHiddenSea,
        dark: false,
        bright: true,
        textScale: 1,
      ),
    );
    // The delayed insert has not reached SQLite, so an unguarded DAO query
    // would finish with zero totals. Loading must instead wait for that write.
    for (var attempt = 0; attempt < 8; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('0 分钟', findRichText: true), findsNothing);
    await tester.runAsync(() async {
      delayed.releaseInsert.complete();
      await write;
    });
    await _waitForLoaded(tester);
    expect(find.text('12 分钟', findRichText: true), findsWidgets);
    expect(find.text('等待落盘样本'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Moon reading statistics opens without a dark route scrim', (
    tester,
  ) async {
    final denseVisible = ValueNotifier(false);
    addTearDown(denseVisible.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 1000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        database: database,
        privacy: privacy,
        profile: AppVisualProfile.moonHiddenSea,
        dark: false,
        bright: true,
        textScale: 1,
        denseVisible: denseVisible,
      ),
    );
    await tester.pumpAndSettle();
    const samplePoint = Offset(1270, 500);
    final sceneBefore = await readRootPixel(tester, samplePoint);

    await tester.tap(find.text('打开统计'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(ReadingStatsPage), findsOneWidget);
    expect(await readRootPixel(tester, samplePoint), sceneBefore);
    await _waitForLoaded(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Moon keeps real statistics readable in light, dark and bright narrow views',
    (tester) async {
      await tester.runAsync(
        () => ReadingSessionDao(database).insertSession(
          bookUrl: 'fixture:moon-stats',
          bookName: '山海之间：用于核对长书名截断与统计记录的隔离样本',
          durationMs: const Duration(
            hours: 1234567,
            minutes: 58,
          ).inMilliseconds,
          wordsRead: 123456789,
        ),
      );

      await mount(tester);
      expect(find.textContaining('公共资料库 · 独立统计'), findsOneWidget);
      expect(find.text('1234567 小时 58 分钟'), findsWidgets);
      expect(find.byType(Card), findsNothing);
      expect(find.byType(MoonGlassPanel), findsWidgets);
      expect(find.byType(MoonCopyScrim), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.takeException(), isNull);
      await _capture(tester, 'stats-light-wide.png');

      await mount(tester, dark: true);
      expect(tester.takeException(), isNull);
      await _capture(tester, 'stats-dark-wide.png');

      await mount(
        tester,
        bright: true,
        size: const Size(640, 900),
        textScale: 1.25,
      );
      final tokens = const MoonThemeTokens(dark: false);
      expect(
        tester
            .widgetList<MoonGlassPanel>(find.byType(MoonGlassPanel))
            .every(
              (panel) =>
                  panel.gradient?.colors.first == tokens.statsLightPanelTop,
            ),
        isTrue,
      );
      expect(find.byType(AppBar), findsNothing);
      for (var index = 0; index < 3; index++) {
        final axis = find.byKey(ValueKey('moon-stats-axis-$index'));
        final paragraph = tester.renderObject<RenderParagraph>(axis);
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: 'Extreme duration ticks must keep their complete value/unit.',
        );
      }
      expect(tester.takeException(), isNull);
      await _capture(tester, 'stats-bright-narrow-125-top.png');

      await tester.drag(find.byType(ListView), const Offset(0, -760));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('各书记录'));
      await tester.pumpAndSettle();
      expect(find.text('各书记录').hitTestable(), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('管理记录'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('管理记录').hitTestable(), findsOneWidget);
      const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
      final todayLabel = tester.widget<Text>(
        find.text(weekdays[DateTime.now().weekday - 1]),
      );
      expect(
        todayLabel.style!.color,
        tokens.statsInk(tester.element(find.text('各书记录'))),
      );
      expect(todayLabel.style!.fontWeight, FontWeight.bold);
      expect(tester.takeException(), isNull);
      await _capture(tester, 'stats-bright-narrow-125-records.png');
    },
  );

  testWidgets(
    'refresh consumes new DAO statistics without changing the scope label',
    (tester) async {
      final dao = ReadingSessionDao(database);
      await tester.runAsync(
        () => dao.insertSession(
          bookUrl: 'fixture:refresh',
          bookName: '刷新样本',
          durationMs: const Duration(minutes: 5).inMilliseconds,
          wordsRead: 500,
        ),
      );
      await mount(tester);
      expect(find.text('5 分钟'), findsWidgets);
      await tester.runAsync(
        () => dao.insertSession(
          bookUrl: 'fixture:refresh',
          bookName: '刷新样本',
          durationMs: const Duration(minutes: 7).inMilliseconds,
          wordsRead: 700,
        ),
      );
      // Exercise the production RefreshIndicator callback; this is an A widget
      // check, not a claim that native mouse/trackpad input was verified.
      await tester.runAsync(
        tester
            .widget<RefreshIndicator>(find.byType(RefreshIndicator))
            .onRefresh,
      );
      await _waitForLoaded(tester);
      expect(find.text('12 分钟'), findsWidgets);
      expect(find.textContaining('公共资料库 · 独立统计'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('management cancellation and confirmation retain DAO semantics', (
    tester,
  ) async {
    final dao = ReadingSessionDao(database);
    await tester.runAsync(
      () => dao.insertSession(
        bookUrl: 'fixture:manage',
        bookName: '管理样本',
        durationMs: const Duration(minutes: 90).inMilliseconds,
        wordsRead: 900,
      ),
    );
    await mount(tester);

    Future<void> openConfirmation() async {
      await tester.tap(find.text('统计管理'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('清空总阅读时间'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text('只会把所有统计里的阅读时长归零，书籍记录和字数统计会保留。'), findsOneWidget);
    }

    await openConfirmation();
    await tester.tap(find.widgetWithText(TextButton, '取消'));
    await tester.pumpAndSettle();
    final cancelled = await tester.runAsync(dao.getTotalStats);
    expect(
      cancelled!['durationMs'],
      const Duration(minutes: 90).inMilliseconds,
    );
    expect(cancelled['wordsRead'], 900);

    await openConfirmation();
    await tester.tap(find.widgetWithText(TextButton, '清空时间'));
    await _waitForLoaded(tester);
    final confirmed = await tester.runAsync(dao.getTotalStats);
    expect(confirmed!['durationMs'], 0);
    expect(confirmed['wordsRead'], 900);
    expect(find.text('0 分钟'), findsWidgets);
    expect(find.text('900 字'), findsWidgets);
    final visible = await tester.runAsync(dao.getStatsPerBook);
    expect(visible!.single['bookName'], '管理样本');
    expect(find.byType(Dialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'public and private labels follow their supplied database scopes',
    (tester) async {
      await tester.runAsync(
        () => ReadingSessionDao(database).insertSession(
          bookUrl: 'fixture:public',
          bookName: '公共记录',
          durationMs: const Duration(minutes: 11).inMilliseconds,
          wordsRead: 110,
        ),
      );
      await mount(tester);
      expect(find.textContaining('公共资料库 · 独立统计'), findsOneWidget);
      expect(find.text('11 分钟'), findsWidgets);

      final privateDatabase = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(privateDatabase.close);
      await tester.runAsync(() async {
        await ReadingSessionDao(privateDatabase).insertSession(
          bookUrl: 'fixture:private',
          bookName: '隐私记录',
          durationMs: const Duration(minutes: 7).inMilliseconds,
          wordsRead: 70,
        );
        await privacy.setPasswordAndUnlock('fixture-password');
      });
      // The production vault transition recreates the scoped route. A new page
      // key models that boundary instead of asking this page to switch a DAO.
      await mount(tester, scopedDatabase: privateDatabase);
      expect(find.textContaining('隐私资料库 · 独立统计'), findsOneWidget);
      expect(find.text('7 分钟'), findsWidgets);
      expect(find.text('11 分钟'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'approved layout keeps eight metrics, seven chronological days and DAO week scope',
    (tester) async {
      await tester.runAsync(() => _seedWeek(database));
      await mount(tester, size: const Size(1440, 940));
      final first = tester.getRect(
        find.byKey(const ValueKey('moon-stats-metric-0')),
      );
      final fourth = tester.getRect(
        find.byKey(const ValueKey('moon-stats-metric-3')),
      );
      final fifth = tester.getRect(
        find.byKey(const ValueKey('moon-stats-metric-4')),
      );
      expect(fourth.top, closeTo(first.top, .01));
      expect(fourth.left, greaterThan(first.right));
      expect(fifth.top, greaterThan(first.bottom));
      expect(fifth.left, closeTo(first.left, .01));
      expect(find.text('单位：小时'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>).value.startsWith(
                'moon-stats-bar-',
              ),
        ),
        findsNWidgets(7),
      );
      final labels = tester
          .widgetList<Text>(find.byType(Text))
          .map((text) => text.data)
          .whereType<String>()
          .where((text) => RegExp(r'^周[一二三四五六日]$').hasMatch(text))
          .toList();
      const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
      final now = DateTime.now();
      expect(
        labels,
        List.generate(
          7,
          (i) =>
              weekdays[DateTime(now.year, now.month, now.day - 6 + i).weekday -
                  1],
        ),
      );
      final dao = ReadingSessionDao(database);
      final daily = await tester.runAsync(() => dao.getDailyStats(7));
      expect(
        daily!.fold<int>(0, (sum, row) => sum + (row['durationMs'] as int)),
        const Duration(minutes: 522).inMilliseconds,
      );
      final weekly = await tester.runAsync(dao.getWeeklyStats);
      expect(find.text(_duration(weekly!['durationMs']!)), findsWidgets);
      final panels = tester.widgetList<MoonGlassPanel>(
        find.byType(MoonGlassPanel),
      );
      expect(
        panels.every(
          (p) =>
              p.gradient!.colors.first == const Color(0x425B7CB1) &&
              p.gradient!.colors.last == const Color(0x245775A6) &&
              !p.shadow &&
              !p.frosted,
        ),
        isTrue,
      );
      expect(find.byType(AppBackgroundImage), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _capture(tester, 'stats-1440-scene-approved-layout.png');
      await mount(tester, dark: true, size: const Size(960, 880));
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('moon-stats-metric-2'))).dy,
        greaterThan(
          tester
              .getBottomLeft(find.byKey(const ValueKey('moon-stats-metric-0')))
              .dy,
        ),
      );
      expect(tester.takeException(), isNull);
      await _capture(tester, 'stats-960-dark-two-columns.png');
    },
  );

  testWidgets(
    'trend ticks and bars share zero, half and full axis coordinates',
    (tester) async {
      await tester.runAsync(() async {
        await _seedWeek(database);
        await ReadingSessionDao(database).insertSession(
          bookUrl: 'fixture:axis',
          bookName: '坐标验证样本',
          durationMs: const Duration(hours: 1).inMilliseconds,
          wordsRead: 6000,
        );
      });
      const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
      final now = DateTime.now();
      final fullDay = weekdays[now.weekday - 1];
      final halfDay =
          weekdays[DateTime(now.year, now.month, now.day - 2).weekday - 1];
      for (final (size, scale) in [
        (const Size(1440, 940), 1.0),
        (const Size(640, 900), 1.5),
      ]) {
        await mount(tester, size: size, textScale: scale);
        final top = tester
            .getCenter(find.byKey(const ValueKey('moon-stats-axis-0')))
            .dy;
        final half = tester
            .getCenter(find.byKey(const ValueKey('moon-stats-axis-1')))
            .dy;
        final zero = tester
            .getCenter(find.byKey(const ValueKey('moon-stats-axis-2')))
            .dy;
        final fullBar = tester.getRect(
          find.byKey(ValueKey('moon-stats-bar-$fullDay')),
        );
        final halfBar = tester.getRect(
          find.byKey(ValueKey('moon-stats-bar-$halfDay')),
        );
        expect(fullBar.top, closeTo(top, .01));
        expect(halfBar.top, closeTo(half, .01));
        expect(fullBar.bottom, closeTo(zero, .01));
        expect(halfBar.bottom, closeTo(zero, .01));
        expect(half, closeTo((top + zero) / 2, .01));
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('640 at 150 percent keeps records and empty panels reachable', (
    tester,
  ) async {
    await tester.runAsync(() => _seedWeek(database));
    await mount(tester, size: const Size(640, 900), textScale: 1.5);
    expect(tester.takeException(), isNull);
    await _capture(tester, 'stats-640-150-top.png');
    await tester.ensureVisible(find.byTooltip('管理记录').last);
    await tester.pumpAndSettle();
    expect(find.byTooltip('管理记录').last.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _capture(tester, 'stats-640-150-records.png');
    await tester.tap(find.byTooltip('管理记录').last);
    await tester.pumpAndSettle();
    expect(find.text('删除本书记录').hitTestable(), findsOneWidget);
    final menu = tester.getRect(find.byType(MoonGlassPanel).last);
    expect(menu.bottom, lessThanOrEqualTo(900));
    await _capture(tester, 'stats-640-150-book-menu.png');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('删除本书记录'), findsNothing);
    await tester.runAsync(
      () => ReadingSessionDao(database).deleteAllSessions(),
    );
    await mount(tester, bright: true, solid: true, size: const Size(1280, 800));
    await tester.runAsync(
      tester.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh,
    );
    await _waitForLoaded(tester);
    expect(find.text('暂无阅读趋势'), findsOneWidget);
    expect(find.text('暂无书籍记录'), findsOneWidget);
    expect(find.text('0 分钟'), findsWidgets);
    expect(tester.takeException(), isNull);
    await _capture(tester, 'stats-1280-solid-empty.png');
  });

  testWidgets(
    'book deletion retains cumulative totals until physical hidden cleanup',
    (tester) async {
      final dao = ReadingSessionDao(database);
      await tester.runAsync(() => _seedWeek(database));
      final total = await tester.runAsync(dao.getTotalStats);
      await mount(tester);
      await tester.ensureVisible(find.byTooltip('管理记录').first);
      await tester.tap(find.byTooltip('管理记录').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('删除本书记录'));
      await tester.pumpAndSettle();
      expect(find.textContaining('累计总阅读时间和总字数会保留'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, '删除记录'));
      await _waitForLoaded(tester);
      final visible = await tester.runAsync(dao.getStatsPerBook);
      expect(visible!.length, 1);
      final remainingDuration = visible.single['durationMs'] as int;
      final remainingWords = visible.single['wordsRead'] as int;
      expect(await tester.runAsync(dao.getTotalStats), total);
      await tester.ensureVisible(find.text('统计管理'));
      await tester.tap(find.text('统计管理'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('彻底清理隐藏记录'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '清理'));
      await _waitForLoaded(tester);
      final rows = await tester.runAsync(
        () => database
            .customSelect(
              'SELECT COUNT(*) AS n FROM reading_sessions WHERE is_visible = 0',
            )
            .getSingle(),
      );
      expect(rows!.read<int>('n'), 0);
      expect(await tester.runAsync(dao.getTotalStats), {
        'durationMs': remainingDuration,
        'wordsRead': remainingWords,
      });
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'glass reveals one moving scene while menus and confirmation exclude page paint',
    (tester) async {
      final pageVisible = ValueNotifier(true);
      final sceneOffset = ValueNotifier(Offset.zero);
      addTearDown(pageVisible.dispose);
      addTearDown(sceneOffset.dispose);
      await tester.runAsync(() => _seedWeek(database));
      await mount(
        tester,
        size: const Size(1280, 880),
        pageVisible: pageVisible,
        sceneOffset: sceneOffset,
      );
      final metric = tester
          .getRect(find.byKey(const ValueKey('moon-stats-metric-3')))
          .deflate(10);
      final sceneBefore = await _pixelSample(tester, metric);
      sceneOffset.value = const Offset(90, 0);
      await tester.pump();
      final sceneAfter = await _pixelSample(tester, metric);
      expect(
        sceneAfter,
        isNot(orderedEquals(sceneBefore)),
        reason: 'A shared-scene movement must change pixels inside the glass.',
      );
      sceneOffset.value = Offset.zero;
      await tester.pump();

      Future<void> assertExclusion() async {
        final rect = tester
            .getRect(find.byType(MoonGlassPanel).last)
            .deflate(10);
        final foregroundClip = find.byWidgetPredicate(
          (widget) =>
              widget is ClipPath &&
              widget.clipper.runtimeType.toString() ==
                  '_MoonStatsForegroundClipper',
        );
        final clipBox = tester.renderObject<RenderBox>(foregroundClip);
        final clip = tester.widget<ClipPath>(foregroundClip).clipper!;
        expect(
          clip
              .getClip(clipBox.size)
              .contains(clipBox.globalToLocal(rect.center)),
          isFalse,
          reason: 'The current overlay must remain inside the foreground hole.',
        );
        final foreground = await _pixelSample(tester, rect);
        pageVisible.value = false;
        await tester.pump();
        final noForeground = await _pixelSample(tester, rect);
        expect(
          foreground,
          orderedEquals(noForeground),
          reason:
              'The overlay must exclude the lower page paint, not make it opaque.',
        );
        pageVisible.value = true;
        await tester.pump();
        // Positive control: removing Flutter clip layers must make the lower
        // foreground observable. This flag is restored before leaving the test.
        debugDisableClipLayers = true;
        for (final element in find.byType(ClipPath).evaluate()) {
          element.renderObject!.markNeedsPaint();
        }
        await tester.pump();
        final unclipped = await _pixelSample(tester, rect);
        pageVisible.value = false;
        await tester.pump();
        final unclippedNoForeground = await _pixelSample(tester, rect);
        expect(
          unclipped,
          isNot(orderedEquals(unclippedNoForeground)),
          reason: 'The A/B control must detect missing clipping.',
        );
        debugDisableClipLayers = false;
        pageVisible.value = true;
        for (final element in find.byType(ClipPath).evaluate()) {
          element.renderObject!.markNeedsPaint();
        }
        await tester.pump();
      }

      addTearDown(() => debugDisableClipLayers = false);
      await tester.tap(find.text('统计管理'));
      await tester.pumpAndSettle();
      await assertExclusion();
      await _capture(tester, 'stats-1280-scene-management-menu.png');
      tester.view.physicalSize = const Size(900, 740);
      await tester.pumpAndSettle();
      await _waitForSceneImage(tester);
      await assertExclusion();
      await _capture(tester, 'stats-900-resized-menu.png');
      tester.view.physicalSize = const Size(1280, 880);
      await tester.pumpAndSettle();
      await _waitForSceneImage(tester);
      await tester.tap(find.text('清空总阅读时间'));
      await tester.pumpAndSettle();
      await assertExclusion();
      await _capture(tester, 'stats-1280-scene-confirmation.png');
      tester.view.physicalSize = const Size(900, 740);
      await tester.pumpAndSettle();
      await _waitForSceneImage(tester);
      await assertExclusion();
      await _capture(tester, 'stats-900-resized-confirmation.png');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('阅读统计'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'clear one book time and delete all keep the original records and word meanings',
    (tester) async {
      final dao = ReadingSessionDao(database);
      await tester.runAsync(() async {
        await dao.insertSession(
          bookUrl: 'fixture:a',
          bookName: '清空时间样本',
          durationMs: const Duration(minutes: 30).inMilliseconds,
          wordsRead: 300,
        );
        await dao.insertSession(
          bookUrl: 'fixture:b',
          bookName: '保留样本',
          durationMs: const Duration(minutes: 20).inMilliseconds,
          wordsRead: 200,
        );
      });
      await mount(tester);
      await tester.ensureVisible(find.byTooltip('管理记录').first);
      await tester.tap(find.byTooltip('管理记录').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('清空本书时间'));
      await tester.pumpAndSettle();
      expect(find.text('只会把《清空时间样本》的阅读时长归零，记录和字数统计会保留。'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, '清空时间'));
      await _waitForLoaded(tester);
      final books = await tester.runAsync(dao.getStatsPerBook);
      expect(books!.length, 2);
      final cleared = books.singleWhere((b) => b['bookUrl'] == 'fixture:a');
      expect(cleared['durationMs'], 0);
      expect(cleared['wordsRead'], 300);
      await tester.ensureVisible(find.text('统计管理'));
      await tester.tap(find.text('统计管理'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('删除全部记录'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '全部删除'));
      await _waitForLoaded(tester);
      expect(await tester.runAsync(dao.getStatsPerBook), isEmpty);
      expect(await tester.runAsync(dao.getTotalStats), {
        'durationMs': const Duration(minutes: 20).inMilliseconds,
        'wordsRead': 500,
      });
      expect(find.text('暂无书籍记录'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final dark in [false, true]) {
    testWidgets(
      'opaque statistics route excludes dense ${dark ? 'dark' : 'light'} previous page and keeps keyboard dismissal',
      (tester) async {
        final denseVisible = ValueNotifier(true);
        addTearDown(denseVisible.dispose);
        await tester.runAsync(() => _seedWeek(database));
        await mount(
          tester,
          bright: true,
          dark: dark,
          denseVisible: denseVisible,
          size: const Size(1280, 880),
        );
        final rect = tester
            .getRect(find.byKey(const ValueKey('moon-stats-metric-0')))
            .deflate(10);
        final before = await _pixelSample(tester, rect);
        denseVisible.value = false;
        await tester.pump();
        expect(await _pixelSample(tester, rect), orderedEquals(before));
        expect(
          find.byKey(const ValueKey('dense-stats-text'), skipOffstage: false),
          findsOneWidget,
          reason:
              'The previous route stays mounted while opaque route painting excludes it.',
        );
        denseVisible.value = true;
        await tester.pump();
        await tester.tap(find.text('统计管理'));
        await tester.pumpAndSettle();
        expect(find.text('彻底清理隐藏记录'), findsOneWidget);
        expect(
          tester
              .widget<TextButton>(find.widgetWithText(TextButton, '清空总阅读时间'))
              .style!
              .foregroundColor!
              .resolve({}),
          Colors.white,
        );
        await _capture(
          tester,
          'stats-1280-${dark ? 'dark' : 'light'}-dense-route-menu.png',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsOneWidget);
        await _capture(
          tester,
          'stats-1280-${dark ? 'dark' : 'light'}-dense-route-confirmation.png',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        await tester.tap(find.text('返回'));
        await tester.pumpAndSettle();
        expect(find.text('打开统计'), findsOneWidget);
        final dense = tester.widget<Text>(
          find.byKey(const ValueKey('dense-stats-text')),
        );
        expect(dense.data, isNotEmpty);
        final priorWithText = await _pixelSample(tester, rect);
        denseVisible.value = false;
        await tester.pump();
        expect(
          await _pixelSample(tester, rect),
          isNot(orderedEquals(priorWithText)),
          reason:
              'The dense-text control must actually change the previous route.',
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final profile in AppVisualProfile.values.where(
    (profile) => profile != AppVisualProfile.moonHiddenSea,
  )) {
    for (final dark in [false, true]) {
      testWidgets(
        '${profile.name} dark=$dark keeps legacy cards, colors and row layout',
        (tester) async {
          await tester.runAsync(
            () => ReadingSessionDao(database).insertSession(
              bookUrl: 'fixture:legacy',
              bookName: '原主题样本',
              durationMs: const Duration(minutes: 45).inMilliseconds,
              wordsRead: 450,
            ),
          );
          await mount(tester, profile: profile, dark: dark);
          expect(find.byType(Card), findsWidgets);
          expect(find.byType(MoonGlassPanel), findsNothing);
          expect(find.byType(MoonCopyScrim), findsNothing);
          final durationLabel = tester.widget<Text>(find.text('总阅读时间'));
          expect(durationLabel.style!.color, Colors.grey[600]);
          final timer = tester.widget<Icon>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Icon &&
                  widget.icon == Icons.timer &&
                  widget.size == 40,
            ),
          );
          expect(timer.color, Colors.blue);
          final durationRow = tester.widget<Row>(
            find
                .ancestor(of: find.text('总阅读时间'), matching: find.byType(Row))
                .first,
          );
          expect(durationRow.children.last, isA<Column>());
          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(appBar.backgroundColor, isNull);
          expect(appBar.foregroundColor, isNull);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}

class _DelayedSessionDatabase extends AppDatabase {
  _DelayedSessionDatabase() : super.forTesting(NativeDatabase.memory());

  final insertStarted = Completer<void>();
  final releaseInsert = Completer<void>();

  @override
  Future<void> customStatement(String statement, [List<Object?>? args]) async {
    if (statement.startsWith('INSERT INTO reading_sessions')) {
      insertStarted.complete();
      await releaseInsert.future;
    }
    await super.customStatement(statement, args);
  }
}

Widget _app({
  required AppDatabase database,
  required PrivacyModeProvider privacy,
  required AppVisualProfile profile,
  required bool dark,
  required bool bright,
  required double textScale,
  ValueNotifier<bool>? pageVisible,
  ValueNotifier<Offset>? sceneOffset,
  bool solid = false,
  ValueNotifier<bool>? denseVisible,
}) {
  var theme = dark
      ? AppTheme.dark(profile: profile)
      : AppTheme.light(profile: profile);
  if (_renderDirectory.isNotEmpty) {
    theme = theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: 'Microsoft YaHei UI'),
      primaryTextTheme: theme.primaryTextTheme.apply(
        fontFamily: 'Microsoft YaHei UI',
      ),
    );
  }
  return MultiProvider(
    providers: [
      Provider<AppDatabase>.value(value: database),
      ChangeNotifierProvider<PrivacyModeProvider>.value(value: privacy),
    ],
    child: MaterialApp(
      theme: theme,
      themeAnimationDuration: Duration.zero,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: MoonSceneScope(
          needsTextBacking: bright || solid,
          child: RepaintBoundary(
            key: _renderKey,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (bright || solid)
                  ColoredBox(
                    color: dark
                        ? const Color(0xFF15263E)
                        : const Color(0xFFE3EDF8),
                  )
                else if (profile == AppVisualProfile.moonHiddenSea)
                  ValueListenableBuilder<Offset>(
                    valueListenable:
                        sceneOffset ??
                        const AlwaysStoppedAnimation(Offset.zero),
                    builder: (_, offset, _) => Transform.translate(
                      offset: offset,
                      child: const AppBackgroundImage(
                        config: AppBackgroundConfig(),
                        catalog: AppBackgroundCatalog.fallback,
                      ),
                    ),
                  )
                else
                  ColoredBox(color: theme.scaffoldBackgroundColor),
                child!,
              ],
            ),
          ),
        ),
      ),
      home: denseVisible != null
          ? Builder(
              builder: (context) => Scaffold(
                backgroundColor: Colors.transparent,
                body: Stack(
                  children: [
                    ValueListenableBuilder<bool>(
                      valueListenable: denseVisible,
                      builder: (_, visible, _) => Text(
                        visible
                            ? List.filled(
                                300,
                                'const chapter = "月色与远山"; 阅读统计背景密集文字检查。 ',
                              ).join()
                            : '',
                        key: const ValueKey('dense-stats-text'),
                        style: TextStyle(
                          color: dark ? Colors.white : Colors.black,
                          fontSize: 15,
                          height: 2,
                        ),
                      ),
                    ),
                    Center(
                      child: TextButton(
                        onPressed: () => Navigator.push<void>(
                          context,
                          ReadingStatsPage.buildRoute(context),
                        ),
                        child: const Text('打开统计'),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : pageVisible == null
          ? ReadingStatsPage(key: ObjectKey(database))
          : ValueListenableBuilder<bool>(
              valueListenable: pageVisible,
              builder: (_, visible, child) =>
                  Opacity(opacity: visible ? 1 : 0, child: child),
              child: ReadingStatsPage(key: ObjectKey(database)),
            ),
    ),
  );
}

Future<void> _waitForLoaded(WidgetTester tester) async {
  for (var attempt = 0; attempt < 120; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 20));
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
      await tester.pumpAndSettle();
      return;
    }
  }
  fail('The real in-memory reading statistics did not finish loading.');
}

Future<void> _waitForSceneImage(WidgetTester tester) async {
  final sceneImage = find.descendant(
    of: find.byType(AppBackgroundImage),
    matching: find.byType(Image),
  );
  final image = tester.widget<Image>(sceneImage);
  // ResizeImage selects another bounded decoder key after window resizing.
  // Wait for that actual provider before comparing exact foreground pixels.
  await tester.runAsync(
    () => precacheImage(image.image, tester.element(sceneImage)),
  );
  await tester.pump();
  final rawImage = tester.widget<RawImage>(
    find.descendant(
      of: find.byType(AppBackgroundImage),
      matching: find.byType(RawImage),
    ),
  );
  expect(
    rawImage.image,
    isNotNull,
    reason: 'Default-scene evidence requires the decoded asset.',
  );
}

Future<void> _capture(WidgetTester tester, String filename) async {
  if (_renderDirectory.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_renderKey),
  );
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1));
  final bytes = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  await tester.runAsync(() async {
    final directory = Directory(_renderDirectory);
    await directory.create(recursive: true);
    await File(
      '${directory.path}/$filename',
    ).writeAsBytes(bytes!.buffer.asUint8List());
  });
  image!.dispose();
}

String _duration(int ms) {
  final hours = ms ~/ 3600000, minutes = (ms % 3600000) ~/ 60000;
  return hours > 0 ? '$hours 小时 $minutes 分钟' : '$minutes 分钟';
}

Future<void> _seedWeek(AppDatabase database) async {
  final dao = ReadingSessionDao(database);
  await dao.getTotalStats(); // Use the real DAO to create its managed table.
  final now = DateTime.now();
  const minutes = [90, 72, 102, 66, 60, 72, 60];
  for (var i = 0; i < 7; i++) {
    final date = DateTime(now.year, now.month, now.day - 6 + i);
    final key =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    await database.customStatement(
      'INSERT INTO reading_sessions (book_url, book_name, session_date, duration_ms, words_read) VALUES (?, ?, ?, ?, ?)',
      [
        'fixture:stats-${i.isEven ? 'a' : 'b'}',
        i.isEven ? '山海之间' : '月色与远山',
        key,
        Duration(minutes: minutes[i]).inMilliseconds,
        minutes[i] * 100,
      ],
    );
  }
}

Future<List<int>> _pixelSample(WidgetTester tester, Rect globalRect) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_renderKey),
  );
  final rect = globalRect.shift(-boundary.localToGlobal(Offset.zero));
  final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1));
  final rgba = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
  );
  final result = <int>[];
  for (var y = rect.top.ceil(); y < rect.bottom.floor(); y += 2) {
    for (var x = rect.left.ceil(); x < rect.right.floor(); x += 2) {
      final index = (y * image!.width + x) * 4;
      result.add(rgba!.getUint32(index));
    }
  }
  image!.dispose();
  return result;
}
