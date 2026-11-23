import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/analyzer/source_js_library_loader.dart';
import 'package:legado_windows/data/dao/rss_source_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/rss_provider.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

// Fixed reference: jingshiro ae1c1622 Rss.kt:35-79 and
// BaseSource.kt:104-130. Exercise the desktop refresh/DAO/HTTP consumer, not
// just the header helper. XML stays a fixed-format parser in this batch.
void main() {
  late AppDatabase database;
  late RssSourceDao dao;
  late RssProvider provider;
  late HttpServer server;
  late StreamSubscription<HttpRequest> subscription;
  late String baseUrl;
  late List<({String path, Map<String, String> headers, DateTime time})>
  requests;
  late Map<String, String> libraries;

  setUp(() async {
    JsRuntime.configureForTesting(enableFetchPolyfill: false);
    SourceJsLibraryLoader.shared.resetForTesting();
    SourceCookieStore.clearPersistence();
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
    database = AppDatabase.forTesting(NativeDatabase.memory());
    dao = RssSourceDao(database);
    provider = RssProvider(database);
    requests = [];
    libraries = {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://${server.address.address}:${server.port}';
    subscription = server.listen((request) async {
      final headers = <String, String>{};
      request.headers.forEach((name, values) {
        headers[name] = values.join('; ');
      });
      requests.add((
        path: request.uri.path,
        headers: headers,
        time: DateTime.now(),
      ));
      if (request.uri.path.endsWith('.js')) {
        final library = libraries[request.uri.path];
        request.response.statusCode = library == null ? 404 : 200;
        request.response.write(library ?? 'missing');
      } else {
        request.response
          ..headers.contentType = ContentType('application', 'xml')
          ..headers.add('set-cookie', 'response=stored; Path=/')
          ..write('''<rss><channel><item><title>Feed article</title>
<link>$baseUrl/article</link><description>Feed body</description>
</item></channel></rss>''');
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    provider.dispose();
    await subscription.cancel();
    await server.close(force: true);
    await database.close();
    SourceJsLibraryLoader.shared.resetForTesting();
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
  });

  Future<String> addSource({
    String path = '/feed',
    String name = 'RSS fixture',
    String? header,
    String? jsLib,
    String variable = '{"token":"secret"}',
    String? concurrentRate,
  }) async {
    final url = '$baseUrl$path';
    await dao.insertRssSource(
      RssSourcesCompanion.insert(
        sourceUrl: url,
        sourceName: Value(name),
        sourceGroup: const Value('news'),
        variable: Value(variable),
        header: Value(header),
        jsLib: Value(jsLib),
        enabledCookieJar: const Value(false),
        concurrentRate: Value(concurrentRate),
      ),
    );
    return url;
  }

  test(
    'JSON headers reach HTTP and XML articles retain their source identity',
    () async {
      final url = await addSource(
        header: jsonEncode({
          'X-Token': 'scheme:token',
          'Referer': '$baseUrl/home',
          'Cookie': 'explicit=kept',
        }),
      );
      SourceLoginHeaderStore.saveInMemory(url, {
        'Cookie': 'login=hidden',
        'X-Login': 'retained',
      });
      SourceCookieStore.save(server.address.address, 'shared=hidden');
      await provider.loadArticles(url);
      expect(await provider.refreshArticles(url), 1);
      final headers = requests.single.headers;
      expect(headers['x-token'], 'scheme:token');
      expect(headers['referer'], '$baseUrl/home');
      expect(headers['cookie'], 'explicit=kept');
      expect(headers['x-login'], 'retained');
      expect(SourceCookieStore.cookieForUrl(url), 'shared=hidden');
      expect(provider.articles.single.origin, url);
      expect(provider.articles.single.content, 'Feed body');
      expect(
        (await dao.getRssSourceByUrl(url))!.lastUpdateTime,
        greaterThan(0),
      );
      expect(provider.isLoading, isFalse);
    },
  );

  for (final syntax in ['@js:', '<js>']) {
    test(
      '$syntax header reads library helpers and persisted source context',
      () async {
        const script = '''return JSON.stringify({
        'X-Token': token(), 'X-Source': source.sourceName,
        'X-Origin': source.sourceUrl, 'X-Group': source.sourceGroup,
        'X-Base': baseUrl, 'X-Cookies': String(source.enabledCookieJar)
      });''';
        final url = await addSource(
          header: '$syntax$script${syntax == '<js>' ? '</js>' : ''}',
          jsLib:
              "function token() { return 'LIB:' + JSON.parse(source.variable).token; }",
        );
        expect(await provider.refreshArticles(url), 1);
        expect(requests.single.headers, containsPair('x-token', 'LIB:secret'));
        expect(
          requests.single.headers,
          containsPair('x-source', 'RSS fixture'),
        );
        expect(requests.single.headers, containsPair('x-origin', url));
        expect(requests.single.headers, containsPair('x-base', url));
        expect(requests.single.headers, containsPair('x-group', 'news'));
        expect(requests.single.headers, containsPair('x-cookies', 'false'));
      },
    );
  }

  test(
    'template headers share one library initialization and refresh current variables',
    () async {
      final url = await addSource(
        header: jsonEncode({
          'X-Token': '{{token()}}',
          'X-Init': '{{initializations}}',
        }),
        jsLib:
            '''var initializations = (typeof initializations === 'undefined' ? 0 : initializations) + 1;
function token() { return source.sourceName + ':' + JSON.parse(source.variable).token; }''',
      );
      await provider.loadSources();
      expect(
        requests,
        isEmpty,
        reason: 'Loading the source list must not execute libraries',
      );
      await provider.refreshArticles(url);
      await (database.update(
        database.rssSources,
      )..where((t) => t.sourceUrl.equals(url))).write(
        const RssSourcesCompanion(
          sourceName: Value('Updated'),
          variable: Value('{"token":"new"}'),
        ),
      );
      await provider.refreshArticles(url);
      expect(requests.map((r) => r.headers['x-token']), [
        'RSS fixture:secret',
        'Updated:new',
      ]);
      expect(requests.map((r) => r.headers['x-init']), ['1', '1']);
    },
  );

  test(
    'same library text stays isolated by RSS source across concurrent refreshes',
    () async {
      const library =
          'var calls = 0; function token() { return source.sourceName + ":" + (++calls); }';
      final a = await addSource(
        path: '/a',
        name: 'A',
        jsLib: library,
        header: 'X-Token: {{token()}}',
        concurrentRate: '1200',
      );
      final b = await addSource(
        path: '/b',
        name: 'B',
        jsLib: library,
        header: 'X-Token: {{token()}}',
      );
      await Future.wait([
        provider.refreshArticles(a),
        provider.refreshArticles(b),
      ]);
      await provider.refreshArticles(a);
      final aRequests = requests.where((r) => r.path == '/a').toList();
      expect(aRequests.map((r) => r.headers['x-token']), ['A:1', 'A:2']);
      expect(
        requests.singleWhere((r) => r.path == '/b').headers['x-token'],
        'B:1',
      );
    },
  );

  test(
    'ordered remote libraries load once and edits invalidate the RSS realm',
    () async {
      libraries['/a.js'] = "var prefix = 'A';";
      libraries['/b.js'] = "function token() { return prefix + ':B'; }";
      final url = await addSource(
        jsLib: jsonEncode({'a': '$baseUrl/a.js', 'b': '$baseUrl/b.js'}),
        header: '@js:return JSON.stringify({"X-Token": token()});',
      );
      await provider.refreshArticles(url);
      await provider.refreshArticles(url);
      expect(requests.map((r) => r.path), ['/a.js', '/b.js', '/feed', '/feed']);
      expect(
        requests
            .where((r) => r.path == '/feed')
            .map((r) => r.headers['x-token']),
        ['A:B', 'A:B'],
      );
      await (database.update(
        database.rssSources,
      )..where((t) => t.sourceUrl.equals(url))).write(
        const RssSourcesCompanion(
          jsLib: Value("function token() { return 'edited'; }"),
        ),
      );
      await provider.refreshArticles(url);
      expect(requests.last.headers['x-token'], 'edited');
    },
  );

  test(
    'library initialization failure stops refresh before HTTP and can recover',
    () async {
      final url = await addSource(
        header: '@js:return JSON.stringify({"X-Token": token()});',
        jsLib: "throw new Error('broken library');",
      );
      await expectLater(
        provider.refreshArticles(url),
        throwsA(isA<SourceJsLibraryException>()),
      );
      expect(requests, isEmpty);
      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, contains('broken library'));
      expect((await dao.getRssSourceByUrl(url))!.lastUpdateTime, 0);
      await (database.update(
        database.rssSources,
      )..where((t) => t.sourceUrl.equals(url))).write(
        const RssSourcesCompanion(
          jsLib: Value("function token() { return 'repaired'; }"),
        ),
      );
      expect(await provider.refreshArticles(url), 1);
      expect(requests.single.headers['x-token'], 'repaired');
      expect(provider.errorMessage, isNull);
    },
  );

  test(
    'remote library download failure does not send an unauthenticated feed request',
    () async {
      final url = await addSource(
        jsLib: jsonEncode({'main': '$baseUrl/missing.js'}),
        header: 'X-Token: {{token()}}',
      );
      await expectLater(
        provider.refreshArticles(url),
        throwsA(isA<JsLibraryLoadException>()),
      );
      expect(requests.map((r) => r.path), ['/missing.js']);
      libraries['/missing.js'] = "function token() { return 'retry'; }";
      expect(await provider.refreshArticles(url), 1);
      expect(requests.last.headers['x-token'], 'retry');
    },
  );

  test(
    'a source without a library does not inherit a previous feed helper',
    () async {
      final a = await addSource(
        path: '/a',
        jsLib: "function token() { return 'private'; }",
        header: 'X-Token: {{token()}}',
      );
      final b = await addSource(
        path: '/b',
        header: jsonEncode({
          'X-Token': "{{typeof token === 'undefined' ? 'absent' : token()}}",
          'X-Source': '{{source.sourceUrl}}',
        }),
      );
      await provider.refreshArticles(a);
      await provider.refreshArticles(b);
      expect(requests.first.headers['x-token'], 'private');
      expect(requests.last.headers['x-token'], 'absent');
      expect(requests.last.headers['x-source'], b);
    },
  );
}
