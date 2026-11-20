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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = Directory.current.absolute.path;
  if (!File('$root/.subscription-import-sandbox').existsSync()) {
    throw StateError('Isolated sandbox marker required');
  }
  final request =
      jsonDecode(await File('$root/request.json').readAsString())
          as Map<String, dynamic>;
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
  await WebviewController.initializeEnvironment(userDataPath: '$root/webview');
  final db = AppDatabase.forTesting(
    NativeDatabase(File('$root/data/probe.db')),
  );
  final sources = BookSourceProvider(db);
  final subscriptions = SubscriptionProvider(db);
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final origin = 'http://127.0.0.1:${server.port}';
  final hits = <String, int>{};
  String link(String name) =>
      'yuedu://booksource/importonline?src=$origin/$name.json';
  server.listen((req) async {
    final path = req.uri.path;
    hits[path] = (hits[path] ?? 0) + 1;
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
    checks['noRuntimeErrors'] = runtimeErrors.isEmpty;
    report['runtimeErrors'] = runtimeErrors;
    if (runtimeErrors.isNotEmpty) report['passed'] = false;
    await File(
      '$root/result.json',
    ).writeAsString(const JsonEncoder.withIndent('  ').convert(report));
    await server.close(force: true);
    exit(report['passed'] == true || baseline ? 0 : 1);
  }
}
