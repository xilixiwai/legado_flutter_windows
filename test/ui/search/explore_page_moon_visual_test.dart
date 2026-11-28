import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/ui/search/explore_page.dart';
import 'package:legado_windows/ui/theme/app_background.dart';
import 'package:legado_windows/ui/theme/app_background_config.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';

const _renderKey = ValueKey('explore-page-render');
const _pageKey = ValueKey('explore-page');
const _renderDirectory = String.fromEnvironment(
  'MOON_BUSINESS_RENDER_EVIDENCE',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (_renderDirectory.isEmpty) return;
    for (final (family, file) in [
      ('Microsoft YaHei UI', 'msyh.ttc'),
      ('Microsoft YaHei', 'msyh.ttc'),
      ('Roboto', 'msyh.ttc'),
    ]) {
      final bytes = await File('C:/Windows/Fonts/$file').readAsBytes();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    final fontManifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final entry in fontManifest) {
      final loader = FontLoader(entry['family']);
      for (final font in entry['fonts']) {
        loader.addFont(rootBundle.load(font['asset']));
      }
      await loader.load();
    }
    await Directory(_renderDirectory).create(recursive: true);
  });

  testWidgets('Moon category list and cover view retain readable local glass', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);
    final overrides = _LoopbackHttpOverrides();
    HttpServer? server;
    try {
      await HttpOverrides.runWithHttpOverrides(() async {
        server = await tester.runAsync(
          () => HttpServer.bind(InternetAddress.loopbackIPv4, 0),
        );
        final baseUrl = 'http://${server!.address.host}:${server!.port}';
        var requests = 0;
        unawaited(() async {
          await for (final request in server!) {
            requests++;
            request.response.headers.contentType = ContentType.html;
            request.response.write(
              List.generate(
                6,
                (index) =>
                    '''
                  <div class="book">
                    <a href="/book/$index">book</a>
                    <h2>山海之间 ${index + 1}</h2>
                    <span class="author">青山</span>
                    <span class="kind">山海 / 奇幻</span>
                    <p class="intro">隔离样本简介 ${index + 1}，用于检查分类浏览的信息层级。</p>
                  </div>
                ''',
              ).join(),
            );
            await request.response.close();
          }
        }());

        final source = BookSource(
          bookSourceUrl: '$baseUrl/source',
          bookSourceName: '隔离书源',
          exploreUrl: '$baseUrl/explore',
          ruleExplore: jsonEncode({
            'bookList': '.book',
            'name': 'h2@text',
            'author': '.author@text',
            'kind': '.kind@text',
            'intro': '.intro@text',
            'bookUrl': 'a@href',
          }),
        );

        await tester.pumpWidget(
          _exploreApp(
            source: source,
            theme: AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
            background: _defaultMoonBackground(),
            needsTextBacking: false,
          ),
        );

        await _waitFor(tester, () => find.text('山海之间 1').evaluate().isNotEmpty);
        await _waitFor(
          tester,
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        );
        expect(requests, 2);
        expect(find.text('青山'), findsWidgets);
        expect(find.text('山海 / 奇幻'), findsWidgets);
        expect(find.byType(MoonGlassPanel), findsWidgets);
        expect(find.byType(BackdropFilter), findsNothing);
        final panel = tester
            .widgetList<MoonGlassPanel>(find.byType(MoonGlassPanel))
            .first;
        expect(panel.fill, MoonThemeTokens(dark: false).panel);
        expect(
          tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
          isNull,
        );
        await _capture(tester, 'explore-light-wide-list.png');

        await tester.tap(find.byTooltip('大图显示'));
        await tester.pump();
        expect(find.text('隔离样本简介 1，用于检查分类浏览的信息层级。'), findsWidgets);
        expect(find.byType(MoonGlassPanel), findsWidgets);
        expect(find.byType(BackdropFilter), findsNothing);
        expect(tester.takeException(), isNull);
        await _capture(tester, 'explore-light-wide-large.png');

        tester.view.devicePixelRatio = 1.5;
        tester.view.physicalSize = const Size(960, 1080);
        await tester.pumpWidget(
          _exploreApp(
            source: source,
            theme: AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
            background: const ColoredBox(color: Colors.white),
            needsTextBacking: true,
            textScaler: const TextScaler.linear(1.25),
          ),
        );
        await tester.pump();
        expect(find.text('山海之间 1'), findsOneWidget);
        expect(tester.takeException(), isNull);
        final brightPanels = tester.widgetList<MoonGlassPanel>(
          find.byType(MoonGlassPanel),
        );
        expect(
          brightPanels.every(
            (panel) => panel.fill == MoonThemeTokens(dark: false).textScrim,
          ),
          isTrue,
        );
        final brightAppBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(
          brightAppBar.backgroundColor,
          MoonThemeTokens(dark: false).textScrim,
        );
        expect(brightAppBar.foregroundColor, MoonThemeTokens(dark: false).ink);
        await _capture(tester, 'explore-bright-narrow-large-125.png');

        await tester.tap(find.byTooltip('列表显示'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await _capture(tester, 'explore-bright-narrow-list-125.png');

        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpWidget(
          _exploreApp(
            source: source,
            theme: AppTheme.dark(profile: AppVisualProfile.moonHiddenSea),
            background: _defaultMoonBackground(),
            needsTextBacking: false,
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        await _capture(tester, 'explore-dark-wide-list.png');
      }, overrides);
    } finally {
      if (server != null) {
        await tester.runAsync(() => server!.close(force: true));
      }
      overrides.close();
      tester.view.reset();
    }
  });

  testWidgets(
    'bright custom background gives empty state a local text backing',
    (tester) async {
      final tokens = MoonThemeTokens(dark: false);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
          home: MoonSceneScope(
            needsTextBacking: true,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: Colors.white),
                ExplorePage(
                  source: const BookSource(
                    bookSourceUrl: 'https://fixture.invalid/source',
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await _waitFor(tester, () => find.text('暂无发现内容').evaluate().isNotEmpty);

      expect(find.text('暂无发现内容'), findsOneWidget);
      expect(find.text('• 发现URL'), findsOneWidget);
      final panel = tester.widget<MoonGlassPanel>(find.byType(MoonGlassPanel));
      expect(panel.fill, tokens.textScrim);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

Widget _exploreApp({
  required BookSource source,
  required ThemeData theme,
  required Widget background,
  required bool needsTextBacking,
  TextScaler textScaler = TextScaler.noScaling,
}) => MaterialApp(
  theme: _renderDirectory.isEmpty
      ? theme
      : theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'Microsoft YaHei UI'),
          primaryTextTheme: theme.primaryTextTheme.apply(
            fontFamily: 'Microsoft YaHei UI',
          ),
        ),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: textScaler),
      child: MoonSceneScope(
        needsTextBacking: needsTextBacking,
        child: RepaintBoundary(
          key: _renderKey,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(child: background),
              ExplorePage(key: _pageKey, source: source),
            ],
          ),
        ),
      ),
    ),
  ),
);

Widget _defaultMoonBackground() => const AppBackgroundImage(
  config: AppBackgroundConfig(),
  catalog: AppBackgroundCatalog.fallback,
);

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

Future<void> _waitFor(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 100; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
    if (ready()) return;
  }
  fail('分类浏览未达到预期状态');
}

class _LoopbackHttpOverrides extends HttpOverrides {
  final clients = <HttpClient>[];

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context)..idleTimeout = Duration.zero;
    clients.add(client);
    return client;
  }

  void close() {
    for (final client in clients) {
      client.close(force: true);
    }
  }
}
