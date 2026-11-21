import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart' hide BookSource;
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/dao/cookie_dao.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/ui/source/book_source_login_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';
import 'package:legado_windows/utils/source_login_info_store.dart';

void main() {
  late AppDatabase database;
  late CacheDao cache;
  late BookSourceProvider sources;
  const sourceUrl = 'https://login-form.example';

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    cache = CacheDao(database);
    sources = BookSourceProvider(database);
    await sources.loadSources();
    await sources.importFromJson(
      jsonEncode({
        'bookSourceUrl': sourceUrl,
        'bookSourceName': '登录表单测试',
        'loginUrl':
            '@js:function login() { source.putLoginHeader({"X-Form": JSON.stringify(source.getLoginInfoMap())}); }',
        'loginUi': jsonEncode([
          {'name': '账号', 'default': 'reader'},
          {'name': '密码', 'type': 'password', 'default': ' initial '},
          {
            'name': '线路',
            'type': 'select',
            'chars': ['一线', null, '二线', '二线'],
            'default': '二线',
            'action': 'source.login();',
          },
          {
            'name': '模式',
            'type': 'toggle',
            'chars': ['关闭', '开启', '自动'],
            'action': 'source.login();',
          },
          {'name': '空选项', 'type': 'select', 'chars': []},
          {
            'name': '登录',
            'type': 'button',
            'action': 'source.putLoginInfo(result); source.login();',
          },
        ]),
      }),
    );
  });

  tearDown(() async {
    sources.dispose();
    SourceCookieStore.clearPersistence();
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
    await database.close();
  });

  Future<void> open(
    WidgetTester tester, {
    ThemeData? theme,
    Size size = const Size(1000, 800),
    double textScale = 1,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: BookSourceLoginPage(
          source: sources.allSources.single,
          cacheDao: cache,
          cookieDao: CookieDao(database),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder input(String name) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == name,
  );

  testWidgets('JSON source defaults reach actual form and login action', (
    tester,
  ) async {
    await open(tester);
    expect(tester.widget<TextField>(input('账号')).controller!.text, 'reader');
    expect(tester.widget<TextField>(input('密码')).controller!.text, ' initial ');
    expect(tester.widget<TextField>(input('密码')).obscureText, isTrue);
    expect(find.text('二线'), findsOneWidget);
    expect(find.text('模式：关闭'), findsOneWidget);
    await tester.tap(find.text('模式：关闭'));
    await tester.pumpAndSettle();
    expect(find.text('模式：开启'), findsOneWidget);
    expect(
      jsonDecode(
        SourceLoginHeaderStore.headersForSourceUrl(sourceUrl)['X-Form']!,
      ),
      containsPair('模式', '开启'),
      reason: 'toggle action must consume the updated selection',
    );
    await tester.tap(find.text('二线'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('一线').last);
    await tester.pumpAndSettle();
    expect(
      jsonDecode(
        SourceLoginHeaderStore.headersForSourceUrl(sourceUrl)['X-Form']!,
      ),
      containsPair('线路', '一线'),
      reason: 'select action must consume the updated selection',
    );
    await tester.enterText(input('密码'), ' secret ');
    await tester.tap(find.text('登录'));
    await tester.pumpAndSettle();
    final info = await cache.getCacheValue(
      SourceLoginInfoStore.cacheKey(sourceUrl),
    );
    expect(jsonDecode(info!), containsPair('密码', ' secret '));
    final sent = jsonDecode(
      SourceLoginHeaderStore.headersForSourceUrl(sourceUrl)['X-Form']!,
    );
    expect(sent, containsPair('线路', '一线'));
    expect(sent, containsPair('模式', '开启'));
    expect(sent, containsPair('密码', ' secret '));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('saved values and explicit empty text survive reopen and login', (
    tester,
  ) async {
    await SourceLoginInfoStore.save(cache, sourceUrl, {
      '账号': '',
      '密码': ' saved ',
      '线路': '旧线路',
      '模式': '自动',
      '隐藏键': 'keep',
    });
    await open(tester, theme: AppTheme.dark());
    expect(tester.widget<TextField>(input('账号')).controller!.text, '');
    expect(tester.widget<TextField>(input('密码')).controller!.text, ' saved ');
    expect(find.text('旧线路'), findsOneWidget);
    expect(find.text('模式：自动'), findsOneWidget);
    await tester.enterText(input('密码'), '');
    await tester.tap(find.text('登录'));
    await tester.pumpAndSettle();
    final info = await SourceLoginInfoStore.load(cache, sourceUrl);
    expect(info, containsPair('账号', ''));
    expect(info, containsPair('密码', ''));
    expect(info, containsPair('隐藏键', 'keep'));
    final sent = jsonDecode(
      SourceLoginHeaderStore.headersForSourceUrl(sourceUrl)['X-Form']!,
    );
    expect(sent, containsPair('密码', ''));
    await tester.pumpWidget(const SizedBox.shrink());
    await open(tester);
    expect(tester.widget<TextField>(input('密码')).controller!.text, '');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('narrow form scales, disables empty choices and cycles chars', (
    tester,
  ) async {
    await open(tester, size: const Size(560, 480), textScale: 1.25);
    final emptyChoice = tester.widget<DropdownButtonFormField<String>>(
      find.byWidgetPredicate(
        (widget) =>
            widget is DropdownButtonFormField<String> &&
            widget.decoration.labelText == '空选项',
      ),
    );
    expect(emptyChoice.onChanged, isNull);
    for (final label in ['关闭', '开启', '自动']) {
      await tester.ensureVisible(find.text('模式：$label'));
      await tester.tap(find.text('模式：$label'));
      await tester.pumpAndSettle();
    }
    expect(find.text('模式：关闭'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(
      tester.takeException(),
      isNull,
      reason: 'form-only route must dispose without initializing WebView',
    );
  });
}
