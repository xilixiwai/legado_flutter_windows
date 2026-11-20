import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/analyze_url.dart';
import 'package:legado_windows/model/book_info.dart';
import 'package:legado_windows/utils/legado_url_parser.dart';

void main() {
  late HttpServer server;
  late String baseUrl;
  late List<Map<String, String>> requests;

  setUp(() async {
    requests = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';
    unawaited(() async {
      await for (final request in server) {
        final body = await utf8.decoder.bind(request).join();
        requests.add({
          'method': request.method,
          'path': request.uri.path,
          'query': request.uri.query,
          'body': body,
          'contentType': request.headers.contentType?.toString() ?? '',
          'customHeader': request.headers.value('x-rule') ?? '',
        });
        switch (request.uri.path) {
          case '/bytes':
            request.response.add([0, 255, 128, 65]);
          case '/token':
            request.response.write('T-1');
          case '/decorate':
            request.response.write('ready:${request.uri.queryParameters['t']}');
          case '/detail':
            request.response
              ..headers.contentType = ContentType.json
              ..write(
                jsonEncode({'name': '规则测试书', 'author': '测试作者', 'toc': '/toc'}),
              );
          default:
            request.response
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'data': '<p>正文</p>'}));
        }
        await request.response.close();
      }
    }());
  });

  tearDown(() async => server.close(force: true));

  test('real chapter request applies bodyJs with book/chapter context', () async {
    final request = AnalyzeUrl(
      rawUrl:
          '$baseUrl/json,${jsonEncode({'bodyJs': 'JSON.parse(result).data + book.name + chapter.title'})}',
      bookInfo: {'name': '测试书'},
      chapterInfo: {'title': '第一章'},
    );

    expect(await request.request(), '<p>正文</p>测试书第一章');
    expect(requests, hasLength(1));
  });

  test('binary type returns hex before response decoding or bodyJs', () async {
    final request = AnalyzeUrl(
      rawUrl:
          '$baseUrl/bytes,${jsonEncode({'type': 'binary', 'bodyJs': '"should not run"'})}',
    );
    expect(await request.request(), '00ff8041');
  });

  test('POST form uses form content type and preserves encoded data', () async {
    final request = AnalyzeUrl(
      rawUrl:
          '$baseUrl/capture,${jsonEncode({'method': 'POST', 'body': 'name=中文&fixed=a%2Fb&value=a=b'})}',
    );
    await request.request();

    expect(requests.single['method'], 'POST');
    expect(
      requests.single['contentType'],
      startsWith('application/x-www-form-urlencoded'),
    );
    expect(
      requests.single['body'],
      'name=%E4%B8%AD%E6%96%87&fixed=a%2Fb&value=a%3Db',
    );
  });

  test('JSON POST remains JSON and explicit content type wins', () async {
    await AnalyzeUrl(
      rawUrl:
          '$baseUrl/capture,${jsonEncode({
            'method': 'POST',
            'body': {'id': 1},
          })}',
    ).request();
    await AnalyzeUrl(
      rawUrl:
          '$baseUrl/capture,${jsonEncode({
            'method': 'POST',
            'headers': {'content-type': 'text/plain'},
            'body': 'plain body',
          })}',
    ).request();

    expect(requests[0]['contentType'], startsWith('application/json'));
    expect(requests[0]['body'], '{"id":1}');
    expect(requests[1]['contentType'], startsWith('text/plain'));
    expect(requests[1]['body'], 'plain body');
  });

  test('HEAD URL option reaches HTTP transport', () async {
    await AnalyzeUrl(rawUrl: '$baseUrl/capture,{"method":"HEAD"}').request();
    expect(requests.single['method'], 'HEAD');
  });

  test('explicit form content type keeps Android raw-body precedence', () async {
    await AnalyzeUrl(
      rawUrl:
          '$baseUrl/capture,${jsonEncode({
            'method': 'POST',
            'headers': {'Content-Type': 'application/x-www-form-urlencoded'},
            'charset': 'gbk',
            'body': 'kw=你好&fixed=a%2Fb',
          })}',
    ).request();
    // Android only runs analyzeFields/charset URL-encoding when the source
    // omitted Content-Type; an explicit media type sends the declared raw body.
    expect(requests.single['body'], 'kw=你好&fixed=a%2Fb');
    expect(
      requests.single['contentType'],
      startsWith('application/x-www-form-urlencoded'),
    );
  });

  test('GBK query keyword uses request charset instead of UTF-8', () async {
    final parsed = LegadoUrlParser.parse(
      '/capture?kw={{key}}, {"charset":"gbk"}',
      baseUrl: baseUrl,
      variables: {'key': '你好'},
    );
    await AnalyzeUrl(rawUrl: '${parsed.url},{"charset":"gbk"}').request();
    expect(requests.single['query']?.toUpperCase(), 'KW=%C4%E3%BA%C3');
  });

  test('GBK POST form encodes raw non-ASCII values once', () async {
    await AnalyzeUrl(
      rawUrl:
          '$baseUrl/capture,${jsonEncode({'method': 'POST', 'charset': 'gbk', 'body': 'kw=你好&fixed=a%2Fb'})}',
    ).request();
    expect(requests.single['body'], 'kw=%C4%E3%BA%C3&fixed=a%2Fb');
  });

  test(
    'bodyJs reuses HTTP bridge and caches each request during replay',
    () async {
      final request = AnalyzeUrl(
        rawUrl:
            '$baseUrl/json,${jsonEncode({'bodyJs': '''
          var token = java.ajax('/token');
          token ? java.ajax('/decorate?t=' + token) : '';
        '''})}',
      );
      expect(await request.request(), 'ready:T-1');
      expect(requests.map((r) => r['path']), ['/json', '/token', '/decorate']);
    },
  );

  test('bodyJs return and POST replay execute the network effect once', () async {
    final request = AnalyzeUrl(
      rawUrl:
          '$baseUrl/json,${jsonEncode({'bodyJs': "return java.ajax({method:'POST',url:'/token',body:'id=1'});"})}',
      sourceKey: baseUrl,
      concurrentRate: '1',
    );
    expect(await request.request(), 'T-1');
    expect(requests.map((r) => r['path']), ['/json', '/token']);
    expect(requests.last['method'], 'POST');
    expect(requests.last['body'], 'id=1');
    expect(
      requests.last['contentType'],
      startsWith('application/x-www-form-urlencoded'),
    );
  });

  test(
    'bodyJs stops an unguarded dependent POST until its token is ready',
    () async {
      final request = AnalyzeUrl(
        rawUrl:
            '$baseUrl/json,${jsonEncode({'bodyJs': "var t=java.ajax('/token'); java.post('/commit','token='+t);"})}',
      );
      await request.request();
      final commits = requests.where((r) => r['path'] == '/commit').toList();
      expect(commits, hasLength(1));
      expect(commits.single['method'], 'POST');
      expect(commits.single['body'], 'token=T-1');
      expect(requests.map((r) => r['path']), ['/json', '/token', '/commit']);
    },
  );

  test('bodyJs thrown Error falls back to the original HTTP response', () async {
    final request = AnalyzeUrl(
      rawUrl:
          '$baseUrl/json,${jsonEncode({'bodyJs': 'throw new Error("broken rule");'})}',
    );
    expect(await request.request(), jsonEncode({'data': '<p>正文</p>'}));
  });

  test(
    'bodyJs legitimate error-prefixed text remains successful output',
    () async {
      for (final text in ['Error: 合法正文', 'TypeError: 合法正文']) {
        final request = AnalyzeUrl(
          rawUrl: '$baseUrl/json,${jsonEncode({'bodyJs': jsonEncode(text)})}',
        );
        expect(await request.request(), text);
      }
    },
  );

  test(
    'detail entry consumes method/body/option headers and keeps identity',
    () async {
      final rawUrl =
          '$baseUrl/detail,${jsonEncode({
            'method': 'POST',
            'headers': {'X-Rule': 'detail-option'},
            'body': 'id=7',
          })}';
      final book = await BookInfoService.getBookInfo(
        source: BookSource(
          bookSourceUrl: baseUrl,
          bookSourceName: '本地回环',
          ruleBookInfo: jsonEncode({
            'name': r'$.name',
            'author': r'$.author',
            'tocUrl': r'$.toc',
          }),
        ),
        bookUrl: rawUrl,
      );

      expect(requests.single['path'], '/detail');
      expect(requests.single['method'], 'POST');
      expect(requests.single['body'], 'id=7');
      expect(requests.single['customHeader'], 'detail-option');
      expect(book?.name, '规则测试书');
      expect(book?.bookUrl, rawUrl);
      expect(book?.tocUrl, '$baseUrl/toc');
    },
  );
}
