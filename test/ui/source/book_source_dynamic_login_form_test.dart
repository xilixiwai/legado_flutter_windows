import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/source_js_library_loader.dart';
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
  const sourceUrl = 'https://dynamic-login.example';
  const definitions = '''@js:
    function rows() { return makeRows(); }
    function login() {
      var info = source.getLoginInfoMap();
      info.token = 'fresh-token';
      source.putLoginInfo(info);
      source.putLoginHeader({'X-Form': JSON.stringify(info)});
    }
  ''';
  const library = '''function makeRows() { return [
    {name:'账号', default:' reader '},
    {name:'线路', type:'select', chars:['一线','二线'], default:'二线'},
    {name:'登录', type:'button', action:'source.login();'}
  ]; }''';

  setUp(() async {
    SourceJsLibraryLoader.shared.resetForTesting();
    database = AppDatabase.forTesting(NativeDatabase.memory());
    cache = CacheDao(database);
    sources = BookSourceProvider(database);
    await sources.loadSources();
  });

  tearDown(() async {
    sources.dispose();
    SourceJsLibraryLoader.shared.resetForTesting();
    SourceCookieStore.clearPersistence();
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
    await database.close();
  });

  Future<void> configure(String ui, {String url = sourceUrl}) async {
    await sources.importFromJson(
      jsonEncode({
        'bookSourceUrl': url,
        'bookSourceName': '动态登录测试',
        'loginUrl': definitions,
        'jsLib': library,
        'loginUi': ui,
      }),
    );
  }

  Future<void> open(WidgetTester tester, {bool settle = true}) async {
    await tester.binding.setSurfaceSize(const Size(560, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(1.25)),
          child: child!,
        ),
        home: BookSourceLoginPage(
          source: sources.allSources.single,
          cacheDao: cache,
          cookieDao: CookieDao(database),
        ),
      ),
    );
    if (settle) await tester.pumpAndSettle();
  }

  Finder input() => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == '账号',
  );

  for (final ui in [
    '@js:JSON.stringify(rows());',
    '<js>return JSON.stringify(rows());</js>',
    // Desktop also accepts a native array completion value.
    '@js:rows();',
  ]) {
    testWidgets('dynamic form consumes loginUrl helpers and jsLib: $ui', (
      tester,
    ) async {
      await configure(ui);
      await open(tester);
      expect(tester.widget<TextField>(input()).controller!.text, ' reader ');
      expect(find.text('二线'), findsOneWidget);
      expect(
        await SourceLoginInfoStore.load(cache, sourceUrl),
        {'账号': ' reader ', '线路': '二线'},
        reason: 'defaults must be persisted before any login action',
      );
      expect(
        SourceLoginHeaderStore.headersForSourceUrl(sourceUrl),
        isEmpty,
        reason: 'building the form must not call login()',
      );
      await tester.tap(find.text('登录'));
      await tester.pumpAndSettle();
      expect(
        await SourceLoginInfoStore.load(cache, sourceUrl),
        containsPair('token', 'fresh-token'),
      );
      // A second action previously overwrote hidden state with the opening snapshot.
      await tester.enterText(input(), ' changed ');
      await tester.tap(find.text('登录'));
      await tester.pumpAndSettle();
      final sent = jsonDecode(
        SourceLoginHeaderStore.headersForSourceUrl(sourceUrl)['X-Form']!,
      );
      expect(sent, containsPair('账号', ' changed '));
      expect(sent, containsPair('token', 'fresh-token'));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'dynamic generation preserves saved empty values and explicit state writes',
    (tester) async {
      await SourceLoginInfoStore.save(cache, sourceUrl, {
        '账号': '',
        'hidden': 'keep',
      });
      await configure('''@js:
      var info = source.getLoginInfoMap();
      info.generated = 'keep-too'; source.putLoginInfo(info);
      JSON.stringify(rows());
    ''');
      await open(tester);
      expect(tester.widget<TextField>(input()).controller!.text, '');
      expect(await SourceLoginInfoStore.load(cache, sourceUrl), {
        '账号': '',
        '线路': '二线',
        'hidden': 'keep',
        'generated': 'keep-too',
      });
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'saving a static form merges fresh hidden state and respects removal',
    (tester) async {
      await configure(
        jsonEncode([
          {'name': '账号', 'default': 'reader'},
          {
            'name': '查看',
            'type': 'button',
            'action':
                "source.putLoginHeader({'X-Form': JSON.stringify(source.getLoginInfoMap())});",
          },
        ]),
      );
      await SourceLoginInfoStore.save(cache, sourceUrl, {
        '账号': 'saved',
        'removed': 'old',
      });
      await open(tester);
      await SourceLoginInfoStore.save(cache, sourceUrl, {
        '账号': 'saved',
        'token': 'new',
      });
      await tester.tap(find.text('查看'));
      await tester.pumpAndSettle();
      final sent = jsonDecode(
        SourceLoginHeaderStore.headersForSourceUrl(sourceUrl)['X-Form']!,
      );
      expect(sent, containsPair('token', 'new'));
      expect(sent, isNot(contains('removed')));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final script in ['throw new Error("bad");', '"{}";', 'null;']) {
    testWidgets(
      'invalid dynamic result shows an error and preserves saved data: $script',
      (tester) async {
        await configure('@js:$script');
        await SourceLoginInfoStore.save(cache, sourceUrl, {'token': 'keep'});
        await open(tester);
        expect(find.textContaining('动态登录表单'), findsOneWidget);
        expect(input(), findsNothing);
        expect(await SourceLoginInfoStore.load(cache, sourceUrl), {
          'token': 'keep',
        });
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  var fixtureIndex = 20;
  for (final closeEarly in [false, true]) {
    testWidgets(
      'HTTP generated form ${closeEarly ? 'can close while loading' : 'uses real response once'}',
      (tester) async {
        final http = _RealHttpOverrides();
        addTearDown(http.close);
        await HttpOverrides.runWithHttpOverrides(() async {
          final server = (await tester.runAsync(
            () => HttpServer.bind(
              InternetAddress('127.0.0.${++fixtureIndex}'),
              0,
            ),
          ))!;
          final baseUrl = 'http://${server.address.host}:${server.port}';
          final gate = Completer<void>();
          var count = 0;
          final serving = () async {
            await for (final request in server) {
              count++;
              await gate.future;
              request.response.headers.contentType = ContentType.json;
              request.response.write(
                jsonEncode([
                  {'name': '账号', 'default': 'http-reader'},
                ]),
              );
              await request.response.close();
            }
          }();
          try {
            await configure(
              '@js:java.ajax("$baseUrl/ui");',
              url: '$baseUrl/source',
            );
            await open(tester, settle: false);
            await _waitFor(tester, () => count == 1);
            if (closeEarly) await tester.pumpWidget(const SizedBox.shrink());
            gate.complete();
            if (closeEarly) {
              await _waitFor(tester, () async {
                final info = await tester.runAsync(
                  () => SourceLoginInfoStore.load(cache, '$baseUrl/source'),
                );
                return info?['账号'] == 'http-reader';
              });
              await tester.pumpAndSettle();
            } else {
              await _waitFor(tester, () => input().evaluate().isNotEmpty);
              expect(
                tester.widget<TextField>(input()).controller!.text,
                'http-reader',
              );
              expect(
                count,
                1,
                reason: 'HTTP replay must reuse the fetched response',
              );
              expect(
                await tester.runAsync(
                  () => SourceLoginInfoStore.load(cache, '$baseUrl/source'),
                ),
                {'账号': 'http-reader'},
              );
              await tester.pumpWidget(const SizedBox.shrink());
            }
            expect(tester.takeException(), isNull);
          } finally {
            if (!gate.isCompleted) gate.complete();
            await tester.runAsync(() async {
              await server.close(force: true);
              await serving;
            });
          }
        }, http);
      },
    );
  }
}

Future<void> _waitFor(
  WidgetTester tester,
  FutureOr<bool> Function() ready,
) async {
  for (var i = 0; i < 250; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
    if (await ready()) return;
  }
  fail('动态登录表单未达到预期状态');
}

class _RealHttpOverrides extends HttpOverrides {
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
