import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/search_book.dart';
import 'package:legado_windows/model/source_rate_limiter.dart';
import 'package:legado_windows/model/web_book.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

enum _Entry { search, explore }

void main() {
  late _Endpoint origin;
  late _Endpoint firstProxy;
  late _Endpoint secondProxy;

  setUp(() async {
    SourceCookieStore.replaceAll({});
    SourceCookieStore.clearPersistence();
    SourceLoginHeaderStore.replaceAll({});
    SourceRateLimiter.resetForTest();
    origin = await _Endpoint.start('origin');
    firstProxy = await _Endpoint.start('first-proxy');
    secondProxy = await _Endpoint.start('second-proxy');
  });

  tearDown(() async {
    await origin.close();
    await firstProxy.close();
    await secondProxy.close();
    SourceCookieStore.replaceAll({});
    SourceCookieStore.clearPersistence();
    SourceLoginHeaderStore.replaceAll({});
    SourceRateLimiter.resetForTest();
  });

  // Explicit option.proxy is a Windows extension. The assertions exercise
  // actual HTTP proxy routing through the production search/explore entry,
  // not just a parsed string or the proxy configuration helper.
  for (final entry in _Entry.values) {
    group('${entry.name} main request proxy consumers', () {
      test(
        'uses explicit option proxy and preserves POST and headers',
        () async {
          final books = await _run(
            entry,
            origin.url,
            options: {
              'proxy': secondProxy.url,
              'method': 'POST',
              'body': 'literal body 中文',
              'headers': {'Content-Type': 'text/plain', 'X-Rule': 'option'},
            },
            sourceHeaders: {'X-Source': 'source'},
          );

          expect(books.single.name, 'second-proxy');
          expect(books.single.bookUrl, '${origin.url}/book');
          expect(origin.requests, isEmpty);
          expect(firstProxy.requests, isEmpty);
          expect(secondProxy.requests, hasLength(1));
          final request = secondProxy.requests.single;
          expect(request.method, 'POST');
          expect(request.body, 'literal body 中文');
          expect(request.ruleHeader, 'option');
          expect(request.sourceHeader, 'source');
          expect(request.proxyHeader, isNull);
        },
      );

      test('source header proxy yields to URL header proxy', () async {
        final sourceOnly = await _run(
          entry,
          origin.url,
          sourceHeaders: {'proxy': firstProxy.url},
        );
        final overridden = await _run(
          entry,
          origin.url,
          sourceHeaders: {'proxy': firstProxy.url},
          options: {
            'headers': {'proxy': secondProxy.url},
          },
        );

        expect(sourceOnly.single.name, 'first-proxy');
        expect(overridden.single.name, 'second-proxy');
        expect(origin.requests, isEmpty);
        expect(firstProxy.requests, hasLength(1));
        expect(secondProxy.requests, hasLength(1));
        expect(firstProxy.requests.single.proxyHeader, isNull);
        expect(secondProxy.requests.single.proxyHeader, isNull);
      });

      test(
        'explicit option proxy wins over both proxy metadata headers',
        () async {
          final books = await _run(
            entry,
            origin.url,
            sourceHeaders: {'proxy': firstProxy.url},
            options: {
              'headers': {'proxy': firstProxy.url, 'X-Rule': 'kept'},
              'proxy': secondProxy.url,
            },
          );

          expect(books.single.name, 'second-proxy');
          expect(origin.requests, isEmpty);
          expect(firstProxy.requests, isEmpty);
          expect(secondProxy.requests, hasLength(1));
          expect(secondProxy.requests.single.ruleHeader, 'kept');
          expect(secondProxy.requests.single.proxyHeader, isNull);
        },
      );

      test('explicit direct bypasses source and URL proxy metadata', () async {
        final books = await _run(
          entry,
          origin.url,
          sourceHeaders: {'proxy': firstProxy.url},
          options: {
            'headers': {'proxy': secondProxy.url, 'X-Rule': 'direct'},
            'proxy': 'direct',
          },
        );

        expect(books.single.name, 'origin');
        expect(origin.requests, hasLength(1));
        expect(firstProxy.requests, isEmpty);
        expect(secondProxy.requests, isEmpty);
        expect(origin.requests.single.ruleHeader, 'direct');
        expect(origin.requests.single.proxyHeader, isNull);
      });

      test('transport retry retains the selected explicit proxy', () async {
        secondProxy.disconnectFirst = true;
        final books = await _run(
          entry,
          origin.url,
          options: {'proxy': secondProxy.url, 'retry': 1},
        );

        expect(books.single.name, 'second-proxy');
        expect(origin.requests, isEmpty);
        expect(firstProxy.requests, isEmpty);
        expect(secondProxy.requests, hasLength(2));
        expect(
          secondProxy.requests.every((request) => request.proxyHeader == null),
          isTrue,
        );
      });
    });
  }
}

Future<List<SearchBook>> _run(
  _Entry entry,
  String origin, {
  Map<String, dynamic> options = const {},
  Map<String, String> sourceHeaders = const {},
}) {
  final requestUrl = '$origin/list,${jsonEncode(options)}';
  final rules = jsonEncode({
    'bookList': r'$[*]',
    'name': r'$.name',
    'bookUrl': r'$.url',
  });
  final source = BookSource(
    bookSourceUrl: origin,
    bookSourceName: 'Main proxy fixture',
    header: jsonEncode(sourceHeaders),
    searchUrl: requestUrl,
    exploreUrl: requestUrl,
    ruleSearch: rules,
    ruleExplore: rules,
    concurrentRate: '1',
  );
  return switch (entry) {
    _Entry.search => WebBook.searchBook(source: source, keyword: 'fixture'),
    _Entry.explore => WebBook.exploreBooks(source: source),
  };
}

class _Endpoint {
  final HttpServer server;
  final String name;
  final List<_Probe> requests = [];
  late StreamSubscription<HttpRequest> subscription;
  bool disconnectFirst = false;

  _Endpoint(this.server, this.name);

  String get url => 'http://127.0.0.1:${server.port}';

  static Future<_Endpoint> start(String name) async {
    final endpoint = _Endpoint(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
      name,
    );
    endpoint.subscription = endpoint.server.listen(endpoint._serve);
    return endpoint;
  }

  Future<void> _serve(HttpRequest request) async {
    requests.add(
      _Probe(
        method: request.method,
        body: await utf8.decoder.bind(request).join(),
        ruleHeader: request.headers.value('X-Rule'),
        sourceHeader: request.headers.value('X-Source'),
        proxyHeader: request.headers.value('proxy'),
      ),
    );
    if (disconnectFirst && requests.length == 1) {
      final socket = await request.response.detachSocket(writeHeaders: false);
      socket.destroy();
      return;
    }
    request.response
      ..headers.contentType = ContentType.json
      ..write(
        jsonEncode([
          {'name': name, 'url': '/book'},
        ]),
      );
    await request.response.close();
  }

  Future<void> close() async {
    await server.close(force: true);
    await subscription.cancel();
  }
}

class _Probe {
  final String method;
  final String body;
  final String? ruleHeader;
  final String? sourceHeader;
  final String? proxyHeader;

  const _Probe({
    required this.method,
    required this.body,
    this.ruleHeader,
    this.sourceHeader,
    this.proxyHeader,
  });
}
