import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/rule_sub_provider.dart';
import 'package:legado_windows/ui/source/rule_sub_page.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase database;
  late _JsonAdapter adapter;
  late Dio dio;
  late RuleSubProvider provider;
  const sourceUrl = 'https://fixture.invalid/sources.json';

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    adapter = _JsonAdapter();
    dio = Dio()..httpClientAdapter = adapter;
    provider = RuleSubProvider(database, dio: dio);
    await provider.addSub(sourceUrl, name: '起点中文网');
  });

  tearDown(() async {
    dio.close(force: true);
    provider.dispose();
    await database.close();
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    Size size = const Size(1280, 820),
    double textScale = 1,
    bool dark = false,
    bool lightScene = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider<RuleSubProvider>.value(
        value: provider,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
          darkTheme: AppTheme.dark(profile: AppVisualProfile.moonHiddenSea),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: MoonSceneScope(
              needsTextBacking: lightScene,
              child: ColoredBox(
                color: lightScene
                    ? const Color(0xFFF5F8FC)
                    : const Color(0xFF243A59),
                child: child!,
              ),
            ),
          ),
          home: const RuleSubPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('添加表单验证地址并保存可选名称', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('添加订阅'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '纵横中文网');
    await tester.enterText(fields.at(1), 'example.invalid/no-scheme');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(find.text('请输入有效的 HTTP 或 HTTPS 地址'), findsOneWidget);

    await tester.enterText(fields.at(1), 'https://fixture.invalid/second.json');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(provider.subs, hasLength(2));
    expect(provider.subs.last.sourceName, '纵横中文网');
    expect(provider.subs.last.lastUpdateTime, 0);
  });

  testWidgets('更新期间显示对应订阅状态，成功后更新时间落库', (tester) async {
    adapter.holdNextResponse();
    await pumpPage(tester);
    await tester.tap(find.text('更新此订阅'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(provider.isLoading, isTrue);
    expect(provider.isSourceUpdating(sourceUrl), isTrue);
    expect(find.text('更新中…'), findsNWidgets(2));

    adapter.releaseResponse();
    await tester.pumpAndSettle();
    expect(provider.isLoading, isFalse);
    expect(provider.subs.single.lastUpdateTime, greaterThan(0));
    expect(find.text('从未更新'), findsNothing);
  });

  testWidgets('启停和删除确认沿用原订阅操作，640px高缩放无溢出', (tester) async {
    await pumpPage(
      tester,
      size: const Size(640, 800),
      textScale: 1.25,
      lightScene: true,
    );
    final toggle = find.byKey(const ValueKey('rule-sub-toggle-$sourceUrl'));
    expect(tester.widget<Switch>(toggle).value, isTrue);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(provider.subs.single.enabled, isFalse);

    await tester.tap(find.byTooltip('删除订阅'));
    await tester.pumpAndSettle();
    expect(find.text('确定要删除“起点中文网”吗？已导入的书源不会被删除。'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(provider.subs, hasLength(1));

    await tester.tap(find.byTooltip('删除订阅'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(provider.subs, isEmpty);
    expect(tester.takeException(), isNull);
  });
}

class _JsonAdapter implements HttpClientAdapter {
  Completer<ResponseBody>? _pending;

  void holdNextResponse() => _pending = Completer<ResponseBody>();

  void releaseResponse() {
    final pending = _pending;
    _pending = null;
    pending?.complete(_emptyJson());
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final pending = _pending;
    if (pending != null) return pending.future;
    return _emptyJson();
  }

  @override
  void close({bool force = false}) {}

  ResponseBody _emptyJson() => ResponseBody.fromString(
    '[]',
    200,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}
