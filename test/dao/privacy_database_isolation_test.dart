import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';

void main() {
  test('公共与私密数据库文件不会共享书籍数据', () async {
    final directory = await Directory.systemTemp.createTemp('legado_privacy_');
    final publicPath = '${directory.path}/public.db';
    final privatePath = '${directory.path}/private.db';
    final publicDatabase = AppDatabase.atPath(publicPath);
    addTearDown(() async {
      await directory.delete(recursive: true);
    });

    final publicBooks = BookDao(publicDatabase);
    await publicBooks.insertBook(
      BooksCompanion.insert(
        bookUrl: const Value('https://public.example/book'),
      ),
    );
    await publicDatabase.close();

    final privateDatabase = AppDatabase.atPath(privatePath);
    final privateBooks = BookDao(privateDatabase);
    await privateBooks.insertBook(
      BooksCompanion.insert(
        bookUrl: const Value('https://private.example/book'),
      ),
    );
    final privateUrls = (await privateBooks.getAllBooks())
        .map((book) => book.bookUrl)
        .toList();
    await privateDatabase.close();

    final reopenedPublicDatabase = AppDatabase.atPath(publicPath);
    addTearDown(reopenedPublicDatabase.close);
    final publicUrls = (await BookDao(
      reopenedPublicDatabase,
    ).getAllBooks()).map((book) => book.bookUrl).toList();

    expect(publicUrls, ['https://public.example/book']);
    expect(privateUrls, ['https://private.example/book']);
  });
}
