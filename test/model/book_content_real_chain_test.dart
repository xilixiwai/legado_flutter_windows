import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/replace_rule.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/model/analyze_url.dart';
import 'package:legado_windows/model/book_content.dart';
import 'package:legado_windows/model/content_processor.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

void main() {
  final jsRuntimeAvailable = _canRunJsRuntime();

  group('BookContentService real source chains', () {
    late HttpServer server;
    late Uri baseUri;
    late List<_RequestProbe> requests;

    setUp(() async {
      SourceCookieStore.replaceAll({});
      SourceCookieStore.clearPersistence();
      SourceLoginHeaderStore.replaceAll({});
      BookContentService.webViewLoaderOverride = null;
      requests = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUri = Uri.parse('http://${server.address.host}:${server.port}');
      unawaited(_serve(server, requests));
    });

    tearDown(() async {
      BookContentService.webViewLoaderOverride = null;
      SourceCookieStore.replaceAll({});
      SourceCookieStore.clearPersistence();
      SourceLoginHeaderStore.replaceAll({});
      await server.close(force: true);
    });

    test(
      'reuses login Cookie and loginHeader before applying source and app replace rules',
      () async {
        final source = _source(baseUri, loginCheck: jsRuntimeAvailable);
        final book = _book(baseUri);
        final chapter = _chapter(baseUri, '/chapter/1');

        final blocked = await BookContentService.getContent(
          source: source,
          book: book,
          chapter: chapter,
          forceRefresh: true,
        );
        expect(blocked, isNull);

        final loginBody = await AnalyzeUrl(rawUrl: '$baseUri/login').request();
        expect(loginBody, contains('logout'));
        SourceLoginHeaderStore.saveInMemory(source.bookSourceUrl, {
          'X-Login-Token': 'header-ok',
        });

        final content = await BookContentService.getContent(
          source: source,
          book: book,
          chapter: chapter,
          forceRefresh: true,
        );

        expect(content, isNotNull);
        expect(content, contains('第一段真实正文'));
        expect(content, contains('第二段真实正文'));
        expect(content, isNot(contains('广告行')));
        expect(content, isNot(contains('LOGIN_REQUIRED')));

        final chapterRequests = requests
            .where((request) => request.path == '/chapter/1')
            .toList();
        expect(chapterRequests.length, 2);
        expect(chapterRequests.last.cookie, contains('auth=ok'));
        expect(chapterRequests.last.loginToken, 'header-ok');

        final processed = ContentProcessor.process(
          content: content!,
          replaceRules: [
            ReplaceRule(
              name: '真实正文替换',
              pattern: '第二段真实正文',
              replacement: '替换后的真实正文',
              bookSourceUrl: source.bookSourceUrl,
              scopeContent: true,
            ),
          ],
          bookName: book.name,
          bookOrigin: book.origin,
          bookSourceUrl: source.bookSourceUrl,
          removeHtmlTags: false,
        );

        expect(processed, contains('替换后的真实正文'));
        expect(processed, isNot(contains('第二段真实正文')));
      },
    );

    test(
      'parses WebView-rendered content with login headers and replaceRegex',
      () async {
        final source = _source(baseUri, loginCheck: jsRuntimeAvailable);
        final book = _book(baseUri);
        final webJs = 'return document.querySelector("#content").innerHTML';
        final option = jsonEncode({'webView': true, 'webJs': webJs});
        final chapter = _chapter(baseUri, '/dynamic,$option');
        SourceCookieStore.save(baseUri.host, 'auth=ok');
        SourceLoginHeaderStore.saveInMemory(source.bookSourceUrl, {
          'X-Login-Token': 'header-ok',
        });

        String? capturedUrl;
        String? capturedWebJs;
        Map<String, String>? capturedHeaders;
        String? capturedProxy;
        BookContentService.webViewLoaderOverride =
            (url, {webJs, headers, proxy}) async {
              capturedUrl = url;
              capturedWebJs = webJs;
              capturedHeaders = headers;
              capturedProxy = proxy;
              return '''
          <html><body>
            <div id="content">
              <p>动态渲染正文。</p>
              <p>动态广告</p>
              <p>动态第二段。</p>
            </div>
          </body></html>
        ''';
            };

        final content = await BookContentService.getContent(
          source: source,
          book: book,
          chapter: chapter,
          forceRefresh: true,
        );

        expect(capturedUrl, '$baseUri/dynamic');
        expect(capturedWebJs, webJs);
        expect(capturedHeaders?['Cookie'], contains('auth=ok'));
        expect(capturedHeaders?['X-Login-Token'], 'header-ok');
        expect(capturedProxy, isNull);
        expect(content, contains('动态渲染正文'));
        expect(content, contains('动态第二段'));
        expect(content, isNot(contains('动态广告')));
      },
    );
  });
}

