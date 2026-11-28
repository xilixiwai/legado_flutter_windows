// ignore_for_file: invalid_use_of_visible_for_testing_member
// Deterministic presentation fixtures: production pages and real in-memory DAO.
// Only loading/error getters are controllable; no network or user data is used.
import 'dart:convert';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/data/database/app_database.dart'
    hide BookSource, Book;
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/search_book.dart';
import 'package:legado_windows/data/dao/book_source_dao.dart';
import 'package:legado_windows/data/dao/subscription_source_dao.dart';
import 'package:legado_windows/data/dao/search_keyword_dao.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/search_provider.dart';
import 'package:legado_windows/providers/subscription_provider.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_chrome.dart';
import 'package:legado_windows/ui/theme/optical_chrome.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SourceFixture extends BookSourceProvider {
  SourceFixture(super.db);
  bool busy = false;
  @override
  bool get isLoading => busy || super.isLoading;
  void presentationLoading(bool value) {
    busy = value;
    notifyListeners();
  }
}

class SubscriptionFixture extends SubscriptionProvider {
  SubscriptionFixture(super.db);
  String mode = 'normal';
  @override
  bool get isLoading => mode == 'loading' || super.isLoading;
  @override
  String? get errorMessage =>
      mode == 'error' ? '加载订阅源失败：隔离网络不可用，请重试' : super.errorMessage;
  @override
  List<SubscriptionSource> get sources => mode == 'normal' ? super.sources : [];
  void presentation(String value) {
    mode = value;
    notifyListeners();
  }
}

class SearchFixture extends SearchProvider {
  SearchFixture(super.db);
  String mode = 'normal';
  String? submitted;
  @override
  String get currentKeyword => mode == 'normal' ? super.currentKeyword : '山海';
  @override
  bool get isSearching => mode == 'loading';
  @override
  String? get errorMessage => mode == 'error' ? '隔离请求失败，请检查书源后重试' : null;
  @override
  bool get hasMore => false;
  @override
  List<SearchBook> get searchResults => mode == 'results'
      ? List.generate(
          20,
          (i) => SearchBook(
            bookUrl: 'https://fixture.invalid/book/$i',
            origin: 'https://fixture.invalid',
            name: '山海之间 · 第${i + 1}卷',
            author: '一位名字很长的作者',
            kind: '文学 / 自然',
            latestChapterTitle: '水岸与群山',
            originName: '山海书库',
          ),
        )
      : [];
  @override
  Future<void> search({
    required List<BookSource> sources,
    required String keyword,
    bool isNewSearch = true,
  }) async {
    submitted = keyword;
    presentation('results');
  }

  @override
  void clearResults() {
    mode = 'normal';
    super.clearResults();
  }

  void presentation(String value) {
    mode = value;
    notifyListeners();
  }
}

class BusinessFixture {
  late AppDatabase db;
  late SourceFixture sources;
  late SubscriptionFixture subscriptions;
  late SearchFixture search;
  late BookshelfProvider shelf;
  late PrivacyModeProvider privacy;
  late ReadConfigProvider config;

  Future<void> initialize(AppVisualProfile profile, bool dark) async {
    SharedPreferences.setMockInitialValues({
      'app_visual_profile': profile.name,
      'app_dark_mode': dark,
      'night_mode': true,
      'subscription_builtin_source_suppressed': true,
    });
    ReadConfigProvider.clearAppearancePreload();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await seedBusiness(db);
    privacy = PrivacyModeProvider(
      preferences: await SharedPreferences.getInstance(),
      pbkdf2Iterations: 1,
    );
    await privacy.initialize();
    config = ReadConfigProvider();
    await config.load();
    sources = SourceFixture(db);
    subscriptions = SubscriptionFixture(db);
    search = SearchFixture(db);
    shelf = BookshelfProvider(
      db,
      tempProgress: TempProgressManager.forTesting(
        'build/optical-business/temp-progress.json',
      ),
    );
  }

