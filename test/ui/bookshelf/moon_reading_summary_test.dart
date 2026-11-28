import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/reading_session_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/ui/bookshelf/moon_reading_summary.dart';
import 'package:legado_windows/ui/reader/reading_stats_page.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppDatabase database;
  late PrivacyModeProvider privacy;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    privacy = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    await privacy.initialize();
    database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    addTearDown(privacy.dispose);
  });

  Widget app({
    AppDatabase? scopedDatabase,
    bool active = true,
    bool provideDatabase = true,
    double textScale = 1,
  }) {
    final material = MaterialApp(
      theme: buildMoonTheme(Brightness.light),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: TickerMode(enabled: active, child: const MoonReadingSummary()),
        ),
      ),
    );
    return ChangeNotifierProvider.value(
      value: privacy,
      child: provideDatabase
          ? Provider<AppDatabase>.value(
              value: scopedDatabase ?? database,
              child: material,
            )
          : material,
    );
  }

  Future<void> mount(
    WidgetTester tester, {
    Size size = const Size(1000, 700),
    double textScale = 1,
    bool provideDatabase = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      app(textScale: textScale, provideDatabase: provideDatabase),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }

  Future<void> waitForSummary(WidgetTester tester) async {
    for (var attempt = 0; attempt < 100; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
      if (find
          .byKey(const ValueKey('moon-reading-loading'))
          .evaluate()
          .isEmpty) {
        expect(find.text('阅读记录暂不可用'), findsNothing);
        return;
      }
    }
    fail('The in-memory reading summary did not finish loading.');
  }

  testWidgets('uses real visible weekly/daily and cumulative DAO statistics', (
    tester,
  ) async {
    final dao = ReadingSessionDao(database);
    await dao.insertSession(
      bookUrl: 'today',
      durationMs: const Duration(minutes: 90).inMilliseconds,
      wordsRead: 900,
    );
    await dao.insertSession(
      bookUrl: 'hidden',
      durationMs: const Duration(minutes: 15).inMilliseconds,
      wordsRead: 150,
    );
    await dao.deleteBookSessions('hidden');
    final oldDate = DateTime.now().subtract(const Duration(days: 8));
    final date =
        '${oldDate.year}-'
        '${oldDate.month.toString().padLeft(2, '0')}-'
        '${oldDate.day.toString().padLeft(2, '0')}';
    await database.customStatement(
      'INSERT INTO reading_sessions '
      '(book_url, session_date, duration_ms, words_read) VALUES (?, ?, ?, ?)',
      ['older', date, const Duration(minutes: 30).inMilliseconds, 300],
    );

    await mount(tester);
    await waitForSummary(tester);

    expect(find.text('1 小时 30 分钟'), findsOneWidget);
    // The existing DAO intentionally retains hidden sessions in the total.
    expect(find.text('2 小时 15 分钟'), findsOneWidget);
    expect(find.text('1 天'), findsOneWidget);
    expect(find.byType(MoonGlassPanel), findsNWidgets(2));
    final totals = tester.getTopLeft(
      find.byKey(const ValueKey('moon-reading-totals')),
    );
    final trend = tester.getTopLeft(
      find.byKey(const ValueKey('moon-reading-trend')),
    );
    expect(trend.dy, totals.dy);
    expect(trend.dx, greaterThan(totals.dx));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'an empty database stays zero and stacks at narrow scaled widths',
    (tester) async {
      await mount(tester, size: const Size(320, 780), textScale: 1.25);
      await waitForSummary(tester);

      expect(find.text('0 分钟'), findsNWidgets(2));
      expect(find.text('0 天'), findsOneWidget);
      final totals = tester.getRect(
        find.byKey(const ValueKey('moon-reading-totals')),
      );
      final trend = tester.getRect(
        find.byKey(const ValueKey('moon-reading-trend')),
      );
      expect(trend.left, totals.left);
      expect(trend.top, greaterThan(totals.bottom));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reactivating the shelf reloads newly persisted sessions', (
    tester,
  ) async {
    await mount(tester);
    await waitForSummary(tester);
    expect(find.text('0 分钟'), findsNWidgets(2));

    await tester.pumpWidget(app(active: false));
    // The memory database's cached DAO futures belong to the widget-test zone.
    // Keep this write there too; runAsync cannot drain that zone's microtasks.
    await ReadingSessionDao(database).insertSession(
      bookUrl: 'after-reading',
      durationMs: const Duration(minutes: 12).inMilliseconds,
      wordsRead: 120,
    );
    await tester.pumpWidget(app());
    await waitForSummary(tester);

    expect(find.text('12 分钟'), findsNWidgets(2));
    expect(find.text('1 天'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('changing scoped databases clears the previous vault summary', (
    tester,
  ) async {
    await ReadingSessionDao(database).insertSession(
      bookUrl: 'public',
      durationMs: const Duration(hours: 1).inMilliseconds,
      wordsRead: 100,
    );
    final privateDatabase = AppDatabase.forTesting(NativeDatabase.memory());
    await ReadingSessionDao(privateDatabase).insertSession(
      bookUrl: 'private',
      durationMs: const Duration(minutes: 7).inMilliseconds,
      wordsRead: 70,
    );
    addTearDown(privateDatabase.close);

    await mount(tester);
    await waitForSummary(tester);
    expect(find.text('1 小时'), findsNWidgets(2));
    await tester.pumpWidget(app(scopedDatabase: privateDatabase));
    expect(find.text('1 小时'), findsNothing);
    await waitForSummary(tester);

    expect(find.text('7 分钟'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'details opens the existing statistics page and refreshes on return',
    (tester) async {
      await mount(tester);
      await waitForSummary(tester);
      await tester.tap(find.text('查看详情'));
      await tester.pump();
      for (var attempt = 0; attempt < 100; attempt++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump(const Duration(milliseconds: 30));
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
      }
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(ReadingStatsPage), findsOneWidget);
      await ReadingSessionDao(database).insertSession(
        bookUrl: 'detail-change',
        durationMs: const Duration(minutes: 5).inMilliseconds,
        wordsRead: 50,
      );
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      await waitForSummary(tester);

      expect(find.byType(ReadingStatsPage), findsNothing);
      expect(find.text('5 分钟'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('missing database scope stays usable and disposal is safe', (
    tester,
  ) async {
    await mount(tester, provideDatabase: false);
    expect(find.text('阅读记录尚未连接'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, '查看详情'))
          .onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(app());
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
