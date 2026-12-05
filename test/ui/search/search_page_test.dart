import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart' hide BookSource;
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/providers/search_provider.dart';
import 'package:legado_windows/ui/search/search_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('standalone online search uses its own provider and keyword', (
    tester,
  ) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final bookSourceProvider = BookSourceProvider(database);
    final parentSearchProvider = SearchProvider(database);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: database),
          ChangeNotifierProvider<BookSourceProvider>.value(
            value: bookSourceProvider,
          ),
          ChangeNotifierProvider<SearchProvider>.value(
            value: parentSearchProvider,
          ),
        ],
        child: const MaterialApp(
          home: OnlineBookSearchPage(initialKeyword: 'Test Author'),
        ),
      ),
    );
    await tester.pump();

    final searchPageContext = tester.element(find.byType(SearchPage));
    final routeSearchProvider = Provider.of<SearchProvider>(
      searchPageContext,
      listen: false,
    );
    final textField = tester.widget<TextField>(find.byType(TextField));

    expect(routeSearchProvider, isNot(same(parentSearchProvider)));
    expect(textField.controller?.text, 'Test Author');
    expect(find.text('\u5728\u7ebf\u641c\u7d22'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    parentSearchProvider.dispose();
    bookSourceProvider.dispose();
    await database.close();
  });

  testWidgets('Moon bright scene backs an empty discovery source state', (
    tester,
  ) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final bookSourceProvider = BookSourceProvider(database);
    final searchProvider = SearchProvider(database);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: database),
          ChangeNotifierProvider<BookSourceProvider>.value(
            value: bookSourceProvider,
          ),
          ChangeNotifierProvider<SearchProvider>.value(value: searchProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
          home: MoonSceneScope(
            needsTextBacking: true,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: Colors.white),
                const SearchPage(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.text('暂无发现内容'), findsOneWidget);
    final panelFinder = find
        .ancestor(
          of: find.text('暂无发现内容'),
          matching: find.byType(MoonGlassPanel),
        )
        .first;
    final panel = tester.widget<MoonGlassPanel>(panelFinder);
    final tokens = MoonThemeTokens.of(tester.element(panelFinder));
    expect(tokens.dark, isFalse);
    expect(tokens.lightScene, isTrue);
    expect(panel.fill, tokens.textScrim);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    bookSourceProvider.dispose();
    searchProvider.dispose();
    await database.close();
  });

  testWidgets('discovery renders dynamic toggle and select controls', (
    tester,
  ) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final bookSourceProvider = BookSourceProvider(database);
    final searchProvider = SearchProvider(database);
    await bookSourceProvider.addSource(
      const BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'Dynamic Source',
        exploreUrl:
            '[{"type":"toggle","title":"Finished","url":"/full","checked":true},'
            '{"type":"select","title":"Genre","options":['
            '{"label":"Fantasy","value":"x","url":"/x"},'
            '{"label":"Urban","value":"d","url":"/d"}]}]',
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: database),
          ChangeNotifierProvider<BookSourceProvider>.value(
            value: bookSourceProvider,
          ),
          ChangeNotifierProvider<SearchProvider>.value(value: searchProvider),
        ],
        child: const MaterialApp(home: Scaffold(body: SearchPage())),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Dynamic Source'));
    await tester.pumpAndSettle();

    final toggle = tester.widget<FilterChip>(find.byType(FilterChip));
    expect(toggle.selected, isTrue);
    expect(find.byType(DropdownButton<String>), findsOneWidget);
    expect(find.text('Fantasy'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    searchProvider.dispose();
    bookSourceProvider.dispose();
    await database.close();
  });
}
