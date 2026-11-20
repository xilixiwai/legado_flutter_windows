import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_http_response.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';

void main() {
  late JsRuntime runtime;
  late List<JsHttpRequest> requests;

  setUp(() {
    JsRuntime.configureForTesting(enableFetchPolyfill: false);
    runtime = JsRuntime.acquire();
    requests = [];
  });
  tearDown(() => JsRuntime.release(runtime));

  dynamic evaluate(
    String expression,
    JsHttpResponse? Function(JsHttpRequest) handler,
  ) => jsonDecode(
    runtime
        .evaluateWithContext(
          'JSON.stringify((function() { $expression })())',
          onHttpResponse: (request) {
            requests.add(request);
            return handler(request);
          },
        )
        .toString(),
  );

  // These expectations use the pinned JsExtensions / StrResponse signatures.
  // The actual QuickJS facade executes here; no network or GUI is simulated.
  test('HTTP request messages preserve HEAD and response contract options', () {
    final request = JsHttpRequest.fromMessage(
      jsonEncode({
        'method': 'HEAD',
        'url': 'https://fixture.example/head',
        'headers': {'X-Rule': 'reader'},
        'responseKind': 'jsoup',
        'followRedirects': false,
        'callTimeout': 1250,
        'batch': true,
      }),
    );
    expect(request.method, 'HEAD');
    expect(request.url, 'https://fixture.example/head');
    expect(request.headers, {'X-Rule': 'reader'});
    expect(request.responseKind, 'jsoup');
    expect(request.followRedirects, isFalse);
    expect(request.callTimeout, 1250);
    expect(request.batch, isTrue);
  });

  test('connect exposes actual StrResponse body URL status and types', () {
    final value = evaluate('''
      var response = java.connect('/start', '{"X-Rule":"connect"}', 1250);
      return [response.body(), response.url(), response.code(),
        response.message(), response.isSuccessful(),
        typeof response.code(), typeof response.isSuccessful(),
        response.callTime(), typeof response.callTime()];
    ''', (_) => _response(statusCode: 201, statusMessage: 'Created'));

    expect(value, [
      '正文 😀',
      'https://fixture.example/final/chapter',
      201,
      'Created',
      true,
      'number',
      'boolean',
      37,
      'number',
    ]);
    expect(requests, hasLength(1));
    final request = requests.single;
    expect(request.method, 'GET');
    expect(request.url, '/start');
    expect(request.headers, {'X-Rule': 'connect'});
    expect(request.responseKind, 'str');
    expect(request.followRedirects, isTrue);
    expect(request.callTimeout, 1250);
  });

  test('connect headers read actual values with case insensitive names', () {
    final value = evaluate('''
      var response = java.connect('/headers');
      return [response.headers().get('x-trace'),
        response.headers().get('CONTENT-TYPE'),
        response.headers().get('Missing')];
    ''', (_) => _response());

    expect(value, ['trace-1', 'text/html; charset=utf-8', null]);
  });

  test(
    'connect preserves error status instead of producing a successful 200',
    () {
      final value = evaluate(
        '''
      var response = java.connect('/denied');
      return [response.code(), response.message(), response.isSuccessful(),
        response.body()];
    ''',
        (_) => _response(
          statusCode: 403,
          statusMessage: 'Forbidden',
          body: '访问受限',
        ),
      );

      expect(value, [403, 'Forbidden', false, '访问受限']);
    },
  );

  test('get exposes Jsoup response and requests no automatic redirect', () {
    final value = evaluate(
      '''
      var response = java.get('/old', {'X-Rule':'get'}, 700);
      return [response.statusCode(), response.statusMessage(),
        response.header('LOCATION'), String(response.url()), response.body(),
        typeof response.statusCode()];
    ''',
      (_) => _response(
        statusCode: 302,
        statusMessage: 'Found',
        body: 'moved',
        url: 'https://fixture.example/old',
        headers: {
          'Location': ['/new'],
        },
      ),
    );

    expect(value, [
      302,
      'Found',
      '/new',
      'https://fixture.example/old',
      'moved',
      'number',
    ]);
    expect(requests.single.method, 'GET');
    expect(requests.single.headers, {'X-Rule': 'get'});
    expect(requests.single.responseKind, 'jsoup');
    expect(requests.single.followRedirects, isFalse);
    expect(requests.single.callTimeout, 700);
  });

  test('post keeps body headers and timeout while returning a response', () {
    final value = evaluate('''
      var response = java.post('/commit', 'token=a%2Fb&name=中文',
        {'X-Rule':'post'}, 1700);
      return [response.statusCode(), response.body()];
    ''', (_) => _response(statusCode: 202, body: 'accepted'));

    expect(value, [202, 'accepted']);
    expect(requests, hasLength(1));
    final request = requests.single;
    expect(request.method, 'POST');
    expect(request.body, 'token=a%2Fb&name=中文');
    expect(request.headers, {'X-Rule': 'post'});
    expect(request.responseKind, 'jsoup');
    expect(request.followRedirects, isFalse);
    expect(request.callTimeout, 1700);
  });

  test('head remains HEAD and exposes headers with no body', () {
    final value = evaluate(
      '''
      var response = java.head('/head', {'X-Rule':'head'}, 900);
      return [response.statusCode(), response.header('content-length'),
        response.body()];
    ''',
      (_) => _response(
        statusCode: 204,
        body: '',
        headers: {
          'Content-Length': ['4096'],
        },
      ),
    );

    expect(value, [204, '4096', '']);
    expect(requests.single.method, 'HEAD');
    expect(requests.single.responseKind, 'jsoup');
    expect(requests.single.followRedirects, isFalse);
    expect(requests.single.callTimeout, 900);
  });

  test('ajax stays a primitive body string when snapshots are available', () {
    final value = evaluate('''
      var response = java.ajax('/plain', 500);
      return [response, typeof response];
    ''', (_) => _response(body: 'plain-body'));

    expect(value, ['plain-body', 'string']);
    expect(requests.single.responseKind, 'text');
    expect(requests.single.followRedirects, isTrue);
    expect(requests.single.callTimeout, 500);
  });

  test('ajaxAll returns ordered StrResponse objects instead of strings', () {
    final value = evaluate(
      '''
      var responses = java.ajaxAll(['/second', '/first']);
      return responses.map(function(response) {
        return [response.body(), response.code(), response.url()];
      });
    ''',
      (request) => _response(
        body: request.url,
        url: 'https://fixture.example${request.url}',
        statusCode: request.url == '/second' ? 201 : 202,
      ),
    );

    expect(value, [
      ['/second', 201, 'https://fixture.example/second'],
      ['/first', 202, 'https://fixture.example/first'],
    ]);
    expect(requests.map((request) => request.url), ['/second', '/first']);
    expect(requests.every((request) => request.responseKind == 'str'), isTrue);
    expect(requests.every((request) => request.batch), isTrue);
  });

  test('response data does not leak into the next runtime invocation', () {
    expect(
      evaluate(
        'return java.connect("/first").body();',
        (_) => _response(body: 'first-private-body'),
      ),
      'first-private-body',
    );
    expect(
      evaluate(
        '''
        var response = java.connect('/second');
        return [response.body(), response.code(), response.headers().get('x-trace')];
      ''',
        (_) =>
            _response(body: 'second-body', statusCode: 202, headers: const {}),
      ),
      ['second-body', 202, null],
    );
  });

  test(
    'connect ignores malformed header JSON instead of aborting the call',
    () {
      final value = evaluate('''
      return java.connect('/invalid-headers', 'not-json').body();
    ''', (_) => _response(body: 'headers-ignored'));

      expect(value, 'headers-ignored');
      expect(requests, hasLength(1));
      expect(requests.single.url, '/invalid-headers');
      expect(requests.single.headers, anyOf(isNull, isEmpty));
    },
  );

  test('Jsoup HTTP errors are catchable rather than successful responses', () {
    final value = evaluate('''
      try {
        java.get('/forbidden', {});
        return ['unexpected-success'];
      } catch (error) {
        return ['caught', String(error).indexOf('403') >= 0];
      }
    ''', (_) => _response(statusCode: 403, statusMessage: 'Forbidden'));

    expect(value, ['caught', true]);
    expect(requests, hasLength(1));
  });

  test('catching a miss cannot start an unrelated dependent ajaxAll batch', () {
    final value = evaluate('''
      var token = '';
      try { token = java.ajax('/token'); } catch (error) {}
      try {
        java.ajaxAll(['/commit,' + JSON.stringify({
          method: 'POST', body: 'token=' + token
        })]);
      } catch (error) {}
      return 'waiting';
    ''', (_) => null);

    expect(value, 'waiting');
    expect(requests.map((request) => request.url), ['/token']);
  });
}

JsHttpResponse _response({
  String body = '正文 😀',
  String url = 'https://fixture.example/final/chapter',
  int statusCode = 200,
  String statusMessage = 'OK',
  Map<String, List<String>> headers = const {
    'X-Trace': ['trace-1'],
    'Content-Type': ['text/html; charset=utf-8'],
  },
}) => JsHttpResponse(
  body: body,
  url: url,
  statusCode: statusCode,
  statusMessage: statusMessage,
  headers: headers,
  callTime: 37,
);
