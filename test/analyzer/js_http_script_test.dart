import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_http_response.dart';
import 'package:legado_windows/analyzer/js_http_script.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/analyzer/source_js_binding.dart';

void main() {
  setUp(() {
    JsRuntime.configureForTesting(enableFetchPolyfill: false);
    JsRuntime.resetLibraryCacheForTesting();
  });
  tearDown(JsRuntime.resetLibraryCacheForTesting);

  for (final topLevelReturn in [false, true]) {
    test(
      'prelude callbacks see local script functions with return=$topLevelReturn',
      () async {
        Future<String?> run() => JsHttpScript.run(
          globals: {'source': <String, dynamic>{}},
          prelude: '''
          (function() {
            source.login = function() { return login(); };
          })();
        ''',
          script:
              '''
          function login() { return java.ajax('/token'); }
          ${topLevelReturn ? 'return ' : ''}source.login();
        ''',
          fetch: (request) async => _response(request, 'login-token'),
        );
        expect(await run(), 'login-token');
        expect(
          await SourceJsBinding.run(_library('login-source'), run),
          'login-token',
        );
      },
    );
  }

  test(
    'caught miss cannot enqueue a dependent POST in a later batch',
    () async {
      final fetched = <JsHttpRequest>[];
      final value = await JsHttpScript.run(
        script: '''
        var token = '';
        try { token = java.ajax('/token'); } catch (error) {}
        var responses = java.ajaxAll(['/commit,' + JSON.stringify({
          method: 'POST', body: 'token=' + token
        })]);
        return responses[0].body();
      ''',
        fetch: (request) async {
          fetched.add(request);
          await Future<void>.delayed(Duration.zero);
          if (request.url == '/token') {
            return _response(request, 'real-token');
          }
          expect(request.url, startsWith('/commit,'));
          final option = jsonDecode(request.url.substring('/commit,'.length));
          expect(option, {'method': 'POST', 'body': 'token=real-token'});
          return _response(request, 'committed');
        },
      );

      expect(value, 'committed');
      expect(fetched, hasLength(2));
      expect(fetched.first.url, '/token');
      expect(fetched.where((request) => request.url == '/token'), hasLength(1));
      expect(
        fetched.where((request) => request.url.startsWith('/commit,')),
        hasLength(1),
      );
    },
  );

  test('one batch caps fan out at four and keeps input order', () async {
    final urls = [for (var i = 1; i <= 6; i++) '/item/$i'];
    final gates = {for (final url in urls) url: Completer<void>()};
    final started = {for (final url in urls) url: Completer<void>()};
    final completed = {for (final url in urls) url: Completer<void>()};
    final completionOrder = <String>[];
    var active = 0;
    var peak = 0;

    final operation = JsHttpScript.run(
      script:
          '''
        var responses = java.ajaxAll(${jsonEncode(urls)});
        return JSON.stringify(responses.map(function(response) {
          return response.body();
        }));
      ''',
      fetch: (request) async {
        active++;
        if (active > peak) peak = active;
        started[request.url]!.complete();
        await gates[request.url]!.future;
        active--;
        completionOrder.add(request.url);
        completed[request.url]!.complete();
        return _response(request, request.url);
      },
    );

    await started['/item/4']!.future.timeout(const Duration(seconds: 5));
    expect(peak, 4);
    expect(started['/item/5']!.isCompleted, isFalse);
    for (final url in [
      '/item/4',
      '/item/5',
      '/item/6',
      '/item/3',
      '/item/2',
      '/item/1',
    ]) {
      await started[url]!.future.timeout(const Duration(seconds: 5));
      gates[url]!.complete();
      await completed[url]!.future;
    }

    expect(jsonDecode((await operation)!), urls);
    expect(peak, 4);
    expect(active, 0);
    expect(completionOrder, [
      '/item/4',
      '/item/5',
      '/item/6',
      '/item/3',
      '/item/2',
      '/item/1',
    ]);
  });

  test('a caller can constrain batch concurrency to one', () async {
    var active = 0;
    var peak = 0;
    final fetched = <String>[];
    final value = await JsHttpScript.run(
      script: '''
        return JSON.stringify(java.ajaxAll(['/one','/two','/three'])
          .map(function(response) { return response.body(); }));
      ''',
      maxConcurrency: 1,
      fetch: (request) async {
        active++;
        if (active > peak) peak = active;
        fetched.add(request.url);
        await Future<void>.delayed(Duration.zero);
        active--;
        return _response(request, request.url);
      },
    );

    expect(jsonDecode(value!), ['/one', '/two', '/three']);
    expect(fetched, ['/one', '/two', '/three']);
    expect(peak, 1);
    expect(active, 0);
  });

  test(
    'a failed fetch is catchable and cached without a fabricated 200',
    () async {
      var count = 0;
      final value = await JsHttpScript.run(
        script: '''
        var first;
        var second;
        try { first = java.connect('/offline').code(); }
        catch (error) { first = 'failed'; }
        try { second = java.connect('/offline').code(); }
        catch (error) { second = 'failed'; }
        return first + ':' + second;
      ''',
        fetch: (_) async {
          count++;
          await Future<void>.delayed(Duration.zero);
          return null;
        },
      );

      expect(value, 'failed:failed');
      expect(count, 1);
    },
  );

  test('dependent request chains stop at the six fetch round budget', () async {
    final fetched = <String>[];
    final value = await JsHttpScript.run(
      script: '''
        var url = '/step/0';
        for (var step = 0; step < 8; step++) { url = java.ajax(url); }
        return url;
      ''',
      fetch: (request) async {
        fetched.add(request.url);
        final step = int.parse(request.url.split('/').last);
        return _response(request, '/step/${step + 1}');
      },
    );

    expect(value, isNull);
    expect(fetched, [for (var step = 0; step < 6; step++) '/step/$step']);
  });

  test(
    'library HTTP helpers reuse their realm without cross source bindings',
    () async {
      final libraryA = _library('A');
      final libraryB = _library('B');
      final fetches = <String>[];

      Future<String?> run(
        PreparedJsLibrary library,
        String id, {
        bool optional = false,
      }) => SourceJsBinding.run(
        library,
        () => JsHttpScript.run(
          script: 'return JSON.stringify(readResponse());',
          globals: {
            'source': {'id': id},
            if (optional) 'optional': 'present-for-first-call',
          },
          fetch: (request) async {
            fetches.add(request.url);
            await Future<void>.delayed(Duration.zero);
            return _response(request, '$id-body');
          },
        ),
      );

      expect(jsonDecode((await run(libraryA, 'A1', optional: true))!), [
        'A',
        1,
        'A1',
        'string',
        'A1-body',
        200,
      ]);
      expect(SourceJsBinding.current, isNull);
      expect(jsonDecode((await run(libraryB, 'B1'))!), [
        'B',
        1,
        'B1',
        'undefined',
        'B1-body',
        200,
      ]);
      expect(jsonDecode((await run(libraryA, 'A2'))!), [
        'A',
        1,
        'A2',
        'undefined',
        'A2-body',
        200,
      ]);
      expect(fetches, ['/A/A1', '/B/B1', '/A/A2']);
      expect(SourceJsBinding.current, isNull);
      expect(JsRuntime.libraryCacheDiagnostics['active'], 0);
    },
  );
}

JsHttpResponse _response(JsHttpRequest request, String body) => JsHttpResponse(
  body: body,
  url: 'https://fixture.example${request.url}',
  statusCode: 200,
  statusMessage: 'OK',
);

PreparedJsLibrary _library(String source) {
  final script =
      '''
    var librarySource = ${jsonEncode(source)};
    var initializations = (globalThis.initializations || 0) + 1;
    function readResponse() {
      var response = java.connect('/' + librarySource + '/' + source.id);
      return [librarySource, initializations, source.id, typeof optional,
        response.body(), response.code()];
    }
  ''';
  return PreparedJsLibrary(
    sourceKey: source,
    libraryText: script,
    cacheKey: source,
    generation: 0,
    scripts: [script],
    resolvedBodyHashes: [script],
  );
}
