import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/book_info.dart';
import 'package:legado_windows/providers/book_source_provider.dart';

void main() {
  late AppDatabase database;
  late BookSourceProvider provider;
  late HttpServer server;
  late String baseUrl;
  late List<String> requests;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    provider = BookSourceProvider(database);
    await provider.loadSources();

    requests = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://${server.address.host}:${server.port}';
    unawaited(() async {
      await for (final request in server) {
        requests.add(request.uri.path);
        request.response
          ..headers.contentType = ContentType.html
          ..write('''
            <html><body>
              <h1 class="outside">Wrong root title</h1>
              <div class="outside-author">Wrong root author</div>
              <section class="chosen">
                <h1>Selected detail title</h1>
                <div class="author">Selected detail author</div>
                <a class="toc" href="/catalog">catalog</a>
              </section>
            </body></html>
          ''');
        await request.response.close();
      }
    }());
  });

  tearDown(() async {
    await server.close(force: true);
    provider.dispose();
    await database.close();
  });

  test(
    'JSON import and DAO read keep init active in the detail consumer',
    () async {
      expect(
        await provider.importFromJson(
          jsonEncode({
            'bookSourceUrl': '$baseUrl/',
            'bookSourceName': '详情初始化测试源',
            'ruleBookInfo': {
              'init': '.chosen',
              'name': 'h1@text',
              'author': '.author@text',
              'tocUrl': 'a.toc@href',
            },
          }),
        ),
        1,
      );

      final source = provider.allSources.single;
      expect(
        (jsonDecode(source.ruleBookInfo!) as Map<String, dynamic>)['init'],
        '.chosen',
      );
      expect(source.bookInfoRule?.toJson()['init'], '.chosen');
      expect(source.bookInfoRule?.name, 'h1@text');

      final book = await BookInfoService.getBookInfo(
        source: source,
        bookUrl: '$baseUrl/detail',
      );

      expect(book, isNotNull);
      expect(book!.name, 'Selected detail title');
      expect(book.author, 'Selected detail author');
      expect(book.tocUrl, '$baseUrl/catalog');
      expect(book.bookUrl, '$baseUrl/detail');
      expect(book.origin, '$baseUrl/');
      expect(requests, ['/detail']);
      expect(
        book.variable,
        isNull,
        reason: 'init is a rule, not a book variable',
      );
    },
  );

  test(
    'missing or blank init leaves ordinary detail extraction unchanged',
    () async {
      for (final init in [null, '   ']) {
        final sourceJson = <String, dynamic>{
          'bookSourceUrl':
              '$baseUrl/source-${init == null ? 'missing' : 'blank'}',
          'bookSourceName': '详情初始化默认行为测试源',
          'ruleBookInfo': {
            'name': '.outside@text',
            'author': '.outside-author@text',
            'tocUrl': 'a.toc@href',
            if (init != null) 'init': init,
          },
        };
        await provider.importFromJson(jsonEncode(sourceJson));
        final source = provider.allSources.singleWhere(
          (item) => item.bookSourceUrl == sourceJson['bookSourceUrl'],
        );

        final book = await BookInfoService.getBookInfo(
          source: source,
          bookUrl: '$baseUrl/detail',
        );

        expect(book?.name, 'Wrong root title');
        expect(book?.author, 'Wrong root author');
        expect(book?.tocUrl, '$baseUrl/catalog');
      }
      expect(requests, ['/detail', '/detail']);
    },
  );
}
