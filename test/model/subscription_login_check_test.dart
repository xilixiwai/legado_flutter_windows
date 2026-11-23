import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/analyzer/source_js_library_loader.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/subscription/subscription_parser.dart';
import 'package:legado_windows/providers/subscription_provider.dart';

// The Windows boolean login contract already used by books is deliberately
// narrower than Android's response-replacing loginCheckJs contract.
void main() {
  late AppDatabase db;
  late HttpServer server;
  late StreamSubscription<HttpRequest> listener;
  late String base;
  late Set<String> denied;
  late List<String> requests;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'subscription_builtin_source_suppressed': true,
    });
    JsRuntime.configureForTesting(enableFetchPolyfill: false);
    SourceJsLibraryLoader.shared.resetForTesting();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    denied = {};
    requests = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    listener = server.listen((r) async {
      final path = r.uri.path;
      requests.add(path);
      if (path == '/redirect') {
        r.response.statusCode = 302;
        r.response.headers.set('location', '/feed');
      } else {
        r.response.write(
          '${denied.contains(path) ? "LOGIN_REQUIRED" : "OK"}<html><body>'
          '${path == "/post" ? "<main>Full body</main>" : "<article><a href=\"/post\">Article</a></article>"}'
          '${path == "/feed" ? "<a class=\"next\" href=\"/next\">Next</a>" : ""}</body></html>',
        );
      }
      await r.response.close();
    });
  });
  tearDown(() async {
    await listener.cancel();
    await server.close(force: true);
    await db.close();
    SourceJsLibraryLoader.shared.resetForTesting();
  });

  Future<SubscriptionProvider> provider([
    Map<String, Object?> extra = const {},
  ]) async {
    final p = SubscriptionProvider(db);
    await p.loadSources();
    addTearDown(p.dispose);
    await p.importFromJson(
      SubscriptionParser.parseSourceJson(
        jsonEncode({
          'sourceUrl': '$base/feed',
          'sourceName': 'Login feed',
          'ruleArticles': 'article',
          'ruleTitle': 'a@text',
          'ruleLink': 'a@href',
          'ruleContent': 'main@text',
          'ruleNextPage': '.next@href',
          'loginCheckJs': '@js:result.body.indexOf("LOGIN_REQUIRED") < 0',
          ...extra,
        }),
      ),
    );
    return p;
  }

  test(
    'denied list is not saved or marked refreshed, repaired login retries',
    () async {
      denied.add('/feed');
      final p = await provider();
      await p.refreshSource('$base/feed');
      expect(p.errorMessage, contains('登录'));
      expect(p.articles, isEmpty);
      expect(
        (await db.select(db.subscriptionSources).getSingle()).lastUpdateTime,
        0,
      );
      expect(p.isRefreshing, isFalse);
      denied.clear();
      await p.refreshSource('$base/feed');
      expect(p.errorMessage, isNull);
      expect(p.articles, hasLength(1));
    },
  );

  test('denied pagination keeps page available for retry', () async {
    final p = await provider();
    await p.refreshSource('$base/feed');
    denied.add('/next');
    await p.loadMore('$base/feed');
    expect(p.errorMessage, contains('登录'));
    expect(p.hasMore, isTrue);
    expect(p.isLoadingMore, isFalse);
    denied.clear();
    await p.loadMore('$base/feed');
    expect(p.errorMessage, isNull);
    expect(p.hasMore, isFalse);
    expect(requests.where((p) => p == '/next'), hasLength(2));
  });

  test('denied detail is not cached and can retry after login', () async {
    final p = await provider();
    await p.refreshSource('$base/feed');
    final article = p.articles.single;
    denied.add('/post');
    await expectLater(p.loadArticleContent(article), throwsA(anything));
    expect(
      (await db.select(db.subscriptionArticles).getSingle()).content,
      isNull,
    );
    denied.clear();
    final loaded = await p.loadArticleContent(article);
    expect(loaded.content, 'Full body');
    await p.loadArticleContent(loaded);
    expect(requests.where((p) => p == '/post'), hasLength(2));
  });

  test(
    'shared library and latest source variables participate before parsing',
    () async {
      final p = await provider({
        'variable': 'deny',
        'jsLib': 'function allowed() { return source.variable === "allow"; }',
        'loginCheckJs': 'allowed()',
      });
      await p.refreshSource('$base/feed');
      expect(p.errorMessage, contains('登录'));
      await db
          .update(db.subscriptionSources)
          .write(const SubscriptionSourcesCompanion(variable: Value('allow')));
      await p.refreshSource('$base/feed');
      expect(p.errorMessage, isNull);
      expect(p.articles, hasLength(1));
    },
  );

  test(
    'checks final redirect URL and leaves unconfigured sources working',
    () async {
      final p = await provider({'loginCheckJs': 'result.url === "$base/feed"'});
      await p.refreshSource('$base/feed', requestUrl: '$base/redirect');
      expect(p.errorMessage, isNull);
      expect(p.articles, hasLength(1));
      await db
          .update(db.subscriptionSources)
          .write(const SubscriptionSourcesCompanion(loginCheckJs: Value(null)));
      denied.add('/feed');
      await p.refreshSource('$base/feed');
      expect(p.errorMessage, isNull);
    },
  );

  test(
    'broken check reports error instead of silently importing content',
    () async {
      final p = await provider({
        'loginCheckJs': 'throw new Error("broken check");',
      });
      await p.refreshSource('$base/feed');
      expect(p.errorMessage, contains('登录'));
      expect(p.articles, isEmpty);
    },
  );
}
