import 'dart:io';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
  for (final viaCategory in [false, true]) {
    testWidgets(
      'default feed page preserves POST options via category=$viaCategory',
      (tester) async {
        await HttpOverrides.runWithHttpOverrides(() async {
          SharedPreferences.setMockInitialValues({
            'subscription_builtin_source_suppressed': true,
          });
          late AppDatabase db;
          late SubscriptionProvider provider;
          late HttpServer server;
          late String url;
          final requests = <String>[];
          await tester.runAsync(() async {
            db = AppDatabase.forTesting(NativeDatabase.memory());
            provider = SubscriptionProvider(db);
            await provider.loadSources();
            server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
            url = 'http://127.0.0.1:${server.port}/feed';
            server.listen((request) async {
              requests.add(
                "${request.method}:${await utf8.decoder.bind(request).join()}:${request.headers.value('x-page')}",
              );
              request.response.write(
                '''<rss><channel><item><title>Feed through page</title>
<link>/article</link><description>Inline body</description></item></channel></rss>''',
              );
              await request.response.close();
            });
            await provider.importFromJson(
              SubscriptionParser.parseSourceJson(
                jsonEncode({
                  'sourceUrl': viaCategory
                      ? url
                      : '$url,${jsonEncode({
                          'method': 'POST',
                          'body': {'page': 1},
                          'headers': {'X-Page': 'yes'},
                        })}',
                  'sourceName': 'Default feed',
                  if (viaCategory)
                    'sortUrl':
                        'Category::$url,${jsonEncode({
                          'method': 'POST',
                          'body': {'page': 1},
                          'headers': {'X-Page': 'yes'},
                        })}',
                }),
              ),
            );
          });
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
                    sourceUrl: url,
                    sourceName: 'Default feed',
                  ),
                ),
              ),
            );
            Future<void> waitFor(bool Function() ready) async {
              for (var i = 0; i < 150; i++) {
                await tester.runAsync(
                  () => Future<void>.delayed(const Duration(milliseconds: 20)),
                );
                await tester.pump(const Duration(milliseconds: 20));
                if (ready()) return;
              }
              fail('Subscription page did not reach the expected state');
            }

            await waitFor(
              () => find.byTooltip('切换到解析模式').evaluate().isNotEmpty,
            );
            await tester.tap(find.byTooltip('切换到解析模式'));
            await waitFor(
              () => find.text('该订阅源暂无文章，请稍后再试').evaluate().isNotEmpty,
            );
            await tester.runAsync(() => tester.tap(find.byTooltip('刷新')));
            await waitFor(
              () => find.text('Feed through page').evaluate().isNotEmpty,
            );
            expect(
              provider.articles.single.articleUrl,
              url.replaceFirst('/feed', '/article'),
            );
            expect(provider.articles.single.content, 'Inline body');
            expect(requests, ['POST:{"page":1}:yes']);
            expect(find.byTooltip('切换到 WebView'), findsOneWidget);
            expect(tester.takeException(), isNull);
          } finally {
            await tester.pumpWidget(const SizedBox.shrink());
            provider.dispose();
            await tester.runAsync(() async {
              await server.close(force: true);
              await db.close();
            });
          }
        }, _RealHttp());
      },
    );
  }
}
