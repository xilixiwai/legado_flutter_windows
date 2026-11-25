import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_windows/webview_windows.dart';

import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/analyzer/source_js_library_loader.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/subscription/subscription_parser.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/providers/subscription_provider.dart';
import 'package:legado_windows/ui/subscription/article_list_page.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

void main() {
  setUp(() {
    JsRuntime.configureForTesting(enableFetchPolyfill: false);
    SourceJsLibraryLoader.shared.resetForTesting();
    SharedPreferences.setMockInitialValues({
      'subscription_builtin_source_suppressed': true,
    });
    SourceCookieStore.clearPersistence();
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
  });

  tearDown(() {
    SourceJsLibraryLoader.shared.resetForTesting();
    SourceCookieStore.clearPersistence();
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
  });

  testWidgets(
    'category page sends POST after installing its UA and first cookie',
    (tester) async {
      const body = '{"title":"中文"}';
      await _withPage(
        tester,
        firstOptions: {
          'method': 'POST',
          'body': body,
          'headers': {
            'Accept': 'application/json',
            'Content-Type': 'application/vnd.example+json',
            'Cookie': 'session=first-navigation',
          },
        },
        sourceHeaders: {
          'User-Agent': 'category-page-agent',
          'Accept': 'text/html',
          'X-Source': 'kept',
        },
        check: (fixture) async {
          await fixture.waitFor(() => fixture.native.navigations.isNotEmpty);
          final id = fixture.native.initialized.single;
          final calls = fixture.native.callsFor(id);
          final uaIndex = calls.indexWhere(
            (call) => call.method == 'setUserAgent',
          );
          final cookieIndex = calls.indexWhere(
            (call) => call.method == 'setCookies',
          );
          final requestIndex = calls.indexWhere(
            (call) => call.method == 'loadRequest',
          );
          expect(uaIndex, greaterThanOrEqualTo(0));
          expect(cookieIndex, greaterThan(uaIndex));
          expect(requestIndex, greaterThan(cookieIndex));
          expect(calls[uaIndex].arguments, 'category-page-agent');

          final cookieParams = jsonDecode(
            calls[cookieIndex].arguments as String,
          );
          final cookie = (cookieParams['cookies'] as List).single as Map;
          expect(cookie['name'], 'session');
          expect(cookie['value'], 'first-navigation');
          expect(cookie['url'], _firstUrl);

          final request = calls[requestIndex].arguments as Map;
          expect(request['url'], _firstUrl);
          expect(request['method'], 'POST');
          expect(request['body'], orderedEquals(utf8.encode(body)));
          final headers = request['headers'] as Map;
          expect(headers['Accept'], 'application/json');
          expect(headers['X-Source'], 'kept');
          expect(headers['Content-Type'], 'application/vnd.example+json');
          expect(
            headers.keys.map((key) => key.toString().toLowerCase()),
            isNot(anyOf(contains('cookie'), contains('user-agent'))),
          );
          expect(fixture.native.navigations, hasLength(1));
        },
      );
    },
  );

  testWidgets(
    'ordinary GET uses loadUrl and a native load error offers retry',
    (tester) async {
      await _withPage(
        tester,
        check: (fixture) async {
          await fixture.waitFor(() => fixture.native.navigations.isNotEmpty);
          final navigation = fixture.native.navigations.single;
          expect(navigation.call.method, 'loadUrl');
          expect(navigation.call.arguments, _firstUrl);

          await fixture.native.emit(
            navigation.id,
            'onLoadError',
            WebErrorStatus.WebErrorStatusCannotConnect.index,
          );
          await fixture.native.emit(
            navigation.id,
            'loadingStateChanged',
            LoadingState.navigationCompleted.index,
          );
          await tester.pump();
          expect(find.text('重试'), findsOneWidget);
          expect(find.byType(Webview), findsNothing);
          await tester.tap(find.text('重试'));
          await fixture.waitFor(() => fixture.native.navigations.length == 2);
          expect(fixture.native.navigations.last.call.method, 'loadUrl');
          expect(fixture.native.navigations.last.call.arguments, _firstUrl);
          expect(find.text('重试'), findsNothing);
        },
      );
    },
  );

  testWidgets('cancelled navigation does not replace the page with an error', (
    tester,
  ) async {
    await _withPage(
      tester,
      check: (fixture) async {
        await fixture.waitFor(() => fixture.native.navigations.isNotEmpty);
        final id = fixture.native.navigations.single.id;
        await fixture.native.emit(
          id,
          'onLoadError',
          WebErrorStatus.WebErrorStatusOperationCanceled.index,
        );
        await fixture.native.emit(
          id,
          'loadingStateChanged',
          LoadingState.navigationCompleted.index,
        );
        await tester.pump();
        expect(find.text('重试'), findsNothing);
        expect(find.byType(Webview), findsOneWidget);
      },
    );
  });

  testWidgets(
    'initial request uses the source library for its URL and headers',
    (tester) async {
      await _withPage(
        tester,
        jsLib: r'''
function categoryTarget(url) { return url.replace(/\/source$/, '/prepared'); }
function categoryToken(name) { return 'shared-' + name; }
''',
        firstOptions: {
          'js': 'return categoryTarget(source.sourceUrl);',
          'headers': {'X-Category': '{{categoryToken(source.sourceName)}}'},
        },
        sourceHeaders: {'X-Source': '{{categoryToken(source.sourceName)}}'},
        check: (fixture) async {
          await fixture.waitFor(() => fixture.native.navigations.isNotEmpty);
          final navigation = fixture.native.navigations.single;
          expect(navigation.call.method, 'loadRequest');
          final request = navigation.call.arguments as Map;
          expect(request['url'], 'https://example.test/prepared');
          final headers = request['headers'] as Map;
          expect(headers['X-Source'], 'shared-Native category fixture');
          expect(headers['X-Category'], 'shared-Native category fixture');
        },
      );
    },
  );

  testWidgets('a source library failure never creates or navigates a WebView', (
    tester,
  ) async {
    await _withPage(
      tester,
      jsLib: 'throw new Error("category-library-failed");',
      sourceHeaders: {'X-Source': '{{categoryToken()}}'},
      check: (fixture) async {
        await fixture.waitFor(() => find.text('重试').evaluate().isNotEmpty);
        expect(find.textContaining('category-library-failed'), findsOneWidget);
        expect(fixture.native.initialized, isEmpty);
        expect(fixture.native.navigations, isEmpty);
      },
    );
  });

  testWidgets('unsupported WebView HEAD fails before creating or navigating', (
    tester,
  ) async {
    await _withPage(
      tester,
      firstOptions: {'method': 'HEAD'},
      check: (fixture) async {
        await fixture.waitFor(() => find.text('重试').evaluate().isNotEmpty);
        expect(find.textContaining('HEAD'), findsOneWidget);
        expect(fixture.native.initialized, isEmpty);
        expect(fixture.native.navigations, isEmpty);
      },
    );
  });

  testWidgets(
    'leaving during initialization never navigates the late controller',
    (tester) async {
      await _withPage(
        tester,
        holdFirstInitialization: true,
        check: (fixture) async {
          await fixture.waitFor(() => fixture.native.initialized.isNotEmpty);
          final id = fixture.native.initialized.single;
          await tester.pumpWidget(const SizedBox.shrink());
          fixture.native.releaseInitialization();
          await fixture.waitFor(() => fixture.native.disposed.contains(id));
          expect(fixture.native.navigations, isEmpty);
          expect(tester.takeException(), isNull);
        },
      );
    },
  );

  testWidgets('changing category discards the first pending initialization', (
    tester,
  ) async {
    await _withPage(
      tester,
      holdFirstInitialization: true,
      twoCategories: true,
      check: (fixture) async {
        await fixture.waitFor(() => fixture.native.initialized.isNotEmpty);
        final oldId = fixture.native.initialized.single;
        await tester.tap(find.text('Second'));
        await fixture.waitFor(() => fixture.native.navigations.isNotEmpty);
        expect(fixture.native.navigations.single.call.arguments, _secondUrl);
        expect(fixture.native.navigations.single.id, isNot(oldId));

        fixture.native.releaseInitialization();
        await fixture.waitFor(() => fixture.native.disposed.contains(oldId));
        expect(fixture.native.navigations, hasLength(1));
        expect(tester.takeException(), isNull);
      },
    );
  });

  testWidgets(
    'initial webJs cannot execute in a document reached during its delay',
    (tester) async {
      const script = 'window.__categoryInitialScript = "first";';
      await _withPage(
        tester,
        firstOptions: {'webJs': script, 'webViewDelayTime': 1000},
        check: (fixture) async {
          await fixture.waitFor(() => fixture.native.navigations.isNotEmpty);
          final id = fixture.native.navigations.single.id;
          await fixture.native.emit(id, 'urlChanged', _firstUrl);
          await fixture.native.emit(
            id,
            'loadingStateChanged',
            LoadingState.navigationCompleted.index,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(fixture.native.executedScripts, isNot(contains(script)));

          // The controller stays the same, but the original category document
          // has gone away before its delayed initial script becomes runnable.
          await fixture.native.emit(
            id,
            'loadingStateChanged',
            LoadingState.loading.index,
          );
          await fixture.native.emit(
            id,
            'urlChanged',
            'https://other.test/next',
          );
          await fixture.native.emit(
            id,
            'loadingStateChanged',
            LoadingState.navigationCompleted.index,
          );
          await tester.pump(const Duration(seconds: 3));
          expect(fixture.native.executedScripts, isNot(contains(script)));

          // A fresh initial request without another navigation must still run
          // its script; otherwise disabling webJs entirely could pass this test.
          await tester.tap(find.byTooltip('刷新'));
          await fixture.waitFor(() => fixture.native.navigations.length == 2);
          final refreshedId = fixture.native.navigations.last.id;
          await fixture.native.emit(refreshedId, 'urlChanged', _firstUrl);
          await fixture.native.emit(
            refreshedId,
            'loadingStateChanged',
            LoadingState.navigationCompleted.index,
          );
          await tester.pump();
          await tester.pump(const Duration(seconds: 3));
          expect(
            fixture.native.executedScripts.where((value) => value == script),
            hasLength(1),
          );
        },
      );
    },
  );
}

const _sourceUrl = 'https://example.test/source';
const _firstUrl = 'https://example.test/first';
const _secondUrl = 'https://example.test/second';

Future<void> _withPage(
  WidgetTester tester, {
  Map<String, dynamic> firstOptions = const {},
  Map<String, String> sourceHeaders = const {},
  String? jsLib,
  bool holdFirstInitialization = false,
  bool twoCategories = false,
  required Future<void> Function(_PageFixture fixture) check,
}) async {
  final native = _NativeWebView(holdFirstInitialization);
  late AppDatabase database;
  late SubscriptionProvider subscriptions;
  late BookSourceProvider bookSources;
  await tester.runAsync(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    subscriptions = SubscriptionProvider(database);
    bookSources = BookSourceProvider(database);
    await subscriptions.loadSources();
    await bookSources.loadSources();
    final category =
        'First::$_firstUrl,${jsonEncode({'webView': true, ...firstOptions})}';
    await subscriptions.importFromJson(
      SubscriptionParser.parseSourceJson(
        jsonEncode({
          'sourceUrl': _sourceUrl,
          'sourceName': 'Native category fixture',
          'sortUrl': twoCategories
              ? '$category&&Second::$_secondUrl'
              : category,
          if (sourceHeaders.isNotEmpty) 'header': jsonEncode(sourceHeaders),
          'jsLib': ?jsLib,
        }),
      ),
    );
  });
  final fixture = _PageFixture(tester, native);
  try {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: database),
          ChangeNotifierProvider<SubscriptionProvider>.value(
            value: subscriptions,
          ),
          ChangeNotifierProvider<BookSourceProvider>.value(value: bookSources),
        ],
        child: const MaterialApp(
          home: ArticleListPage(
            sourceUrl: _sourceUrl,
            sourceName: 'Native category fixture',
          ),
        ),
      ),
    );
    await check(fixture);
    expect(tester.takeException(), isNull);
  } finally {
    await tester.pumpWidget(const SizedBox.shrink());
    native.releaseInitialization();
    await fixture.waitFor(
      () => native.disposed.length == native.initialized.length,
    );
    SourceCookieStore.clearPersistence();
    subscriptions.dispose();
    bookSources.dispose();
    await tester.runAsync(database.close);
    native.uninstall();
  }
}

