import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/analyzer/source_js_library_loader.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/subscription/subscription_parser.dart';
import 'package:legado_windows/providers/subscription_provider.dart';
import 'package:legado_windows/ui/subscription/article_list_page.dart';

class _RealHttp extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)..idleTimeout = Duration.zero;
}

void main() {
  for (final scenario in ['tabs', 'retry', 'dispose']) {
    testWidgets('dynamic category page: $scenario', (tester) async {
      await HttpOverrides.runWithHttpOverrides(() async {
        SharedPreferences.setMockInitialValues({
          'subscription_builtin_source_suppressed': true,
        });
        JsRuntime.configureForTesting(enableFetchPolyfill: false);
        SourceJsLibraryLoader.shared.resetForTesting();
        late AppDatabase db;
        late SubscriptionProvider provider;
        late HttpServer server;
        late String base;
        final paths = <String>[];
        final bodies = <String>[];
        final release = Completer<void>();
        var fail = scenario == 'retry';
        await tester.runAsync(() async {
          db = AppDatabase.forTesting(NativeDatabase.memory());
          provider = SubscriptionProvider(db);
          await provider.loadSources();
          server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
          base = 'http://127.0.0.1:${server.port}';
          server.listen((r) async {
            paths.add(r.uri.path);
            bodies.add(await utf8.decoder.bind(r).join());
            if (r.uri.path == '/categories') {
              if (scenario == 'dispose') await release.future;
              if (fail) {
                r.response.statusCode = 503;
              } else {
                r.response.write(
                  'News::/news&&Science::/science,${jsonEncode({'method': 'POST', 'body': 'topic=science&&detail'})}',
                );
              }
            } else {
              r.response.write(
                '<article><a href="/post${r.uri.path}">'
                'Loaded ${r.uri.path}</a></article>',
              );
            }
            await r.response.close();
          });
          await provider.importFromJson(
            SubscriptionParser.parseSourceJson(
              jsonEncode({
                'sourceUrl': '$base/source',
                'sourceName': 'Dynamic categories',
                'sortUrl': '@js:java.ajax("$base/categories")',
                'loginUrl': '$base/login',
                'ruleArticles': 'article',
                'ruleTitle': 'a@text',
                'ruleLink': 'a@href',
              }),
            ),
          );
        });
        Future<void> waitFor(bool Function() ready) async {
          for (var i = 0; i < 150; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)),
            );
            await tester.pump(const Duration(milliseconds: 20));
            if (ready()) return;
          }
          throw StateError('Category page did not reach expected state');
        }

        try {
          await tester.pumpWidget(
            MultiProvider(
              providers: [
                Provider<AppDatabase>.value(value: db),
                ChangeNotifierProvider<SubscriptionProvider>.value(
                  value: provider,
                ),
              ],
              child: MaterialApp(
                home: ArticleListPage(
                  sourceUrl: '$base/source',
                  sourceName: 'Dynamic categories',
                ),
              ),
            ),
          );
          if (scenario == 'dispose') {
            await waitFor(() => paths.isNotEmpty);
            expect(find.text('加载中...'), findsOneWidget);
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.runAsync(() async {
              release.complete();
              await Future<void>.delayed(const Duration(milliseconds: 700));
            });
            await tester.pumpAndSettle(const Duration(milliseconds: 100));
            expect(tester.takeException(), isNull);
            expect(paths, ['/categories']);
          } else {
            if (scenario == 'retry') {
              await waitFor(() => find.text('加载失败').evaluate().isNotEmpty);
              expect(find.byTooltip('刷新'), findsNothing);
              expect(find.byTooltip('登录'), findsOneWidget);
              expect(paths, ['/categories']);
              fail = false;
              await tester.runAsync(() => tester.tap(find.text('重试')));
            }
            await waitFor(() => find.text('Science').evaluate().isNotEmpty);
            await tester.tap(find.text('Science'));
            await waitFor(() => !provider.isLoading);
            await tester.runAsync(() => tester.tap(find.byTooltip('刷新')));
            await waitFor(
              () => find.text('Loaded /science').evaluate().isNotEmpty,
            );
            expect(provider.articles.single.sourceUrl, '$base/science');
            expect(bodies.last, 'topic=science&&detail');
            // Rebuilding, refreshing and changing tabs must keep the same resolved menu.
            await tester.pump();
            await tester.tap(find.text('News'));
            await waitFor(() => !provider.isLoading);
            await tester.runAsync(() => tester.tap(find.byTooltip('刷新')));
            await waitFor(
              () => find.text('Loaded /news').evaluate().isNotEmpty,
            );
            expect(paths, [
              if (scenario == 'retry') '/categories',
              '/categories',
              '/science',
              '/news',
            ]);
            expect(provider.articles.single.sourceUrl, '$base/news');
            expect(tester.takeException(), isNull);
          }
        } finally {
          if (!release.isCompleted) release.complete();
          await tester.pumpWidget(const SizedBox.shrink());
          provider.dispose();
          await tester.runAsync(() async {
            await server.close(force: true);
            await db.close();
          });
          SourceJsLibraryLoader.shared.resetForTesting();
        }
      }, _RealHttp());
    });
  }
}
