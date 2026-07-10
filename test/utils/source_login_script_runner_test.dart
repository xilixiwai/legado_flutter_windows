import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';
import 'package:legado_windows/utils/source_login_script_runner.dart';

bool canRunJsRuntime() {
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

void main() {
  final jsRuntimeAvailable = canRunJsRuntime();

  tearDown(() {
    SourceCookieStore.replaceAll({});
    SourceCookieStore.clearPersistence();
    SourceLoginHeaderStore.replaceAll({});
  });

  group('SourceLoginScriptRunner', () {
    test(
      'replays chained login requests and saves login info/header',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        final requests = <String>[];
        final sub = server.listen((request) async {
          requests.add('${request.method} ${request.uri.path}');
          if (request.uri.path == '/token') {
            request.response
              ..headers.contentType = ContentType.json
              ..write(json.encode({'token': 'T-1'}));
          } else if (request.uri.path == '/login') {
            final body = await utf8.decoder.bind(request).join();
            request.response
              ..headers.contentType = ContentType.json
              ..write(
                json.encode({
                  'ok': body.contains('alice') && body.contains('T-1'),
                  'sid': 'S-1',
                }),
              );
          } else {
            request.response.statusCode = HttpStatus.notFound;
          }
          await request.response.close();
        });

        try {
          final sourceUrl = 'http://127.0.0.1:${server.port}';
          final savedInfo = <String, String>{};
          final savedHeader = <String, String>{};
          final result = await SourceLoginScriptRunner.runForTest(
            source: BookSource(
              bookSourceUrl: sourceUrl,
              bookSourceName: 'login source',
            ),
            currentUrl: '$sourceUrl/login-page',
            loginInfo: {'账号': 'alice', '密码': 'secret'},
            saveLoginInfo: (info) async => savedInfo.addAll(info),
            saveLoginHeader: (header) async => savedHeader.addAll(header),
            script: '''
function login() {
  source.putLoginInfo(result);
  var tokenBody = java.ajax({url: "/token"});
  var token = JSON.parse(tokenBody).token;
  var loginBody = java.ajax({
    type: "POST",
    url: "/login",
    data: "u=" + result["账号"] + "&p=" + result["密码"] + "&token=" + token,
    header: {"Content-Type": "application/x-www-form-urlencoded"}
  });
  var loginResult = JSON.parse(loginBody);
  if (loginResult.ok) {
    source.putLoginHeader({Cookie: "sid=" + loginResult.sid});
  }
  return loginResult.sid;
}
source.login();
''',
          );

          expect(result.value, 'S-1');
          expect(result.requestCount, 2);
          expect(result.savedLoginInfo, isTrue);
          expect(result.savedLoginHeader, isTrue);
          expect(savedInfo, {'账号': 'alice', '密码': 'secret'});
          expect(savedHeader, {'Cookie': 'sid=S-1'});
          expect(requests, containsAllInOrder(['GET /token', 'POST /login']));
        } finally {
          await sub.cancel();
          await server.close(force: true);
        }
      },
      skip: !jsRuntimeAvailable,
    );

    test(
      'keeps login info reads in sync after putLoginInfo',
      () async {
        final savedInfo = <String, String>{};
        final result = await SourceLoginScriptRunner.runForTest(
          source: const BookSource(bookSourceUrl: 'https://example.com'),
          loginInfo: {'token': 'old'},
          saveLoginInfo: (info) async => savedInfo.addAll(info),
          script: '''
source.putLoginInfo({token: "new"});
source.getLoginInfoMap().token;
''',
        );

        expect(result.value, 'new');
        expect(savedInfo, {'token': 'new'});
        expect(result.savedLoginInfo, isTrue);
      },
      skip: !jsRuntimeAvailable,
    );
  });
}
