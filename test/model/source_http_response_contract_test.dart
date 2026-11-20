import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/analyze_url.dart';
import 'package:legado_windows/model/source_rate_limiter.dart';
import 'package:legado_windows/model/web_book.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';
import 'package:legado_windows/utils/source_login_script_runner.dart';

enum _Entry { analyzeBody, searchBody, exploreBody, login }

void main() {
  late HttpServer server;
  late StreamSubscription<HttpRequest> subscription;
  late String baseUrl;
  late List<_RequestProbe> requests;
  late _FixtureState state;

  setUp(() async {
    // Exercise the installed native engine. An unavailable/broken engine must
    // fail this contract suite rather than silently skip the affected rules.
    JsRuntime.configureForTesting(enableFetchPolyfill: false);
    JsRuntime.resetLibraryCacheForTesting();
    SourceRateLimiter.resetForTest();
    SourceCookieStore.replaceAll({});
    SourceCookieStore.clearPersistence();
    SourceLoginHeaderStore.replaceAll({});
    requests = [];
    state = _FixtureState();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';
    subscription = server.listen((request) async {
      await _serve(request, requests, state);
    });
  });

  tearDown(() async {
    await server.close(force: true);
    await subscription.cancel();
    SourceCookieStore.replaceAll({});
    SourceCookieStore.clearPersistence();
    SourceLoginHeaderStore.replaceAll({});
    SourceRateLimiter.resetForTest();
    JsRuntime.resetLibraryCacheForTesting();
  });

  for (final entry in _Entry.values) {
    group('Real HTTP response through ${entry.name}', () {
      test('connect follows redirects and preserves an actual 404', () async {
        final value = await _runScript(entry, baseUrl, '''
var redirected = java.connect('$baseUrl/connect-redirect', '{"X-Rule":"connect"}');
var missing = java.connect('$baseUrl/not-found');
return JSON.stringify({
  body: redirected.body(), code: redirected.code(),
  message: redirected.message(), url: String(redirected.url()),
  header: redirected.headers().get('x-FiXtUrE'),
  successful: redirected.isSuccessful(),
  validCallTime: typeof redirected.callTime() === 'number' && redirected.callTime() >= 0,
  missingBody: missing.body(), missingCode: missing.code(),
  missingSuccessful: missing.isSuccessful()
});
''');
        expect(jsonDecode(value), {
          'body': 'target-body',
          'code': 200,
          'message': 'OK',
          'url': '$baseUrl/final/entry',
          'header': 'fixture-value',
          'successful': true,
          'validCallTime': true,
          'missingBody': 'not-found-body',
          'missingCode': 404,
          'missingSuccessful': false,
        });
        expect(
          requests.where((item) => item.path == '/connect-redirect'),
          hasLength(1),
        );
        expect(
          requests
              .singleWhere((item) => item.path == '/connect-redirect')
              .ruleHeader,
          'connect',
        );
        expect(
          requests.where((item) => item.path == '/final/entry'),
          hasLength(1),
        );
      });

      test('get exposes a 302 without following its target', () async {
        final value = await _runScript(entry, baseUrl, '''
var response = java.get('$baseUrl/get-redirect', {"X-Rule":"get"});
return JSON.stringify({
  code: response.statusCode(), message: response.statusMessage(),
  location: response.header('lOcAtIoN'),
  url: String(response.url()), body: response.body()
});
''');
        expect(jsonDecode(value), {
          'code': 302,
          'message': 'Found',
          'location': '/must-not-follow',
          'url': '$baseUrl/get-redirect',
          'body': 'redirect-body',
        });
        expect(
          requests.where((item) => item.path == '/get-redirect'),
          hasLength(1),
        );
        expect(
          requests.where((item) => item.path == '/must-not-follow'),
          isEmpty,
        );
      });

      test(
        'head reaches transport and exposes headers and named cookies',
        () async {
          final value = await _runScript(entry, baseUrl, '''
var response = java.head('$baseUrl/head', {"X-Rule":"head"});
var headers = response.headers();
var headerKey = Object.keys(headers).filter(function(key) {
  return key.toLowerCase() === 'x-fixture';
})[0];
return JSON.stringify({
  code: response.statusCode(), body: response.body(),
  header: response.header('x-FiXtUrE'),
  mapHeader: headers[headerKey],
  cookie: response.cookie('SessionId'),
  wrongCaseCookie: response.cookie('sessionid'),
  mapCookie: response.cookies().SessionId
});
''');
          expect(jsonDecode(value), {
            'code': 200,
            'body': '',
            'header': 'fixture-value',
            'mapHeader': 'fixture-value',
            'cookie': 'S-1',
            'wrongCaseCookie': null,
            'mapCookie': 'S-1',
          });
          final head = requests.singleWhere((item) => item.path == '/head');
          expect(head.method, 'HEAD');
          expect(head.ruleHeader, 'head');
        },
      );

      test('token response precedes exactly one dependent POST', () async {
        final value = await _runScript(entry, baseUrl, '''
var token = java.get('$baseUrl/token', {}).body();
var posted = java.post('$baseUrl/commit', 'token=' + token,
  {"Content-Type":"application/x-www-form-urlencoded", "X-Rule":"post"});
return JSON.stringify({body:posted.body(), code:posted.statusCode()});
''');
        expect(jsonDecode(value), {'body': 'committed', 'code': 201});
        expect(requests.where((item) => item.path == '/token'), hasLength(1));
        final commits = requests
            .where((item) => item.path == '/commit')
            .toList();
        expect(commits, hasLength(1));
        expect(commits.single.method, 'POST');
        expect(commits.single.body, 'token=real-token');
        expect(commits.single.ruleHeader, 'post');
        expect(
          requests.indexWhere((item) => item.path == '/token'),
          lessThan(requests.indexWhere((item) => item.path == '/commit')),
        );
      });

      test(
        'ajax remains text while ajaxAll returns ordered responses',
        () async {
          final value = await _runScript(entry, baseUrl, '''
var text = java.ajax('$baseUrl/text');
var responses = java.ajaxAll([
  '$baseUrl/ordered/slow', '$baseUrl/not-found', '$baseUrl/ordered/fast'
]);
return JSON.stringify({
  ajaxType: typeof text, text: text,
  results: responses.map(function(response) {
    return {body:response.body(), code:response.code(), url:String(response.url())};
  })
});
''');
          expect(jsonDecode(value), {
            'ajaxType': 'string',
            'text': 'plain-text',
            'results': [
              {'body': 'first', 'code': 200, 'url': '$baseUrl/ordered/slow'},
              {
                'body': 'not-found-body',
                'code': 404,
                'url': '$baseUrl/not-found',
              },
              {'body': 'third', 'code': 200, 'url': '$baseUrl/ordered/fast'},
            ],
          });
          for (final path in [
            '/text',
            '/ordered/slow',
            '/not-found',
            '/ordered/fast',
          ]) {
            expect(requests.where((item) => item.path == path), hasLength(1));
          }
        },
      );

      test(
        'post preserves the exact requestBody when content type is omitted',
        () async {
          const rawBody = 'q=hello world&name=中文&token=a=b';
          final value = await _runScript(entry, baseUrl, '''
var response = java.post('$baseUrl/raw-post', '$rawBody', {});
return JSON.stringify({body: response.body(), code: response.statusCode()});
''');
          expect(jsonDecode(value), {'body': rawBody, 'code': 200});
          final posted = requests.singleWhere(
            (item) => item.path == '/raw-post',
          );
          expect(posted.method, 'POST');
          expect(posted.body, rawBody);
        },
      );

      test(
        'caught pending ajax cannot start a batch POST with an empty token',
        () async {
          final value = await _runScript(entry, baseUrl, '''
var token = '';
try { token = java.ajax('$baseUrl/token'); } catch (error) {}
var batch = java.ajaxAll([
  '$baseUrl/commit,' + JSON.stringify({method:'POST', body:'token=' + token}),
  '$baseUrl/text'
]);
return batch[0].body() + '|' + batch[1].body();
''');
          expect(value, 'committed|plain-text');
          expect(requests.where((item) => item.path == '/token'), hasLength(1));
          final posted = requests
              .where((item) => item.path == '/commit')
              .toList();
          expect(posted, hasLength(1));
          expect(posted.single.method, 'POST');
          expect(posted.single.body, 'token=real-token');
          expect(
            requests.indexWhere((item) => item.path == '/token'),
            lessThan(requests.indexWhere((item) => item.path == '/commit')),
          );
        },
      );
    });
  }

  test(
    'AnalyzeUrl nested ajaxAll retains the rate-one parent slot without parallel transport',
    () async {
      final value = await _runScript(_Entry.analyzeBody, baseUrl, '''
var batch = java.ajaxAll(['$baseUrl/concurrent/a', '$baseUrl/concurrent/b']);
return batch.map(function(response) { return response.body(); }).join('|');
''');
      expect(value, 'a|b');
      expect(state.activePeak, 1);
      expect(state.active, 0);
      expect(
        requests.where((item) => item.path.startsWith('/concurrent/')),
        hasLength(2),
      );
    },
  );

  test(
    'AnalyzeUrl auxiliary ajax honors URL retry after a transport failure',
    () async {
      final value = await _runScript(_Entry.analyzeBody, baseUrl, '''
return java.ajax('$baseUrl/retry,{"retry":1}');
''');
      expect(value, 'after-retry');
      expect(state.retryCount, 2);
      expect(requests.where((item) => item.path == '/retry'), hasLength(2));
    },
  );

  test(
    'positive callTimeout cancels an actual request that never receives a response',
    () async {
      final http = JsHttpRequest(
        method: 'GET',
        url: '$baseUrl/never-respond',
        responseKind: 'str',
        callTimeout: 1200,
      );
      final request = AnalyzeUrl.fromJsRequest(
        http,
        baseUrl: baseUrl,
        sourceKey: baseUrl,
        concurrentRate: '1',
      );
      final elapsed = Stopwatch()..start();
      // The server intentionally schedules no delayed callback. tearDown closes
      // the accepted connection even when this assertion or the timeout fails.
      final response = await request
          .requestJsResponse(http)
          .timeout(const Duration(seconds: 4));
      elapsed.stop();
      expect(response, isNull);
      expect(
        requests.where((item) => item.path == '/never-respond'),
        hasLength(1),
      );
      expect(elapsed.elapsedMilliseconds, lessThan(3000));
    },
  );
}

