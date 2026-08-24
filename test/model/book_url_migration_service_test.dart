import 'dart:convert';

import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/dao/reading_session_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    hide Book, BookSource;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/book_chapter_list.dart';
import 'package:legado_windows/model/book_content.dart';
import 'package:legado_windows/model/book_url_migration_service.dart';
import 'package:legado_windows/model/web_service_reader_service.dart';

void main() {
  test('replaces only authority and preserves path query and fragment', () {
    expect(
      BookUrlMigrationService.replaceAuthority(
        url: 'https://www.111111.net/57/57935/?page=2#chapter',
        targetSourceUrl: 'http://www.22222.net:8080/source',
      ),
      'http://www.22222.net:8080/57/57935/?page=2#chapter',
    );
  });

  test('domain migration preserves book records and cached content', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    const oldBookUrl = 'https://www.111111.net/57/57935/';
    const newBookUrl = 'https://www.22222.net/57/57935/';
    const oldTocUrl = 'https://www.111111.net/57/57935/list.html';
    const newTocUrl = 'https://www.22222.net/57/57935/list.html';
    const book = Book(
      bookUrl: oldBookUrl,
      tocUrl: oldTocUrl,
      origin: 'https://www.111111.net',
      originName: '旧书源',
      name: '测试书籍',
      author: '测试作者',
    );
    const targetSource = BookSource(
      bookSourceUrl: 'https://www.22222.net',
      bookSourceName: '新书源',
    );
    const chapter = BookChapter(
      url: 'https://www.111111.net/57/57935/1.html',
      title: '第一章',
      baseUrl: oldBookUrl,
      bookUrl: oldBookUrl,
      index: 0,
    );
    final cacheDao = CacheDao(database);
    await BookDao(database).insertOrUpdateEntity(book);
    await database.customStatement(
      'INSERT INTO chapters (url, title, base_url, book_url, "index") VALUES (?, ?, ?, ?, ?)',
      [chapter.url, chapter.title, chapter.baseUrl, oldBookUrl, 0],
    );
    await database.customStatement(
      'INSERT INTO bookmarks (book_url, chapter_url) VALUES (?, ?)',
      [oldBookUrl, chapter.url],
    );
    await database.customStatement(
      'INSERT INTO read_records (book_url) VALUES (?)',
      [oldBookUrl],
    );
    await database.customStatement(
      'INSERT INTO book_group_relations (book_url, group_id, added_at) VALUES (?, ?, ?)',
      [oldBookUrl, 1, 0],
    );
    await database.customStatement(
      'INSERT INTO book_toc_rules (book_url, name, rule, is_enabled) VALUES (?, ?, ?, ?)',
      [oldBookUrl, '自定义规则', '规则', 1],
    );
    await ReadingSessionDao(database).insertSession(
      bookUrl: oldBookUrl,
      bookName: book.name,
      durationMs: 1000,
      wordsRead: 200,
    );
    await cacheDao.saveCache(
      BookChapterListService.tocCacheKey(oldBookUrl),
      jsonEncode([chapter.toJson()]),
      0,
    );
    await cacheDao.saveCache(
      BookContentService.contentCacheKey(oldBookUrl, chapter.url),
      '已缓存正文',
      0,
    );
    await WebServiceReaderService.bindBook(
      cacheDao,
      bookUrl: oldBookUrl,
      serverUrl: 'https://phone.example',
    );

    await BookUrlMigrationService.migrateDomain(
      database: database,
      book: book,
      targetSource: targetSource,
    );

    final migrated = await BookDao(database).getBookByUrl(newBookUrl);
    expect(migrated, isNotNull);
    expect(migrated!.tocUrl, newTocUrl);
    expect(migrated.origin, targetSource.bookSourceUrl);
    expect(migrated.originName, targetSource.bookSourceName);
    expect(await BookDao(database).getBookByUrl(oldBookUrl), isNull);
    expect(
      (await database
              .customSelect(
                'SELECT book_url FROM chapters WHERE url = ?',
                variables: [Variable.withString(chapter.url)],
              )
              .getSingle())
          .read<String>('book_url'),
      newBookUrl,
    );
    expect(
      await cacheDao.getCacheValue(
        BookContentService.contentCacheKey(newBookUrl, chapter.url),
      ),
      '已缓存正文',
    );
    expect(
      (await BookChapterListService.getStoredChapterList(
        book: book.copyWith(bookUrl: newBookUrl),
        cacheDao: cacheDao,
      )).single.url,
      chapter.url,
    );
    expect(
      await WebServiceReaderService.getBoundServer(cacheDao, newBookUrl),
      'https://phone.example',
    );
    for (final table in const [
      'bookmarks',
      'read_records',
      'book_group_relations',
      'book_toc_rules',
      'reading_sessions',
    ]) {
      final row = await database
          .customSelect(
            'SELECT COUNT(*) AS count FROM $table WHERE book_url = ?',
            variables: [Variable.withString(newBookUrl)],
          )
          .getSingle();
      expect(row.read<int>('count'), 1, reason: '$table 应迁移到新书籍 URL');
    }
  });
}
