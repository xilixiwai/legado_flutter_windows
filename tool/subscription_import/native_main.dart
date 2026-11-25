// Native WebView2 regression probe. Never run against the user's database.
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:path_provider_windows/path_provider_windows.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_windows/shared_preferences_windows.dart';
import 'package:webview_windows/webview_windows.dart';
import 'package:window_manager/window_manager.dart';

import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/providers/subscription_provider.dart';
import 'package:legado_windows/ui/subscription/article_list_page.dart';
import 'package:legado_windows/utils/path_utils.dart';

class _Paths extends PathProviderWindows {
  _Paths(this.root);
  final String root;
  @override
  Future<String> getApplicationSupportPath() async => '$root/preferences';
  @override
  Future<String> getApplicationDocumentsPath() async => '$root/documents';
  @override
  Future<String> getTemporaryPath() async => '$root/temp';
  @override
  Future<String> getApplicationCachePath() async => '$root/cache';
}

List<T> _widgets<T extends Widget>() {
  final found = <T>[];
  void visit(Element e) {
    if (e.widget is T) found.add(e.widget as T);
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return found;
}

Future<void> _until(FutureOr<bool> Function() predicate) async {
  final clock = Stopwatch()..start();
  while (!await predicate()) {
    if (clock.elapsed.inSeconds >= 20) throw TimeoutException('probe endpoint');
    await Future<void>.delayed(const Duration(milliseconds: 30));
  }
}

Future<List<int>> _readBodyBytes(HttpRequest request) async {
  final bytes = <int>[];
  await for (final chunk in request) {
    bytes.addAll(chunk);
  }
  return bytes;
}

String _hexBytes(List<int> bytes) =>
    bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

Future<void> main() async {
  final root = Directory.current.absolute.path;
  final bootstrapLog = File('$root/bootstrap-progress.log');
  void markBootstrap(String stage) {
    bootstrapLog.writeAsStringSync('$stage\n', mode: FileMode.append);
  }

  markBootstrap('main-entered');
  WidgetsFlutterBinding.ensureInitialized();
  markBootstrap('flutter-binding-ready');
  if (!File('$root/.subscription-import-sandbox').existsSync()) {
    throw StateError('Isolated sandbox marker required');
  }
  markBootstrap('sandbox-marker-ready');
  final request =
      jsonDecode(await File('$root/request.json').readAsString())
          as Map<String, dynamic>;
  markBootstrap('request-loaded');
  final baseline = request['baseline'] == true;
  final checks = <String, dynamic>{};
  final report = <String, dynamic>{'baseline': baseline, 'checks': checks};
  final runtimeErrors = <String>[];
  PlatformDispatcher.instance.onError = (error, stack) {
    runtimeErrors.add('$error\n$stack');
    return true;
  };
  FlutterError.onError = (details) => runtimeErrors.add(details.toString());
  final paths = _Paths(root);
  for (final dir in ['preferences', 'documents', 'temp', 'cache', 'data']) {
    Directory('$root/$dir').createSync(recursive: true);
  }
  PathProviderPlatform.instance = paths;
  SharedPreferencesStorePlatform.instance = SharedPreferencesWindows()
    ..pathProvider = paths;
  PathUtils.init(projectRoot: root);
  await PathUtils.ensureDirectories();
  markBootstrap('isolated-paths-ready');
  try {
    await WebviewController.initializeEnvironment(
      userDataPath: '$root/webview',
    );
  } catch (error, stackTrace) {
    await File('$root/bootstrap-error.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'stage': 'initializeWebViewEnvironment',
        'error': '$error',
        'stack': '$stackTrace',
      }),
    );
    rethrow;
  }
  markBootstrap('webview-environment-ready');
  final db = AppDatabase.forTesting(
    NativeDatabase(File('$root/data/probe.db')),
  );
  final sources = BookSourceProvider(db);
  final subscriptions = SubscriptionProvider(db);
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  // 127.0.0.2 is also loopback, but keeps the redirect host distinct from
  // the origin without relying on Windows localhost IPv6 resolution.
  final redirectServer = await HttpServer.bind(InternetAddress('127.0.0.2'), 0);
  final origin = 'http://127.0.0.1:${server.port}';
  final redirectOrigin = 'http://127.0.0.2:${redirectServer.port}';
  markBootstrap('loopback-servers-ready');
  final hits = <String, int>{};
  final requestRecords = <Map<String, dynamic>>[];
  final redirectRecords = <Map<String, dynamic>>[];
  redirectServer.listen((request) async {
    final bodyBytes = await _readBodyBytes(request);
    final body = utf8.decode(bodyBytes);
    redirectRecords.add({
      'method': request.method,
      'path': request.uri.path,
      'probeHeader': request.headers.value('x-category-probe'),
      'sourceHeader': request.headers.value('x-source-probe'),
      'authorization': request.headers.value(HttpHeaders.authorizationHeader),
      'cookie': request.headers.value(HttpHeaders.cookieHeader),
      'contentType': request.headers.value(HttpHeaders.contentTypeHeader),
      'categoryHeader': request.headers.value('x-category-probe'),
      'body': body,
      'bodyBytesHex': _hexBytes(bodyBytes),
      'bodyLength': bodyBytes.length,
    });
    request.response.headers.contentType = ContentType.html;
    request.response.write(
      '<!doctype html><meta charset="utf-8"><h1 id="requestResult">redirected</h1>',
    );
    await request.response.close();
  });
  String link(String name) =>
      'yuedu://booksource/importonline?src=$origin/$name.json';
  server.listen((req) async {
    final path = req.uri.path;
    hits[path] = (hits[path] ?? 0) + 1;
    final requestBodyBytes = await _readBodyBytes(req);
    final requestBody = utf8.decode(requestBodyBytes);
    requestRecords.add({
      'method': req.method,
      'path': path,
      'probeHeader': req.headers.value('x-category-probe'),
      'sourceHeader': req.headers.value('x-source-probe'),
      'authorization': req.headers.value(HttpHeaders.authorizationHeader),
      'cookie': req.headers.value(HttpHeaders.cookieHeader),
      'contentType': req.headers.value(HttpHeaders.contentTypeHeader),
      'body': requestBody,
      'bodyBytesHex': _hexBytes(requestBodyBytes),
      'bodyLength': requestBodyBytes.length,
    });
    req.response.headers.contentType = ContentType(
      'text',
      'html',
      charset: 'utf-8',
    );
    if (path.endsWith('.json')) {
      req.response.headers.contentType = ContentType.json;
      // Keep a request in flight long enough to exercise duplicate-event gates.
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (path == '/retry.json' && hits[path] == 1) {
        req.response.statusCode = 503;
        req.response.write('{"error":"retry test"}');
      } else {
        req.response.write(
          jsonEncode({
            'bookSourceUrl': 'https://probe.invalid$path',
            'bookSourceName': 'Native import $path',
            'bookSourceType': 0,
          }),
        );
      }
    } else if (path == '/landing') {
      req.response.write('<a id="post" href="/post">源仓库帖子</a>');
    } else if (path == '/feed') {
      req.response.write('''<article>
<a class="title" href="/article">文章详情探针</a>
<div class="content"><a id="detail" href="${link('detail')}">3.x一键导入</a></div>
</article>''');
    } else if (path == '/request-start') {
      req.response
        ..statusCode = HttpStatus.found
        ..headers.set(HttpHeaders.locationHeader, '$origin/request-hop')
        ..write('redirecting');
    } else if (path == '/request-hop') {
      req.response
        ..statusCode = HttpStatus.found
        ..headers.set(HttpHeaders.locationHeader, '$redirectOrigin/landing')
        ..write('redirecting across host');
    } else if (path == '/request-307' || path == '/request-308') {
      req.response
        ..statusCode = path == '/request-307' ? 307 : 308
        ..headers.set(HttpHeaders.locationHeader, '$redirectOrigin/landing')
        ..write('redirecting POST across host');
    } else if (path == '/cookie-start') {
      req.response
        ..statusCode = HttpStatus.found
        ..headers.set(
          HttpHeaders.locationHeader,
          '$redirectOrigin/cookie-landing',
        )
        ..write('redirecting cookie-only navigation across host');
    } else if (path == '/request-post') {
      req.response.write('<!doctype html><h1 id="requestResult">posted</h1>');
    } else {
      req.response.write('''<!doctype html><meta charset="utf-8">
<h1>源仓库按钮回归夹具</h1>
<a id="plain" href="${link('plain')}">3.x一键导入</a>
<a id="retry" href="${link('retry')}">失败后重试</a>
<a id="detail" href="${link('detail')}">文章内一键导入</a>
<button id="dynamic" onclick="dynamicImport()">动态跳转</button>
<button id="newwindow" onclick="windowImport()">新窗口链接</button>
<a id="ordinary" href="/ordinary">普通网页</a>
<script>
function dynamicImport(){setTimeout(()=>location.href='${link('dynamic')}',10)}
function windowImport(){window.open('${link('newwindow')}','_blank')}
</script>''');
    }
    await req.response.close();
  });
  final nav = GlobalKey<NavigatorState>();
  await windowManager.ensureInitialized();
  await windowManager.setTitle('Subscription import isolated probe');
  await windowManager.setSize(const Size(1000, 700));
  runApp(
    MultiProvider(
      providers: [
        Provider<AppDatabase>.value(value: db),
        ChangeNotifierProvider.value(value: sources),
        ChangeNotifierProvider.value(value: subscriptions),
      ],
      child: MaterialApp(
        navigatorKey: nav,
        home: const Scaffold(body: Text('probe')),
      ),
    ),
  );
  try {
    await _until(() => nav.currentState != null);
    unawaited(
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => ArticleListPage(
            sourceUrl: '$origin/landing',
            sourceName: '源仓库探针',
          ),
        ),
      ),
    );
    await _until(() => _widgets<Webview>().isNotEmpty);
    final controller = _widgets<Webview>().last.controller;
    Future<bool> has(String id) async =>
        await controller.executeScript('!!document.getElementById("$id")') ==
        true;
    Future<void> click(String id) =>
        controller.executeScript('document.getElementById("$id").click()');
    Future<void> post() async {
      await controller.loadUrl('$origin/post');
      await _until(() => has('plain'));
    }

    await _until(() => has('post'));
    await click('post');
    await _until(() => has('plain'));
    await click('plain');
    await _until(() => sources.allSources.isNotEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    checks['plainImported'] = sources.allSources.any(
      (s) => s.bookSourceUrl.endsWith('/plain.json'),
    );
    checks['staysOnPost'] = await has('plain');
    checks['singleRequest'] = hits['/plain.json'] == 1;
    await post();
    await click('retry');
    await _until(() => hits['/retry.json'] == 1);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await post();
    await click('retry');
    await Future<void>.delayed(const Duration(milliseconds: 750));
    checks['retryWorks'] =
        hits['/retry.json'] == 2 &&
        sources.allSources.any((s) => s.bookSourceUrl.endsWith('/retry.json'));
    if (!baseline) {
      await post();
      await click('dynamic');
      await _until(
        () => sources.allSources.any(
          (s) => s.bookSourceUrl.endsWith('/dynamic.json'),
        ),
      );
      checks['dynamicImport'] = await has('plain');
      await click('newwindow');
      await _until(
        () => sources.allSources.any(
          (s) => s.bookSourceUrl.endsWith('/newwindow.json'),
        ),
      );
      checks['newWindowImport'] = await has('plain');
      await click('ordinary');
      await _until(
        () async =>
            await controller.executeScript('location.pathname') == '/ordinary',
      );
      checks['ordinaryNavigation'] = true;

      // The request channel must reject ambiguous raw URLs before WebView2
      // normalizes them into a different authority. No network send is allowed.
      for (final invalidUrl in [
        '$origin\\@127.0.0.2:${redirectServer.port}/ambiguous',
        '$origin/invalid\u0000path',
        '$origin/invalid\npath',
      ]) {
        var rejected = false;
        try {
          await controller.loadRequest(
            url: invalidUrl,
            headers: const {'Authorization': 'Bearer must-not-send'},
          );
        } catch (_) {
          rejected = true;
        }
        checks['webviewRejectsAmbiguousUrl${checks.length}'] = rejected;
      }

      final webViewOptions = jsonEncode({
        'webView': true,
        'method': 'POST',
        'body': '{"probe":"中文"}',
        'headers': {
          'Content-Type': 'application/json',
          'X-Category-Probe': 'category-header',
          'Authorization': 'Bearer category-secret',
          'Cookie': 'category-session=initial-only',
        },
      });
      await db
          .into(db.subscriptionSources)
          .insert(
            SubscriptionSourcesCompanion.insert(
              sourceUrl: '$origin/webview-request-source',
              sourceName: const Value('分类 WebView 请求选项'),
              header: Value(
                jsonEncode({
                  'X-Source-Probe': 'source-header',
                  'Authorization': 'Bearer source-secret',
                }),
              ),
              sortUrl: Value('Custom::$origin/request-start,$webViewOptions'),
              articleListRule: const Value('article'),
            ),
          );
      unawaited(
        nav.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => ArticleListPage(
              sourceUrl: '$origin/webview-request-source',
              sourceName: '分类 WebView 请求选项',
            ),
          ),
        ),
      );
      const redirectError = 'WebView 重定向失败；带自定义请求头的跨站跳转不受支持。';
      Future<void> waitForRedirectError() => _until(
        () => _widgets<Text>().any((widget) => widget.data == redirectError),
      );
      await waitForRedirectError();
      final requestRecord = requestRecords.firstWhere(
        (record) => record['path'] == '/request-start',
      );
      final sameOriginRedirectRecord = requestRecords.firstWhere(
        (record) => record['path'] == '/request-hop',
      );
      checks['webviewPostMethod'] = requestRecord['method'] == 'POST';
      checks['webviewPostBody'] = requestRecord['body'] == '{"probe":"中文"}';
      checks['webviewPostBodyBytes'] =
          requestRecord['bodyBytesHex'] ==
          '7b2270726f6265223a22e4b8ade69687227d';
      checks['webviewPostContentType'] =
          requestRecord['contentType'] == 'application/json';
      checks['webviewCategoryHeader'] =
          requestRecord['probeHeader'] == 'category-header';
      checks['webviewCategoryOverridesSource'] =
          requestRecord['authorization'] == 'Bearer category-secret';
      checks['webviewSourceHeader'] =
          requestRecord['sourceHeader'] == 'source-header';
      checks['webviewInitialCookie'] =
          requestRecord['cookie'] == 'category-session=initial-only';
      checks['webviewSameOriginRedirectKeepsRequestHeaders'] =
          sameOriginRedirectRecord['authorization'] ==
              'Bearer category-secret' &&
          sameOriginRedirectRecord['probeHeader'] == 'category-header' &&
          sameOriginRedirectRecord['sourceHeader'] == 'source-header';
      checks['webviewCrossOrigin302Blocked'] = redirectRecords.isEmpty;
      checks['webviewPost302BecomesGetSameOrigin'] =
          sameOriginRedirectRecord['method'] == 'GET' &&
          sameOriginRedirectRecord['bodyLength'] == 0;
      report['webviewSameOriginRedirect'] = sameOriginRedirectRecord;
      report['webviewRequest'] = requestRecord;
      final retry = _widgets<ElevatedButton>().lastWhere(
        (button) => button.child is Text && (button.child as Text).data == '重试',
      );
      retry.onPressed!();
      await _until(() => hits['/request-start'] == 2);
      await waitForRedirectError();
      checks['webviewBlockedRequestCanRetry'] =
          hits['/request-start'] == 2 && redirectRecords.isEmpty;
      nav.currentState!.pop();
      await Future<void>.delayed(const Duration(milliseconds: 300));

      for (final status in [307, 308]) {
        final sourceUrl = '$origin/webview-request-$status';
        await db
            .into(db.subscriptionSources)
            .insert(
              SubscriptionSourcesCompanion.insert(
                sourceUrl: sourceUrl,
                sourceName: Value('跨域 $status'),
                sortUrl: Value(
                  'Request::$origin/request-$status,$webViewOptions',
                ),
              ),
            );
        unawaited(
          nav.currentState!.push(
            MaterialPageRoute<void>(
              builder: (_) => ArticleListPage(
                sourceUrl: sourceUrl,
                sourceName: '跨域 $status',
              ),
            ),
          ),
        );
        await waitForRedirectError();
        checks['webviewCrossOrigin${status}Blocked'] =
            hits['/request-$status'] == 1 && redirectRecords.isEmpty;
        nav.currentState!.pop();
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }

      final getOptions = jsonEncode({
        'webView': true,
        'headers': {'X-Category-Probe': 'get-header'},
      });
      await db
          .into(db.subscriptionSources)
          .insert(
            SubscriptionSourcesCompanion.insert(
              sourceUrl: '$origin/webview-get-source',
              sourceName: const Value('GET 请求选项'),
              sortUrl: Value('Request::$origin/request-post,$getOptions'),
            ),
          );
      unawaited(
        nav.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => ArticleListPage(
              sourceUrl: '$origin/webview-get-source',
              sourceName: 'GET 请求选项',
            ),
          ),
        ),
      );
      await _until(
        () => requestRecords.any((record) => record['path'] == '/request-post'),
      );
      final getRecord = requestRecords.firstWhere(
        (record) => record['path'] == '/request-post',
      );
      checks['webviewCustomGet'] =
          getRecord['method'] == 'GET' &&
          getRecord['probeHeader'] == 'get-header' &&
          getRecord['bodyLength'] == 0;
      report['webviewGetRequest'] = getRecord;
      nav.currentState!.pop();
      await Future<void>.delayed(const Duration(milliseconds: 300));

      // Cookie-only navigation uses the ordinary browser path. Observe a real
      // cross-host redirect to verify the cookie is scoped by the cookie jar.
      final cookieOptions = jsonEncode({
        'webView': true,
        'headers': {'Cookie': 'scope-only=first-host'},
      });
      await db
          .into(db.subscriptionSources)
          .insert(
            SubscriptionSourcesCompanion.insert(
              sourceUrl: '$origin/webview-cookie-source',
              sourceName: const Value('Cookie 域隔离'),
              sortUrl: Value('Cookie::$origin/cookie-start,$cookieOptions'),
            ),
          );
      unawaited(
        nav.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => ArticleListPage(
              sourceUrl: '$origin/webview-cookie-source',
              sourceName: 'Cookie 域隔离',
            ),
          ),
        ),
      );
      await _until(
        () => redirectRecords.any(
          (record) => record['path'] == '/cookie-landing',
        ),
      );
      final cookieStart = requestRecords.firstWhere(
        (record) => record['path'] == '/cookie-start',
      );
      final cookieRedirect = redirectRecords.firstWhere(
        (record) => record['path'] == '/cookie-landing',
      );
      checks['webviewCookieOnlyInitialCookie'] =
          (cookieStart['cookie'] as String? ?? '').contains(
            'scope-only=first-host',
          );
      checks['webviewCookieOnlyCrossHostRedirect'] =
          cookieRedirect['cookie'] == null &&
          cookieRedirect['authorization'] == null;
      report['webviewCookieRedirect'] = cookieRedirect;
      nav.currentState!.pop();
      await Future<void>.delayed(const Duration(milliseconds: 300));

      await db
          .into(db.subscriptionSources)
          .insert(
            SubscriptionSourcesCompanion.insert(
              sourceUrl: '$origin/feed',
              sourceName: const Value('规则文章'),
              articleListRule: const Value('article'),
              articleTitleRule: const Value('.title@text'),
              articleUrlRule: const Value('.title@href'),
              articleContentRule: const Value('.content@html'),
            ),
          );
      await subscriptions.refreshSource('$origin/feed');
      unawaited(
        nav.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) =>
                ArticleListPage(sourceUrl: '$origin/feed', sourceName: '规则文章'),
          ),
        ),
      );
      await _until(
        () =>
            _widgets<InkWell>().any((w) => w.onTap != null) &&
            subscriptions.articles.isNotEmpty,
      );
      // Locate the actual article card rather than bypassing the private route.
      VoidCallback? open;
      void find(Element e) {
        if (e.widget is Text && (e.widget as Text).data == '文章详情探针') {
          e.visitAncestorElements((a) {
            if (a.widget is InkWell && (a.widget as InkWell).onTap != null) {
              open = (a.widget as InkWell).onTap;
              return false;
            }
            return true;
          });
        }
        e.visitChildren(find);
      }

      await _until(() {
        find(WidgetsBinding.instance.rootElement!);
        return open != null;
      });
      open!();
      WebviewController? detail;
      await _until(() async {
        final views = _widgets<Webview>()
            .where((v) => v.controller != controller)
            .toList();
        if (views.isEmpty) return false;
        detail = views.last.controller;
        if (!detail!.value.isInitialized) return false;
        return await detail!.executeScript(
              '!!document.getElementById("detail")',
            ) ==
            true;
      });
      await detail!.executeScript('document.getElementById("detail").click()');
      await _until(
        () => sources.allSources.any(
          (s) => s.bookSourceUrl.endsWith('/detail.json'),
        ),
      );
      checks['articleDetailImport'] = true;
      final liveUrl = request['liveUrl'] as String?;
      if (liveUrl != null) {
        try {
          final before = sources.allSources.length;
          await detail!.loadUrl(liveUrl);
          const selector = 'a[href^="yuedu://booksource/importonline?"]';
          await _until(
            () async =>
                await detail!.executeScript(
                  '!!document.querySelector(${jsonEncode(selector)})',
                ) ==
                true,
          );
          await detail!.executeScript(
            'document.querySelector(${jsonEncode(selector)}).click()',
          );
          await _until(() => sources.allSources.length > before);
          checks['liveRepositoryImport'] = true;
          report['liveSources'] = sources.allSources
              .where(
                (s) => !s.bookSourceUrl.startsWith('https://probe.invalid'),
              )
              .map((s) => {'name': s.bookSourceName, 'url': s.bookSourceUrl})
              .toList();
        } catch (e) {
          checks['liveRepositoryImport'] = false;
          report['liveError'] = '$e';
        }
      }
    }
    report['requests'] = hits;
    report['sourceCount'] = sources.allSources.length;
    report['passed'] = checks.values.every((v) => v == true);
  } catch (e, st) {
    report['error'] = '$e';
    report['stack'] = '$st';
    report['passed'] = false;
  } finally {
    report['requests'] = hits;
    report['requestRecords'] = requestRecords;
    report['redirectRecords'] = redirectRecords;
    checks['noRuntimeErrors'] = runtimeErrors.isEmpty;
    report['runtimeErrors'] = runtimeErrors;
    if (runtimeErrors.isNotEmpty) report['passed'] = false;
    await File(
      '$root/result.json',
    ).writeAsString(const JsonEncoder.withIndent('  ').convert(report));
    await server.close(force: true);
    await redirectServer.close(force: true);
    exit(report['passed'] == true || baseline ? 0 : 1);
  }
}
