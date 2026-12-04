import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/ui/subscription/subscription_article_browser_moon.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';

void main() {
  final unread = _article('未读文章：智能制造的新进展');
  final readAndStarred = _article('已读文章：月下山海', isRead: true, isStarred: true);

  testWidgets(
    'filters and actions delegate to the existing subscription flow',
    (tester) async {
      _setViewport(tester, const Size(1440, 900));
      final opened = <SubscriptionArticle>[];
      final categories = <int>[];
      final readChanges = <bool>[];
      final starChanges = <bool>[];
      var refreshes = 0;
      var loadMore = 0;

      await tester.pumpWidget(
        _host(
          size: const Size(1440, 900),
          child: _browser(
            articles: [unread, readAndStarred],
            onOpenArticle: opened.add,
            onSelectCategory: categories.add,
            onToggleRead: (_, read) => readChanges.add(read),
            onToggleStar: (_, starred) => starChanges.add(starred),
            onRefresh: () => refreshes++,
            onLoadMore: () => loadMore++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(unread.title), findsOneWidget);
      expect(find.text(readAndStarred.title), findsOneWidget);
      expect(find.text('2 篇'), findsOneWidget);
      expect(find.textContaining('1 篇未读'), findsOneWidget);

      await tester.tap(find.text('未读文章').first);
      await tester.pumpAndSettle();
      expect(find.text(unread.title), findsOneWidget);
      expect(find.text(readAndStarred.title), findsNothing);

      await tester.tap(find.text('全部文章').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '月下');
      await tester.pumpAndSettle();
      expect(find.text(readAndStarred.title), findsOneWidget);
      expect(find.text(unread.title), findsNothing);
      await tester.tap(find.byTooltip('清除搜索'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('标记已读').first);
      await tester.tap(find.byTooltip('收藏').first);
      await tester.tap(find.byKey(const ValueKey('moon-category-0')));
      await tester.tap(find.text('刷新内容').last);
      await tester.pumpAndSettle();
      expect(readChanges, [true]);
      expect(starChanges, [true]);
      expect(categories, [0]);
      expect(refreshes, 1);

      await tester.tap(find.text(unread.title));
      expect(opened, [unread]);
      expect(find.text('加载更多'), findsOneWidget);
      await tester.tap(find.text('加载更多'));
      expect(loadMore, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('empty and error states stay actionable', (tester) async {
    _setViewport(tester, const Size(1280, 800));
    var refreshes = 0;
    var retries = 0;
    await tester.pumpWidget(
      _host(
        size: const Size(1280, 800),
        child: _browser(
          articles: const [],
          onRefresh: () => refreshes++,
          onRetry: () => retries++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('该分类暂时没有文章'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('moon-status-action')));
    expect(refreshes, 1);

    await tester.pumpWidget(
      _host(
        size: const Size(1280, 800),
        child: _browser(
          articles: const [],
          errorMessage: '临时错误',
          onRetry: () => retries++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('文章加载失败'), findsOneWidget);
    expect(find.text('临时错误'), findsOneWidget);
    await tester.tap(find.text('重试'));
    expect(retries, 1);
  });

  testWidgets('640px at 150% text scale remains scrollable and readable', (
    tester,
  ) async {
    _setViewport(tester, const Size(640, 800));
    await tester.pumpWidget(
      _host(
        size: const Size(640, 800),
        textScaler: const TextScaler.linear(1.5),
        child: _browser(articles: [unread, readAndStarred]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('返回订阅源'), findsNothing);
    expect(find.byTooltip('返回订阅源'), findsOneWidget);
    expect(find.text('推荐'), findsOneWidget);
    expect(find.text(unread.title), findsOneWidget);
    expect(find.text(readAndStarred.title), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('light and dark moon palette renders without layout failures', (
    tester,
  ) async {
    _setViewport(tester, const Size(1280, 800));
    for (final dark in [false, true]) {
      await tester.pumpWidget(
        _host(
          size: const Size(1280, 800),
          dark: dark,
          child: _browser(articles: [unread, readAndStarred]),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('内容订阅'), findsOneWidget);
      expect(find.text(unread.title), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

SubscriptionArticle _article(
  String title, {
  bool isRead = false,
  bool isStarred = false,
}) => SubscriptionArticle(
  sourceUrl: 'https://example.test/feed',
  articleUrl: 'https://example.test/${title.hashCode}',
  title: title,
  description: '文章摘要用于检查两行内容与列表对齐。',
  publishTime: DateTime.now().millisecondsSinceEpoch,
  isRead: isRead,
  isStarred: isStarred,
);

Widget _host({
  required Widget child,
  required Size size,
  bool dark = false,
  TextScaler textScaler = TextScaler.noScaling,
}) => MaterialApp(
  theme: ThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(extensions: [MoonThemeTokens(dark: dark)]),
  home: MediaQuery(
    data: MediaQueryData(size: size, textScaler: textScaler),
    child: child,
  ),
);

Widget _browser({
  required List<SubscriptionArticle> articles,
  String? errorMessage,
  ValueChanged<SubscriptionArticle>? onOpenArticle,
  ValueChanged<int>? onSelectCategory,
  void Function(SubscriptionArticle article, bool read)? onToggleRead,
  void Function(SubscriptionArticle article, bool starred)? onToggleStar,
  VoidCallback? onRefresh,
  VoidCallback? onRetry,
  VoidCallback? onLoadMore,
}) => MoonSubscriptionArticleBrowser(
  sourceName: '科技前沿',
  categoryName: '科技前沿',
  categories: const ['推荐', '科技前沿'],
  selectedCategory: 1,
  articles: articles,
  source: null,
  isLoading: false,
  isRefreshing: false,
  isLoadingMore: false,
  hasMore: true,
  errorMessage: errorMessage,
  onBack: () {},
  onRefresh: onRefresh ?? () {},
  onOpenBrowser: () {},
  onToggleMode: () {},
  onOpenLogin: () {},
  onRetry: onRetry ?? () {},
  onLoadMore: onLoadMore ?? () {},
  onSelectCategory: onSelectCategory ?? (_) {},
  onOpenArticle: onOpenArticle ?? (_) {},
  onToggleRead: onToggleRead ?? (_, _) {},
  onToggleStar: onToggleStar ?? (_, _) {},
  onLongPressArticle: (_) {},
);
