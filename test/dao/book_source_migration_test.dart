import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/database/book_source_migration.dart';

void main() {
  late AppDatabase db;
  late BookSourceMigration migration;
  late Directory documentsDirectory;

  setUp(() async {
    documentsDirectory = await Directory.systemTemp.createTemp(
      'legado_book_source_migration_',
    );
    db = AppDatabase.forTesting(NativeDatabase.memory());
    migration = BookSourceMigration(
      db,
      documentsDirectoryProvider: () async => documentsDirectory,
    );
  });

  tearDown(() async {
    await db.close();
    await documentsDirectory.delete(recursive: true);
  });

  group('BookSourceMigration', () {
    test('migrateBookSourceUrl should update all related tables', () async {
      final oldUrl = 'https://old-source.com';
      final newUrl = 'https://new-source.com';

      await db.into(db.bookSources).insert(BookSourcesCompanion.insert(
        bookSourceUrl: oldUrl,
        bookSourceName: 'Test Source',
      ));

      await db.into(db.books).insert(BooksCompanion.insert(
        bookUrl: Value('$oldUrl/book1'),
        name: const Value('Test Book'),
        author: const Value('Test Author'),
      ));

      await db.into(db.chapters).insert(ChaptersCompanion.insert(
        url: '$oldUrl/book1/chapter1',
        title: 'Chapter 1',
        baseUrl: '$oldUrl/book1',
        bookUrl: '$oldUrl/book1',
        index: 0,
      ));

      await db.into(db.searchBooks).insert(SearchBooksCompanion.insert(
        bookUrl: '$oldUrl/book1',
        origin: oldUrl,
        originName: 'Test Source',
      ));

      await migration.migrateBookSourceUrl(oldUrl, newUrl);

      final bookSource = await db.select(db.bookSources).getSingle();
      expect(bookSource.bookSourceUrl, newUrl);

      final book = await db.select(db.books).getSingle();
      expect(book.bookUrl, '$newUrl/book1');

      final chapter = await db.select(db.chapters).getSingle();
      expect(chapter.bookUrl, '$newUrl/book1');
      expect(chapter.url, '$newUrl/book1/chapter1');

      final searchBook = await db.select(db.searchBooks).getSingle();
      expect(searchBook.origin, newUrl);
    });

    test('migrateBookSourceUrl should not update if old and new are same', () async {
      final url = 'https://source.com';

      await db.into(db.bookSources).insert(BookSourcesCompanion.insert(
        bookSourceUrl: url,
        bookSourceName: 'Test Source',
      ));

      await migration.migrateBookSourceUrl(url, url);

      final bookSource = await db.select(db.bookSources).getSingle();
      expect(bookSource.bookSourceUrl, url);
    });

    test('migrateBookSourceUrl should handle non-existent source gracefully', () async {
      final oldUrl = 'https://non-existent.com';
      final newUrl = 'https://new-source.com';

      await migration.migrateBookSourceUrl(oldUrl, newUrl);

      final count = await db.select(db.bookSources).get();
      expect(count.length, 0);
    });

    test('migrateBookSourceUrl should rename source cache directory', () async {
      const oldUrl = 'https://old-source.com';
      const newUrl = 'https://new-source.com';
      final cacheRoot = Directory(
        p.join(documentsDirectory.path, 'book_cache'),
      );
      final oldCache = Directory(p.join(cacheRoot.path, 'old-source_com_'));
      await oldCache.create(recursive: true);
      await File(p.join(oldCache.path, 'content.txt')).writeAsString('cached');

      await migration.migrateBookSourceUrl(oldUrl, newUrl);

      final newCache = Directory(p.join(cacheRoot.path, 'new-source_com_'));
      expect(await oldCache.exists(), isFalse);
      expect(await newCache.exists(), isTrue);
      expect(
        await File(p.join(newCache.path, 'content.txt')).readAsString(),
        'cached',
      );
    });

    test('migrateBookSourceUrl should not update URLs with a shared prefix', () async {
      const oldUrl = 'https://source.com';
      const newUrl = 'https://new-source.com';
      const unrelatedUrl = 'https://source.com.example/book1';

      await db.into(db.bookSources).insert(BookSourcesCompanion.insert(
        bookSourceUrl: oldUrl,
        bookSourceName: 'Source',
      ));
      await db.into(db.books).insert(BooksCompanion.insert(
        bookUrl: Value('$oldUrl/book1'),
        name: const Value('Migrated Book'),
        author: const Value('Author'),
        tocUrl: Value('$oldUrl/toc'),
      ));
      await db.into(db.books).insert(BooksCompanion.insert(
        bookUrl: const Value(unrelatedUrl),
        name: const Value('Unrelated Book'),
        author: const Value('Author'),
        tocUrl: const Value('$unrelatedUrl/toc'),
      ));
      await db.into(db.chapters).insert(ChaptersCompanion.insert(
        url: '$oldUrl/book1/chapter1',
        title: 'Migrated Chapter',
        baseUrl: '$oldUrl/book1',
        bookUrl: '$oldUrl/book1',
        index: 0,
      ));
      await db.into(db.chapters).insert(ChaptersCompanion.insert(
        url: '$unrelatedUrl/chapter1',
        title: 'Unrelated Chapter',
        baseUrl: unrelatedUrl,
        bookUrl: unrelatedUrl,
        index: 0,
      ));

      await migration.migrateBookSourceUrl(oldUrl, newUrl);

      final books = await db.select(db.books).get();
      expect(books.map((book) => book.bookUrl), contains('$newUrl/book1'));
      expect(books.map((book) => book.bookUrl), contains(unrelatedUrl));
      expect(
        books.singleWhere((book) => book.name == 'Unrelated Book').tocUrl,
        '$unrelatedUrl/toc',
      );

      final chapters = await db.select(db.chapters).get();
      expect(
        chapters.map((chapter) => chapter.url),
        contains('$newUrl/book1/chapter1'),
      );
      expect(
        chapters.map((chapter) => chapter.url), contains('$unrelatedUrl/chapter1'));
      expect(
        chapters.singleWhere((chapter) => chapter.title == 'Unrelated Chapter').bookUrl,
        unrelatedUrl,
      );
    });

    test('migrateBookSourceUrl supports delimiter-terminated prefixes', () async {
      final cases = [
        ['https://source.com/books/', 'https://new.com/books/', 'book1'],
        ['https://source.com/books?', 'https://new.com/books?', 'id=1'],
        [
          'https://source.com/books?type=novel&',
          'https://new.com/books?type=novel&',
          'page=1',
        ],
        ['https://source.com/books#', 'https://new.com/books#', 'chapter-1'],
        ['https://source.com/books,', 'https://new.com/books,', 'book1'],
      ];

      for (var index = 0; index < cases.length; index++) {
        final oldPrefix = cases[index][0];
        final newPrefix = cases[index][1];
        final suffix = cases[index][2];
        final oldUrl = '$oldPrefix$suffix';
        final newUrl = '$newPrefix$suffix';

        await db.into(db.books).insert(BooksCompanion.insert(
          bookUrl: Value(oldUrl),
          name: Value('Book $index'),
          author: const Value('Author'),
          tocUrl: Value(oldUrl),
        ));
        await db.into(db.chapters).insert(ChaptersCompanion.insert(
          url: oldUrl,
          title: 'Chapter $index',
          baseUrl: oldUrl,
          bookUrl: oldUrl,
          index: index,
        ));

        await migration.migrateBookSourceUrl(oldPrefix, newPrefix);

        final book = await (db.select(db.books)
              ..where((table) => table.name.equals('Book $index')))
            .getSingle();
        expect(book.bookUrl, newUrl);
        expect(book.tocUrl, newUrl);

        final chapter = await (db.select(db.chapters)
              ..where((table) => table.title.equals('Chapter $index')))
            .getSingle();
        expect(chapter.url, newUrl);
        expect(chapter.bookUrl, newUrl);
      }
    });

    test('migrateBookSourceUrl should merge existing source cache safely', () async {
      const oldUrl = 'https://old-source.com';
      const newUrl = 'https://new-source.com';
      final cacheRoot = Directory(
        p.join(documentsDirectory.path, 'book_cache'),
      );
      final oldCache = Directory(p.join(cacheRoot.path, 'old-source_com_'));
      final newCache = Directory(p.join(cacheRoot.path, 'new-source_com_'));
      await oldCache.create(recursive: true);
      await newCache.create(recursive: true);
      await File(p.join(oldCache.path, 'old-only.txt')).writeAsString('old');
      await File(p.join(oldCache.path, 'shared.txt')).writeAsString('old');
      await File(p.join(newCache.path, 'new-only.txt')).writeAsString('new');
      await File(p.join(newCache.path, 'shared.txt')).writeAsString('new');

      await migration.migrateBookSourceUrl(oldUrl, newUrl);

      expect(await oldCache.exists(), isFalse);
      expect(await File(p.join(newCache.path, 'old-only.txt')).readAsString(), 'old');
      expect(await File(p.join(newCache.path, 'new-only.txt')).readAsString(), 'new');
      expect(await File(p.join(newCache.path, 'shared.txt')).readAsString(), 'new');
      expect(
        await File(p.join(newCache.path, 'shared.migrated-1.txt')).readAsString(),
        'old',
      );
    });

    test('migrateBookSourceUrl should keep a cache directory shared by both URLs', () async {
      final repeatedPath = List.filled(60, 'a').join();
      final oldUrl = 'https://source.com/$repeatedPath-old';
      final newUrl = 'https://source.com/$repeatedPath-new';
      final cacheDirectoryName =
          'source_com__${repeatedPath.substring(0, 38)}';
      final cache = Directory(
        p.join(documentsDirectory.path, 'book_cache', cacheDirectoryName),
      );
      await cache.create(recursive: true);
      await File(p.join(cache.path, 'content.txt')).writeAsString('cached');

      await migration.migrateBookSourceUrl(oldUrl, newUrl);

      expect(await cache.exists(), isTrue);
      expect(await File(p.join(cache.path, 'content.txt')).readAsString(), 'cached');
    });

    test('cleanSourceConfig should clean empty strings and empty JSON', () async {
      await db.into(db.bookSources).insert(BookSourcesCompanion.insert(
        bookSourceUrl: 'https://source1.com',
        bookSourceName: 'Source 1',
        header: const Value(''),
        loginUrl: const Value(''),
      ));

      await db.into(db.bookSources).insert(BookSourcesCompanion.insert(
        bookSourceUrl: 'https://source2.com',
        bookSourceName: 'Source 2',
        header: const Value('{}'),
        loginUrl: const Value('https://login.com'),
      ));

      await migration.cleanSourceConfig();

      final source1 = await (db.select(db.bookSources)
            ..where((t) => t.bookSourceUrl.equals('https://source1.com')))
          .getSingle();
      expect(source1.header, isNull);
      expect(source1.loginUrl, isNull);

      final source2 = await (db.select(db.bookSources)
            ..where((t) => t.bookSourceUrl.equals('https://source2.com')))
          .getSingle();
      expect(source2.header, isNull);
      expect(source2.loginUrl, 'https://login.com');
    });

    test('fixBookSourceData should fix null values', () async {
      await db.into(db.bookSources).insert(BookSourcesCompanion.insert(
        bookSourceUrl: 'https://source.com',
        bookSourceName: 'Source',
        bookSourceGroup: const Value(null),
      ));

      await db.into(db.books).insert(BooksCompanion.insert(
        bookUrl: Value('https://source.com/book1'),
        name: const Value('Book 1'),
        author: const Value('Author'),
        kind: const Value(null),
      ));

      await migration.fixBookSourceData();

      final bookSource = await db.select(db.bookSources).getSingle();
      expect(bookSource.bookSourceGroup, '');

      final book = await db.select(db.books).getSingle();
      expect(book.kind, '');
    });
  });
}
