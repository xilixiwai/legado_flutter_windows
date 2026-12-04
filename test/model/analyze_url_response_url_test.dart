import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/analyze_url.dart';
import 'package:legado_windows/model/dio_helper.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';

import '../fixtures/gb18030_fixture.dart';

void main() {
  late HttpServer server;
  late Future<void> serving;
  late String baseUrl;
  late List<String> requests;

  setUp(() async {
    SourceCookieStore.clearPersistence();
    SourceCookieStore.replaceAll({});
    requests = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';
    serving = _serve(server, requests);
  });

  tearDown(() async {
    await server.close(force: true);
    await serving;
    SourceCookieStore.replaceAll({});
  });

  test(
    'redirect records the final address without changing request identity',
    () async {
      final originalUrl = '$baseUrl/start';
      final request = AnalyzeUrl(rawUrl: originalUrl);

      expect(request.responseUrl, originalUrl);
      expect(await request.request(), 'ready');
      expect(request.responseUrl, '$baseUrl/moved/page.html?from=redirect');
      expect(request.url, originalUrl);
      expect(request.rawUrl, originalUrl);
      expect(requests, ['/start', '/moved/page.html?from=redirect']);
    },
  );

  test(
    'decodes GB18030 response bytes through the normal HTTP request',
    () async {
      final request = AnalyzeUrl(rawUrl: '$baseUrl/gb18030');

      expect(await request.request(), 'ASCII前𠀀後tail');
      expect(request.responseUrl, '$baseUrl/gb18030');
      expect(requests, ['/gb18030']);
    },
  );

  test(
    'reused request clears a previous final address on failure or non-HTTP',
    () async {
      final request = AnalyzeUrl(rawUrl: '$baseUrl/start');
      expect(await request.request(), 'ready');
      expect(request.responseUrl, '$baseUrl/moved/page.html?from=redirect');

      request.url = '$baseUrl/drop';
      expect(await request.request(), isNull);
      expect(request.responseUrl, '$baseUrl/drop');

      request.url = '$baseUrl/start';
      expect(await request.request(), 'ready');
      expect(request.responseUrl, '$baseUrl/moved/page.html?from=redirect');

      final beforeNonHttp = List<String>.of(requests);
      request.url = 'file:///fixture.epub';
      expect(await request.request(), isNull);
      expect(request.responseUrl, 'file:///fixture.epub');
      expect(requests, beforeNonHttp);
    },
  );

  test('binary early return still records the final response address', () async {
    final originalUrl = '$baseUrl/binary-start';
    final request = AnalyzeUrl(
      rawUrl:
          '$originalUrl,${jsonEncode({'type': 'binary', 'bodyJs': 'throw new Error("binary bodyJs must not run")'})}',
    );

    expect(await request.request(), '00ff8041');
    expect(request.responseUrl, '$baseUrl/moved/bytes?from=redirect');
    expect(request.url, originalUrl);
    expect(requests, ['/binary-start', '/moved/bytes?from=redirect']);
  });

  test(
    'requestResponse uses the same final-address and reset contract',
    () async {
      final originalUrl = '$baseUrl/start';
      final request = AnalyzeUrl(rawUrl: originalUrl);

      final response = await request.requestResponse();
      expect(response, isNotNull);
      expect(response!.data, 'ready');
      expect(
        DioHelper.responseUri(response).toString(),
        '$baseUrl/moved/page.html?from=redirect',
      );
      expect(request.responseUrl, DioHelper.responseUri(response).toString());
      expect(request.url, originalUrl);
      expect(request.rawUrl, originalUrl);

      request.url = 'file:///fixture.epub';
      final beforeNonHttp = List<String>.of(requests);
      expect(await request.requestResponse(), isNull);
      expect(request.responseUrl, 'file:///fixture.epub');
      expect(requests, beforeNonHttp);

      request.url = originalUrl;
      expect(await request.requestResponse(), isNotNull);
      expect(request.responseUrl, '$baseUrl/moved/page.html?from=redirect');

      request.url = '$baseUrl/drop';
      expect(await request.requestResponse(), isNull);
      expect(request.responseUrl, '$baseUrl/drop');
    },
  );

  test(
    'a redirected response stores its cookie under the final absolute host',
    () async {
      final request = AnalyzeUrl(rawUrl: '$baseUrl/cookie-start');
      final finalUrl = '$baseUrl/moved/cookie?scope=final';

      expect(SourceCookieStore.cookieForUrl(finalUrl), isNull);
      expect(await request.request(), 'cookie-ready');
      expect(request.responseUrl, finalUrl);
      expect(SourceCookieStore.cookieForUrl(finalUrl), 'session=redirected');
      expect(requests, ['/cookie-start', '/moved/cookie?scope=final']);
    },
  );
}

Future<void> _serve(HttpServer server, List<String> requests) async {
  await for (final request in server) {
    await request.drain<void>();
    requests.add(request.uri.toString());
    request.response.persistentConnection = false;
    switch (request.uri.path) {
      case '/start':
        request.response
          ..statusCode = HttpStatus.movedTemporarily
          ..headers.set(
            HttpHeaders.locationHeader,
            '/moved/page.html?from=redirect',
          );
      case '/binary-start':
        request.response
          ..statusCode = HttpStatus.movedTemporarily
          ..headers.set(
            HttpHeaders.locationHeader,
            '/moved/bytes?from=redirect',
          );
      case '/cookie-start':
        request.response
          ..statusCode = HttpStatus.movedTemporarily
          ..headers.set(HttpHeaders.locationHeader, 'moved/cookie?scope=final');
      case '/moved/page.html':
        request.response
          ..headers.contentType = ContentType.text
          ..write('ready');
      case '/moved/bytes':
        request.response
          ..headers.contentType = ContentType.binary
          ..add([0, 255, 128, 65]);
      case '/moved/cookie':
        request.response
          ..headers.contentType = ContentType.text
          ..cookies.add(Cookie('session', 'redirected')..path = '/')
          ..write('cookie-ready');
      case '/gb18030':
        request.response.headers.set(
          HttpHeaders.contentTypeHeader,
          'text/plain; charset=gb18030',
        );
        request.response.add(gb18030FixtureBytes('ASCII前𠀀後tail'));
      case '/drop':
        final socket = await request.response.detachSocket(writeHeaders: false);
        socket.destroy();
        continue;
      default:
        request.response.statusCode = HttpStatus.notFound;
    }
    await request.response.close();
  }
}