class _PageFixture {
  final WidgetTester tester;
  final _NativeWebView native;

  const _PageFixture(this.tester, this.native);

  Future<void> waitFor(bool Function() ready) async {
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
      if (ready()) return;
    }
    fail('Subscription WebView page did not reach the expected state');
  }
}

class _NativeCall {
  final int id;
  final MethodCall call;

  const _NativeCall(this.id, this.call);
}

class _NativeWebView {
  static const _plugin = MethodChannel('io.jns.webview.win');
  final _messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final bool holdFirstInitialization;
  final _firstInitialization = Completer<void>();
  final List<int> initialized = [];
  final List<int> disposed = [];
  final List<_NativeCall> calls = [];

  _NativeWebView(this.holdFirstInitialization) {
    _messenger.setMockMethodCallHandler(_plugin, (call) async {
      if (call.method == 'dispose') {
        disposed.add(call.arguments as int);
        return null;
      }
      if (call.method != 'initialize') return null;
      final id = 901 + initialized.length;
      initialized.add(id);
      _messenger.setMockMethodCallHandler(_instance(id), (call) async {
        calls.add(_NativeCall(id, call));
        if (call.method == 'addScriptToExecuteOnDocumentCreated') {
          return 'script-${calls.length}';
        }
        if (call.method == 'getCookies') return '{"cookies":[]}';
        return null;
      });
      _messenger.setMockMethodCallHandler(_events(id), (_) async => null);
      if (holdFirstInitialization && initialized.length == 1) {
        await _firstInitialization.future;
      }
      return {'textureId': id};
    });
  }

