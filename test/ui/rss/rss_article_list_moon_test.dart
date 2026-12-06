import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/rss_provider.dart';
import 'package:legado_windows/ui/rss/rss_article_list_moon.dart';
import 'package:legado_windows/ui/rss/rss_page.dart';
import 'package:legado_windows/ui/rss/rss_source_list_moon.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:provider/provider.dart';

class _Rss extends RssProvider {
  _Rss(super.db);

  Future<void>? pendingReadWrite;
  final refreshed = <String>[];

  @override
  Future<int> refreshArticles(String sourceUrl) async {
    refreshed.add(sourceUrl);
    return 2;
  }

  @override
  Future<void> markAsRead(String origin, String link) =>
      pendingReadWrite = super.markAsRead(origin, link);

  @override
  Future<void> markAsUnread(String origin, String link) =>
      pendingReadWrite = super.markAsUnread(origin, link);

  @override
  Future<void> clearReadRecordsByOrigin(String origin) =>
      pendingReadWrite = super.clearReadRecordsByOrigin(origin);

  @override
  Future<void> clearAllReadRecords() =>
      pendingReadWrite = super.clearAllReadRecords();
}

void main() {
  const feed = 'https://fixture.invalid/rss';
  const secondFeed = 'https://fixture.invalid/other';
  String link(int index) => 'https://fixture.invalid/article/$index';

  late AppDatabase db;
  late _Rss provider;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.batch((batch) {
      batch.insertAll(db.rssSources, [
        RssSourcesCompanion.insert(
          sourceUrl: feed,
          sourceName: const Value('山海科技'),
        ),
        RssSourcesCompanion.insert(
          sourceUrl: secondFeed,
          sourceName: const Value('另一份订阅'),
        ),
      ]);
      batch.insertAll(db.rssArticles, [
        for (var i = 1; i <= 12; i++)
          RssArticlesCompanion.insert(
            origin: feed,
            title: '测试文章 $i',
            link: link(i),
            pubDate: Value(
              DateTime(2025, 11, 27, 18, 32).millisecondsSinceEpoch - i * 60000,
            ),
            description: Value(i == 1 ? '真实订阅摘要，用于核对缩略图旁的文本' : null),
          ),
      ]);
    });
    provider = _Rss(db);
    await provider.loadSources();
    await provider.loadArticles(feed);
    await provider.markAsRead(feed, link(2));
    await provider.markAsRead(feed, link(7));
    await provider.markAsRead(secondFeed, link(2));
  });

  tearDown(() async {
    provider.dispose();
    await db.close();
  });

  Future<void> flush(WidgetTester tester) async {
    await tester.runAsync(() async {
      await provider.watchReadLinks(feed).first;
    });
    await tester.pumpAndSettle();
  }

  Future<void> pumpPage(
    WidgetTester tester, {
    Size size = const Size(1440, 900),
    double scale = 1,
    bool lightScene = false,
    AppVisualProfile profile = AppVisualProfile.moonHiddenSea,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        ChangeNotifierProvider<RssProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light(profile: profile),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: MoonSceneScope(
                needsTextBacking: lightScene,
                child: child!,
              ),
            ),
            home: const RssPage(),
          ),
        ),
      );
      await provider.watchReadLinks(feed).first;
    });
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    // Drift closes an unobserved query on its next timer turn.
    await tester.pump(const Duration(milliseconds: 20));
  }

  Future<void> tapAndWrite(WidgetTester tester, Finder button) async {
    provider.pendingReadWrite = null;
    await tester.runAsync(() async {
      await tester.tap(button);
      await Future<void>.delayed(Duration.zero);
      await provider.pendingReadWrite;
    });
    expect(provider.pendingReadWrite, isNotNull);
    await flush(tester);
  }

  Future<void> openReadRecordMenu(WidgetTester tester) async {
    final label = find
        .descendant(of: find.byType(TextButton), matching: find.text('已读记录管理'))
        .hitTestable();
    expect(label, findsOneWidget);
    final button = find
        .ancestor(
          of: label,
          matching: find.byWidgetPredicate(
            (widget) => widget is TextButton && widget.onPressed != null,
          ),
        )
        .first;
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    expect(button.hitTestable(), findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('真实列表按发布时间分页，统计包含所有页，能刷新和返回源列表', (tester) async {
    await pumpPage(tester);
    expect(find.byType(MoonRssArticleList), findsOneWidget);
    expect(find.text('共 12 篇 · 未读 10 篇'), findsOneWidget);
    expect(find.text('测试文章 1'), findsOneWidget);
    expect(find.text('真实订阅摘要，用于核对缩略图旁的文本'), findsOneWidget);
    final first = tester.getRect(find.byKey(ValueKey(link(1))));
    final second = tester.getRect(find.byKey(ValueKey(link(2))));
    expect(first.height, 88);
    expect(second.top - first.bottom, 8);
    expect(find.text('11-27 18:31'), findsOneWidget);
    expect(find.text('测试文章 6'), findsNothing);
    await tester.tap(find.byTooltip('下一页'));
    await tester.pumpAndSettle();
    expect(find.text('测试文章 6'), findsOneWidget);
    expect(find.text('测试文章 1'), findsNothing);
    expect(find.text('共 12 篇 · 未读 10 篇'), findsOneWidget);
    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    expect(find.text('测试文章 12'), findsOneWidget);
    await tester.tap(find.text('刷新'));
    await tester.pumpAndSettle();
    expect(provider.refreshed, [feed]);
    await tester.runAsync(() async {
      await tester.tap(find.text('返回源列表'));
      await provider.loadSources();
    });
    await tester.pumpAndSettle();
    expect(find.byType(MoonRssSourceList), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('菜单裁剪覆盖区，Escape 关闭，显式标记同步到真实记录和计数', (tester) async {
    await pumpPage(tester);
    final trigger = find.byTooltip('文章操作').first;
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    expect(find.text('标记已读'), findsOneWidget);
    expect(find.text('标记未读'), findsOneWidget);
    final clips = tester.widgetList<ClipPath>(find.byType(ClipPath));
    final cutout = clips.singleWhere(
      (widget) =>
          widget.clipper.runtimeType.toString() == '_ArticleMenuClipper',
    );
    final clipBox = tester.renderObject<RenderBox>(find.byWidget(cutout));
    final covered = clipBox.globalToLocal(tester.getCenter(find.text('标记已读')));
    final path = cutout.clipper!.getClip(clipBox.size);
    expect(path.contains(covered), isFalse);
    expect(path.contains(const Offset(5, 5)), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('标记已读'), findsNothing);

    await tester.tap(trigger);
    await tester.pumpAndSettle();
    await tapAndWrite(tester, find.text('标记已读'));
    expect(await tester.runAsync(() => provider.isRead(feed, link(1))), isTrue);
    expect(find.text('共 12 篇 · 未读 9 篇'), findsOneWidget);
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    await tapAndWrite(tester, find.text('标记未读'));
    expect(
      await tester.runAsync(() => provider.isRead(feed, link(1))),
      isFalse,
    );
    expect(find.text('共 12 篇 · 未读 10 篇'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('取消清空保留记录，本源操作隔离其他订阅，全部操作覆盖所有订阅', (tester) async {
    await pumpPage(tester);

    Future<void> open(String action) async {
      await openReadRecordMenu(tester);
      await tester.runAsync(() => tester.tap(find.text(action)));
      await tester.pumpAndSettle();
      expect(find.text(action), findsOneWidget);
      expect(find.textContaining('此操作不可撤销'), findsOneWidget);
    }

    await open('清空本源已读记录');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(await tester.runAsync(() => provider.isRead(feed, link(2))), isTrue);
    await open('清空本源已读记录');
    await tapAndWrite(tester, find.text('确定'));
    expect(
      await tester.runAsync(() => provider.isRead(feed, link(2))),
      isFalse,
    );
    expect(
      await tester.runAsync(() => provider.isRead(secondFeed, link(2))),
      isTrue,
    );
    expect(find.text('共 12 篇 · 未读 12 篇'), findsOneWidget);
    expect(find.text('测试文章 1'), findsOneWidget);
    await open('清空全部已读记录');
    await tapAndWrite(tester, find.text('确定'));
    expect(
      await tester.runAsync(() => provider.isRead(secondFeed, link(2))),
      isFalse,
    );
    await unmount(tester);
  });

  testWidgets('640 宽及 150% 字号可访问行菜单和确认框，浅场景切换墨蓝前景', (tester) async {
    await pumpPage(
      tester,
      size: const Size(640, 780),
      scale: 1.5,
      lightScene: true,
    );
    final article = tester.widget<Text>(find.text('测试文章 1'));
    expect(article.style!.color, const Color(0xFF19365D));
    await tester.tap(find.byTooltip('文章操作').first);
    await tester.pumpAndSettle();
    expect(find.text('标记未读'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await openReadRecordMenu(tester);
    await tester.tap(find.text('清空本源已读记录'));
    await tester.pumpAndSettle();
    expect(find.text('确定').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('历史主题回退月隐山海文章列表', (tester) async {
    await pumpPage(tester, profile: AppVisualProfile.quietLibrary);
    expect(find.byType(MoonRssArticleList), findsOneWidget);
    expect(find.text('测试文章 1'), findsOneWidget);
    expect(
      find.widgetWithText(TextButton, '已读记录管理').hitTestable(),
      findsOneWidget,
    );
    await unmount(tester);
  });

  testWidgets('打开文章沿用系统链接入口并持久化已读状态', (tester) async {
    await pumpPage(tester);
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final opened = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'launch') return null;
      opened.add(call.arguments['url'] as String);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tapAndWrite(tester, find.text('测试文章 1'));
    expect(opened, [link(1)]);
    expect(await tester.runAsync(() => provider.isRead(feed, link(1))), isTrue);
    expect(find.text('共 12 篇 · 未读 9 篇'), findsOneWidget);
    await unmount(tester);
  });
}
