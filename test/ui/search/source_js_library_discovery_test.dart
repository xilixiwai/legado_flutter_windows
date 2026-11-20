import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/analyzer/source_js_library.dart';
import 'package:legado_windows/analyzer/source_js_library_loader.dart';
import 'package:legado_windows/data/dao/book_source_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/providers/search_provider.dart';
import 'package:legado_windows/ui/search/search_page.dart';
import 'package:legado_windows/utils/source_args_store.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_info_map_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';
import 'package:legado_windows/utils/source_variable_store.dart';
import 'package:provider/provider.dart';

const _url = 'https://discovery-library.test';
const _library = '''
  var initializationCount = (globalThis.initializationCount || 0) + 1;
  var categoryCalls = 0;
  function libraryCategories() {
    if (source.bookSourceName !== 'Shared library discovery source') {
      throw new Error('source fields are unavailable');
    }
    categoryCalls++;
    return [{title: 'Library category ' + categoryCalls, url: '/list/1'}];
  }
''';

void main() {
  late AppDatabase database;
  late BookSourceDao dao;
  BookSourceProvider? sourceProvider;
  SearchProvider? searchProvider;

  setUp(() {
    JsRuntime.configureForTesting(enableFetchPolyfill: false);
    SourceJsLibraryLoader.shared.resetForTesting();
    JsRuntime.resetLibraryCacheForTesting();
    database = AppDatabase.forTesting(NativeDatabase.memory());
    dao = BookSourceDao(database);
    sourceProvider = null;
    searchProvider = null;
  });

  tearDown(() async {
    sourceProvider?.dispose();
    searchProvider?.dispose();
    SourceCookieStore.clearPersistence();
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
    SourceArgsStore.replaceAll({});
    SourceInfoMapStore.replaceAll({});
    SourceVariableStore.replaceAll({});
    SourceJsLibraryLoader.shared.resetForTesting();
    JsRuntime.resetLibraryCacheForTesting();
    await database.close();
  });

  Future<void> mount(WidgetTester tester, {String library = _library}) async {
    await dao.insertBookSource(
      BookSourcesCompanion.insert(
        bookSourceUrl: _url,
        bookSourceName: 'Shared library discovery source',
        jsLib: Value(library),
        exploreUrl: const Value(
          '@js:return JSON.stringify(libraryCategories())',
        ),
      ),
    );
    sourceProvider = BookSourceProvider(database);
    searchProvider = SearchProvider(database);
    await sourceProvider!.loadSources();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: database),
          ChangeNotifierProvider<BookSourceProvider>.value(
            value: sourceProvider!,
          ),
          ChangeNotifierProvider<SearchProvider>.value(value: searchProvider!),
        ],
        child: const MaterialApp(home: Scaffold(body: SearchPage())),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<String> inspectLibrary() => SourceJsLibrary.run(
    sourceKey: _url,
    jsLib: _library,
    action: () {
      final runtime = JsRuntime.acquire();
      try {
        return runtime
            .evaluate('initializationCount + ":" + categoryCalls')
            .toString();
      } finally {
        JsRuntime.release(runtime);
      }
    },
  );

  testWidgets(
    'collapsed discovery and rebuilds do not initialize a source library',
    (tester) async {
      await mount(tester);
      expect(find.text('Shared library discovery source'), findsOneWidget);
      expect(find.byType(ActionChip), findsNothing);
      expect(JsRuntime.libraryCacheDiagnostics['idle'], 0);
      expect(JsRuntime.libraryCacheDiagnostics['active'], 0);

      await sourceProvider!.loadSources();
      await tester.pumpAndSettle();
      expect(find.byType(ActionChip), findsNothing);
      expect(JsRuntime.libraryCacheDiagnostics['idle'], 0);
      expect(JsRuntime.libraryCacheDiagnostics['active'], 0);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'click prepares dynamic categories once and builds do not reexecute them',
    (tester) async {
      await mount(tester);
      await tester.tap(find.text('Shared library discovery source'));
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(ActionChip, 'Library category 1'),
        findsOneWidget,
      );
      expect(await inspectLibrary(), '1:1');
      await sourceProvider!.loadSources();
      await tester.pumpAndSettle();
      await tester.pump();
      expect(
        find.widgetWithText(ActionChip, 'Library category 1'),
        findsOneWidget,
      );
      expect(await inspectLibrary(), '1:1');

      await tester.tap(find.text('Shared library discovery source'));
      await tester.pumpAndSettle();
      expect(find.byType(ActionChip), findsNothing);
      expect(await inspectLibrary(), '1:1');

      await tester.tap(find.text('Shared library discovery source'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(ActionChip, 'Library category 2'),
        findsOneWidget,
      );
      expect(await inspectLibrary(), '1:2');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'library preparation failure clears loading and allows retry after repair',
    (tester) async {
      await mount(tester, library: '{invalid library map}');
      final tile = find.text('Shared library discovery source');
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('书源脚本库加载失败，请重试或检查书源'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(ActionChip), findsNothing);
      expect(JsRuntime.libraryCacheDiagnostics['idle'], 0);

      final context = tester.element(find.byType(SearchPage));
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('书源脚本库加载失败，请重试或检查书源'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await dao.updateBookSource(
        const BookSourcesCompanion(
          bookSourceUrl: Value(_url),
          jsLib: Value(_library),
        ),
      );
      await sourceProvider!.loadSources();
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(ActionChip, 'Library category 1'),
        findsOneWidget,
      );
      expect(await inspectLibrary(), '1:1');
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