  List<_NativeCall> get navigations => calls
      .where(
        (entry) =>
            entry.call.method == 'loadUrl' ||
            entry.call.method == 'loadRequest',
      )
      .toList();

  List<String> get executedScripts => calls
      .where((entry) => entry.call.method == 'executeScript')
      .map((entry) => entry.call.arguments as String)
      .toList();

  List<MethodCall> callsFor(int id) => calls
      .where((entry) => entry.id == id)
      .map((entry) => entry.call)
      .toList();

  Future<void> emit(int id, String type, Object value) async {
    await _messenger.handlePlatformMessage(
      _events(id).name,
      const StandardMethodCodec().encodeSuccessEnvelope({
        'type': type,
        'value': value,
      }),
      (_) {},
    );
  }

  void releaseInitialization() {
    if (!_firstInitialization.isCompleted) _firstInitialization.complete();
  }

  void uninstall() {
    _messenger.setMockMethodCallHandler(_plugin, null);
    for (final id in initialized) {
      _messenger.setMockMethodCallHandler(_instance(id), null);
      _messenger.setMockMethodCallHandler(_events(id), null);
    }
  }

  MethodChannel _instance(int id) => MethodChannel('io.jns.webview.win/$id');

  MethodChannel _events(int id) =>
      MethodChannel('io.jns.webview.win/$id/events');
}
