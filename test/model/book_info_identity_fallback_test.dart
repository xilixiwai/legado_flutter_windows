import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/search_book.dart';
import 'package:legado_windows/model/book_info.dart';

void main() {
  test(
    'keeps discovery identity when detail rules return placeholders',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final baseUri = Uri.parse('http://${server.address.host}:${server.port}');
      unawaited(_serve(server));
      addTearDown(() => server.close(force: true));

      final source = BookSource(
        bookSourceUrl: '$baseUri/',
        bookSourceName: 'Identity fallback source',
        ruleBookInfo: jsonEncode({
          'name': '#missing@text',
          'author': '#missing@text',
        }),
      );
      final searchBook = SearchBook(
        bookUrl: '$baseUri/book/1',
        origin: source.bookSourceUrl,
        originName: source.bookSourceName,
        name: '剑',
        author: '甲',
      );

      final book = await BookInfoService.getBookInfoFromSearchBook(
        source: source,
        searchBook: searchBook,
      );

      expect(book, isNotNull);
      expect(book!.name, '剑');
      expect(book.author, '甲');
    },
  );
}

Future<void> _serve(HttpServer server) async {
  await for (final request in server) {
    request.response.headers.contentType = ContentType.html;
    request.response.write('<html><body><h1>detail</h1></body></html>');
    await request.response.close();
  }
}