Future<String> _runScript(_Entry entry, String baseUrl, String script) async {
  final evaluation = '(function(){\n$script\n})();';
  final source = BookSource(
    bookSourceUrl: baseUrl,
    bookSourceName: 'HTTP response fixture',
    concurrentRate: '1',
  );
  switch (entry) {
    case _Entry.analyzeBody:
      final request = AnalyzeUrl(
        rawUrl: '$baseUrl/initial,${jsonEncode({'bodyJs': evaluation})}',
        sourceKey: baseUrl,
        concurrentRate: '1',
      );
      final result = await request.request().timeout(
        const Duration(seconds: 8),
      );
      expect(result, isNotNull);
      return result!;
    case _Entry.searchBody:
    case _Entry.exploreBody:
      // The body transformer feeds real list parsing, not a testing-only
      // script evaluator. Its returned book name carries the observed result.
      final listScript =
          '''
(function(){
  var value = (function(){\n$script\n})();
  return JSON.stringify([{name:String(value),url:'/fixture-book'}]);
})();
''';
      final requestUrl =
          '$baseUrl/initial,${jsonEncode({'bodyJs': listScript})}';
      final rules = jsonEncode({
        'bookList': r'$[*]',
        'name': r'$.name',
        'bookUrl': r'$.url',
      });
      final listSource = source.copyWith(
        searchUrl: requestUrl,
        exploreUrl: requestUrl,
        ruleSearch: rules,
        ruleExplore: rules,
      );
      final books =
          await (entry == _Entry.searchBody
                  ? WebBook.searchBook(source: listSource, keyword: 'fixture')
                  : WebBook.exploreBooks(source: listSource))
              .timeout(const Duration(seconds: 8));
      expect(books, hasLength(1));
      return books.single.name;
    case _Entry.login:
      final result = await SourceLoginScriptRunner.runForTest(
        source: source,
        script: evaluation,
        currentUrl: '$baseUrl/login',
        loginInfo: const {},
      ).timeout(const Duration(seconds: 8));
      expect(result.value, isNotNull);
      return result.value!;
  }
}