bool _canRunJsRuntime() {
  JsRuntime? runtime;
  try {
    runtime = JsRuntime.acquire();
    runtime.evaluate('1 + 1');
    return true;
  } catch (_) {
    return false;
  } finally {
    if (runtime != null) {
      JsRuntime.release(runtime);
    }
  }
}

BookSource _source(Uri baseUri, {required bool loginCheck}) {
  return BookSource(
    bookSourceUrl: '$baseUri/',
    bookSourceName: '本地登录书源',
    enabledCookieJar: true,
    loginUrl: '$baseUri/login',
    loginCheckJs: loginCheck
        ? 'result.body.indexOf("LOGIN_REQUIRED") < 0 && java.getCookie(result.url, "auth") == "ok"'
        : null,
    ruleContent: jsonEncode({
      'content': '#content@html',
      'replaceRegex': '##(?:广告行|动态广告)\\n?##',
    }),
  );
}

Book _book(Uri baseUri) {
  return Book(
    bookUrl: '$baseUri/book/1',
    origin: '$baseUri/',
    originName: '本地登录书源',
    name: '真实链路测试书',
  );
}

BookChapter _chapter(Uri baseUri, String path) {
  return BookChapter(
    url: '$baseUri$path',
    title: '第1章',
    baseUrl: '$baseUri/book/1',
    bookUrl: '$baseUri/book/1',
    index: 0,
  );
}

Future<void> _serve(HttpServer server, List<_RequestProbe> requests) async {
  await for (final request in server) {
    requests.add(
      _RequestProbe(
        path: request.uri.path,
        cookie: request.headers.value(HttpHeaders.cookieHeader) ?? '',
        loginToken: request.headers.value('X-Login-Token') ?? '',
      ),
    );

    switch (request.uri.path) {
      case '/login':
        request.response.cookies.add(Cookie('auth', 'ok')..path = '/');
        request.response.headers.contentType = ContentType.html;
        request.response.write('<html><body>logout</body></html>');
        break;
      case '/chapter/1':
        final cookie = request.headers.value(HttpHeaders.cookieHeader) ?? '';
        final token = request.headers.value('X-Login-Token') ?? '';
        request.response.headers.contentType = ContentType.html;
        if (!cookie.contains('auth=ok') || token != 'header-ok') {
          request.response.write(
            '<html><body>LOGIN_REQUIRED<form>login</form></body></html>',
          );
        } else {
          request.response.write('''
            <html><body>
              <div id="content">
                <p>第一段真实正文。</p>
                <p>广告行</p>
                <p>第二段真实正文。</p>
              </div>
            </body></html>
          ''');
        }
        break;
      default:
        request.response.statusCode = HttpStatus.notFound;
        request.response.write('not found');
    }

    await request.response.close();
  }
}

class _RequestProbe {
  final String path;
  final String cookie;
  final String loginToken;

  const _RequestProbe({
    required this.path,
    required this.cookie,
    required this.loginToken,
  });
}
