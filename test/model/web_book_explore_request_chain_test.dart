import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/web_book.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';

import '../fixtures/gb18030_fixture.dart';

void main() {
  group('WebBook explore request chain', () {
    late HttpServer server;
    late Uri baseUri;
    late List<_RequestProbe> requests;

    setUp(() async {
      SourceCookieStore.replaceAll({});
      SourceCookieStore.clearPersistence();
      requests = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUri = Uri.parse('http://${server.address.host}:${server.port}');
      unawaited(_serve(server, requests));
    });

    tearDown(() async {
      SourceCookieStore.replaceAll({});
      SourceCookieStore.clearPersistence();
      await server.close(force: true);
    });

    test('keeps normal GET page replacement working', () async {
      final source = _source(
        baseUri,
        exploreUrl: '$baseUri/discover-get?page={{page}}',
      );

      final books = await WebBook.exploreBooks(source: source, page: 2);

      expect(books, hasLength(1));
      expect(books.single.name, 'GET page 2');
      expect(books.single.bookUrl, '$baseUri/book/get-2');
      expect(requests, hasLength(1));
      expect(requests.single.method, 'GET');
      expect(requests.single.pageQuery, '2');
    });

    test(
      'decodes a GB18030 four-byte character in an explore response',
      () async {
        final source = _source(
          baseUri,
          exploreUrl: '$baseUri/discover-gb18030',
        );

        final books = await WebBook.exploreBooks(source: source);

        expect(books, hasLength(1));
        expect(books.single.name, 'ASCII前𠀀後tail');
        expect(books.single.bookUrl, '$baseUri/book/gb18030');
        expect(requests, hasLength(1));
        expect(requests.single.method, 'GET');
      },
    );

    test(
      'preserves POST body, option headers, content type, and cookies across pages',
      () async {
        final options = jsonEncode({
          'method': 'POST',
          'headers': {'X-Page': '{{page}}', 'X-Priority': 'url-option'},
          'body': {'page': '{{page}}'},
        });
        final source = _source(
          baseUri,
          exploreUrl: '$baseUri/discover-post,$options',
          enabledCookieJar: true,
          header: jsonEncode({
            'X-Source': 'source-header',
            'X-Priority': 'source-header',
          }),
        );

        final firstPage = await WebBook.exploreBooks(source: source, page: 1);
        final secondPage = await WebBook.exploreBooks(source: source, page: 2);

        expect(firstPage.single.name, 'POST page 1');
        expect(secondPage.single.name, 'POST page 2');
        expect(requests, hasLength(2));

        final firstRequest = requests.first;
        expect(firstRequest.method, 'POST');
        expect(firstRequest.body, '{"page":"1"}');
        expect(firstRequest.contentType, startsWith('application/json'));
        expect(firstRequest.sourceHeader, 'source-header');
        expect(firstRequest.pageHeader, '1');
        expect(firstRequest.priorityHeader, 'url-option');

        final secondRequest = requests.last;
        expect(secondRequest.body, '{"page":"2"}');
        expect(secondRequest.pageHeader, '2');
        expect(secondRequest.cookie, contains('session=ready'));
      },
    );
  });
}

BookSource _source(
  Uri baseUri, {
  required String exploreUrl,
  bool enabledCookieJar = false,
  String? header,
}) {
  return BookSource(
    bookSourceUrl: '$baseUri/',
    bookSourceName: 'Local explore source',
    enabledCookieJar: enabledCookieJar,
    header: header,
    exploreUrl: exploreUrl,
    ruleExplore: jsonEncode({
      'bookList': r'$[*]',
      'name': r'$.name',
      'bookUrl': r'$.url',
    }),
  );
}

Future<void> _serve(HttpServer server, List<_RequestProbe> requests) async {
  await for (final request in server) {
    final body = await utf8.decoder.bind(request).join();
    requests.add(
      _RequestProbe(
        method: request.method,
        pageQuery: request.uri.queryParameters['page'],
        body: body,
        contentType: request.headers.value(HttpHeaders.contentTypeHeader) ?? '',
        cookie: request.headers.value(HttpHeaders.cookieHeader) ?? '',
        sourceHeader: request.headers.value('X-Source'),
        pageHeader: request.headers.value('X-Page'),
        priorityHeader: request.headers.value('X-Priority'),
      ),
    );

    request.response.headers.contentType = ContentType.json;
    switch (request.uri.path) {
      case '/discover-get':
        final page = request.uri.queryParameters['page'] ?? '';
        request.response.write(
          jsonEncode([
            {'name': 'GET page $page', 'url': '/book/get-$page'},
          ]),
        );
        break;
      case '/discover-gb18030':
        request.response.headers.set(
          HttpHeaders.contentTypeHeader,
          'application/json; charset=gb18030',
        );
        request.response.add(
          gb18030FixtureBytes(
            jsonEncode([
              {'name': 'ASCII前𠀀後tail', 'url': '/book/gb18030'},
            ]),
          ),
        );
        break;
      case '/discover-post':
        final decoded = jsonDecode(body) as Map<String, dynamic>;
        final page = decoded['page']?.toString() ?? '';
        if (page == '1') {
          request.response.cookies.add(Cookie('session', 'ready')..path = '/');
        }
        if (page == '2' &&
            !(request.headers.value(HttpHeaders.cookieHeader) ?? '').contains(
              'session=ready',
            )) {
          request.response.statusCode = HttpStatus.unauthorized;
          request.response.write('[]');
          break;
        }
        request.response.write(
          jsonEncode([
            {'name': 'POST page $page', 'url': '/book/post-$page'},
          ]),
        );
        break;
      default:
        request.response.statusCode = HttpStatus.notFound;
        request.response.write('[]');
    }

    await request.response.close();
  }
}

class _RequestProbe {
  final String method;
  final String? pageQuery;
  final String body;
  final String contentType;
  final String cookie;
  final String? sourceHeader;
  final String? pageHeader;
  final String? priorityHeader;

  const _RequestProbe({
    required this.method,
    required this.pageQuery,
    required this.body,
    required this.contentType,
    required this.cookie,
    required this.sourceHeader,
    required this.pageHeader,
    required this.priorityHeader,
  });
}