Future<void> _serve(
  HttpRequest request,
  List<_RequestProbe> requests,
  _FixtureState state,
) async {
  final body = await utf8.decoder.bind(request).join();
  requests.add(
    _RequestProbe(
      method: request.method,
      path: request.uri.path,
      body: body,
      ruleHeader: request.headers.value('X-Rule'),
    ),
  );
  request.response.headers.contentType = ContentType.text;
  switch (request.uri.path) {
    case '/initial':
      request.response.headers.contentType = ContentType.json;
      request.response.write('[]');
    case '/connect-redirect':
      request.response
        ..statusCode = HttpStatus.found
        ..headers.set(HttpHeaders.locationHeader, '/final/entry')
        ..write('intermediate-body');
    case '/final/entry':
      request.response.headers.set('X-Fixture', 'fixture-value');
      request.response.write('target-body');
    case '/get-redirect':
      request.response
        ..statusCode = HttpStatus.found
        ..headers.set(HttpHeaders.locationHeader, '/must-not-follow')
        ..write('redirect-body');
    case '/must-not-follow':
      request.response.write('incorrectly-followed');
    case '/not-found':
      request.response
        ..statusCode = HttpStatus.notFound
        ..write('not-found-body');
    case '/head':
      request.response.headers.set('X-Fixture', 'fixture-value');
      request.response.cookies.add(Cookie('SessionId', 'S-1')..path = '/');
    case '/token':
      request.response.write('real-token');
    case '/commit':
      request.response
        ..statusCode = HttpStatus.created
        ..write('committed');
    case '/raw-post':
      request.response.write(body);
    case '/text':
      request.response.write('plain-text');
    case '/ordered/slow':
      await Future<void>.delayed(const Duration(milliseconds: 35));
      request.response.write('first');
    case '/ordered/fast':
      request.response.write('third');
    case '/concurrent/a':
    case '/concurrent/b':
      state.active++;
      if (state.active > state.activePeak) state.activePeak = state.active;
      try {
        await Future<void>.delayed(const Duration(milliseconds: 800));
        request.response.write(request.uri.path.endsWith('/a') ? 'a' : 'b');
        await request.response.close();
      } finally {
        state.active--;
      }
      return;
    case '/retry':
      state.retryCount++;
      if (state.retryCount == 1) {
        final socket = await request.response.detachSocket(writeHeaders: false);
        socket.destroy();
        return;
      }
      request.response.write('after-retry');
    case '/never-respond':
      return;
    default:
      request.response.statusCode = HttpStatus.notFound;
  }
  await request.response.close();
}

class _FixtureState {
  int active = 0;
  int activePeak = 0;
  int retryCount = 0;
}

class _RequestProbe {
  final String method;
  final String path;
  final String body;
  final String? ruleHeader;

  const _RequestProbe({
    required this.method,
    required this.path,
    required this.body,
    this.ruleHeader,
  });
}