  Widget app() => MultiProvider(
    providers: [
      Provider<AppDatabase>.value(value: db),
      ChangeNotifierProvider<PrivacyModeProvider>.value(value: privacy),
      ChangeNotifierProvider<ReadConfigProvider>.value(value: config),
      ChangeNotifierProvider<BookSourceProvider>.value(value: sources),
      ChangeNotifierProvider<BookshelfProvider>.value(value: shelf),
      ChangeNotifierProvider<SearchProvider>.value(value: search),
      ChangeNotifierProvider<SubscriptionProvider>.value(value: subscriptions),
    ],
    child: Consumer<ReadConfigProvider>(
      builder: (context, c, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(profile: c.appVisualProfile),
        darkTheme: AppTheme.dark(profile: c.appVisualProfile),
        themeMode: c.isAppDarkMode ? ThemeMode.dark : ThemeMode.light,
        themeAnimationDuration: Duration.zero,
        home: const MainPage(),
      ),
    ),
  );
  Future<void> dispose() async {
    sources.dispose();
    subscriptions.dispose();
    search.dispose();
    shelf.dispose();
    privacy.dispose();
    config.dispose();
    await db.close();
  }
}

Future<void> seedBusiness(AppDatabase db) async {
  final sourceDao = BookSourceDao(db);
  for (var i = 0; i < 60; i++) {
    await sourceDao.insertBookSource(
      BookSourcesCompanion.insert(
        bookSourceUrl: 'https://fixture.invalid/source/$i',
        bookSourceName: i == 0
            ? '山海书库'
            : i == 1
            ? '长名称书源：历史人文与科学探索文库'
            : '阅读书源 ${i + 1}',
        bookSourceGroup: Value(i.isEven ? '文学 · 人文' : '科学 · 随笔'),
        enabled: Value(i % 3 != 1),
        customOrder: Value(i),
        exploreUrl: Value(
          jsonEncode([
            {'title': '精选分类', 'url': ''},
            {'title': '热门推荐', 'url': '/popular'},
            {'title': '历史人文', 'url': '/history'},
            {'title': '自然科学', 'url': '/science'},
          ]),
        ),
      ),
    );
  }
  final subDao = SubscriptionSourceDao(db);
  for (var i = 0; i < 24; i++) {
    await subDao.insertSource(
      SubscriptionSourcesCompanion.insert(
        sourceUrl: 'https://fixture.invalid/sub/$i',
        sourceName: Value(i == 0 ? '每日阅读 · 文学与生活' : '专题订阅 ${i + 1}'),
        enabled: Value(i % 3 != 1),
        customOrder: Value(i),
        lastUpdateTime: const Value(1700000000000),
      ),
    );
  }
  await SearchKeywordDao(db).insertSearchKeyword(
    SearchKeywordsCompanion.insert(
      word: const Value('山海'),
      lastUseTime: const Value(3),
    ),
  );
  await SearchKeywordDao(db).insertSearchKeyword(
    SearchKeywordsCompanion.insert(
      word: const Value('科学与自然'),
      lastUseTime: const Value(2),
    ),
  );
}

Future<void> settleBusiness(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }
  expect(tester.takeException(), isNull);
}

Future<void> navigateBusiness(WidgetTester tester, int index) async {
  final moon = find.byType(MoonFrame);
  if (moon.evaluate().isNotEmpty) {
    final labels = const ['书架', '发现', '书源', '订阅'];
    await tester.tap(find.text(labels[index]).last);
  } else {
    final optical = find.byType(OpticalNavigationItem);
    if (optical.evaluate().isNotEmpty) {
      await tester.tap(optical.at(index));
    } else {
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      final icon = rail.destinations[index].icon as Icon;
      await tester.tap(
        find
            .descendant(
              of: find.byType(NavigationRail),
              matching: find.byIcon(icon.icon!),
            )
            .first,
      );
    }
  }
  await settleBusiness(tester);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump(const Duration(milliseconds: 200));
}
