import 'dart:ffi';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/providers/book_detail_provider.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/providers/bookmark_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/chapter_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/reading_stats_provider.dart';
import 'package:legado_windows/providers/replace_rule_provider.dart';
import 'package:legado_windows/providers/rss_provider.dart';
import 'package:legado_windows/providers/rule_sub_provider.dart';
import 'package:legado_windows/providers/search_provider.dart';
import 'package:legado_windows/providers/subscription_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/bookshelf/bookshelf_page.dart';
import 'package:legado_windows/ui/search/search_page.dart';
import 'package:legado_windows/ui/source/book_source_page.dart';
import 'package:legado_windows/ui/subscription/subscription_page.dart';
import 'package:provider/provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    if (Platform.isWindows) {
      DynamicLibrary.open('windows/runner/sqlite3.dll');
    }
  });

  testWidgets('starts and switches primary navigation sections', (tester) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: database),
          ChangeNotifierProvider(create: (_) => BookSourceProvider(database)),
          ChangeNotifierProvider(create: (_) => SearchProvider(database)),
          ChangeNotifierProvider(create: (_) => ChapterProvider(database)),
          ChangeNotifierProvider(create: (_) => BookDetailProvider(database)),
          ChangeNotifierProvider(create: (_) => BookshelfProvider(database)),
          ChangeNotifierProvider(create: (_) => ReplaceRuleProvider(database)),
          ChangeNotifierProvider(create: (_) => BookmarkProvider(database)),
          ChangeNotifierProvider(create: (_) => ReadingStatsProvider(database)),
          ChangeNotifierProvider(create: (_) => TtsProvider(database)),
          ChangeNotifierProvider(create: (_) => ReadConfigProvider()..load()),
          ChangeNotifierProvider(create: (_) => RuleSubProvider(database)),
          ChangeNotifierProvider(create: (_) => RssProvider(database)),
          ChangeNotifierProvider(create: (_) => SubscriptionProvider(database)),
        ],
        child: const LegadoApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BookshelfPage), findsOneWidget);
    expect(_navigationBar(tester).selectedIndex, 0);

    await _selectDestination(tester, '发现');
    expect(find.byType(SearchPage), findsOneWidget);
    expect(_navigationBar(tester).selectedIndex, 1);

    await _selectDestination(tester, '书源');
    expect(find.byType(BookSourcePage), findsOneWidget);
    expect(_navigationBar(tester).selectedIndex, 2);

    await _selectDestination(tester, '订阅');
    expect(find.byType(SubscriptionPage), findsOneWidget);
    expect(_navigationBar(tester).selectedIndex, 3);
  });
}

Future<void> _selectDestination(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

NavigationBar _navigationBar(WidgetTester tester) =>
    tester.widget<NavigationBar>(find.byType(NavigationBar));
