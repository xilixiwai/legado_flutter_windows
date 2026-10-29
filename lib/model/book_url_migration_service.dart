import 'dart:convert';

import 'package:drift/drift.dart';

import '../data/dao/cache_dao.dart';
import '../data/dao/reading_session_dao.dart';
import '../data/database/app_database.dart' hide Book, BookSource;
import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../data/entities/book_source.dart';
import '../utils/logger.dart';
import 'book_chapter_list.dart';
import 'book_content.dart';
import 'web_service_reader_service.dart';

/// Safely moves an online book to a URL with a different authority.
///
/// Domain moves must update more than the book primary key: bookmarks, reading
/// records, groups, per-book rules and deterministic cache keys all use the
/// book URL. This service keeps those records connected during a direct
/// domain replacement.
class BookUrlMigrationService {
  /// Replaces only scheme/host/port. Path, query and fragment are retained.
  static String replaceAuthority({
    required String url,
    required String targetSourceUrl,
  }) {
    final source = Uri.tryParse(url.trim());
    final target = Uri.tryParse(targetSourceUrl.trim());
    if (source == null ||
        target == null ||
        !source.hasScheme ||
        source.host.isEmpty ||
        !target.hasScheme ||
        target.host.isEmpty) {
      return url;
    }
    return source
        .replace(
          scheme: target.scheme,
          host: target.host,
          port: target.hasPort ? target.port : null,
        )
        .toString();
  }

  /// Replaces an auxiliary URL only when it belongs to the original book host.
  static String replaceMatchingAuthority({
    required String url,
    required String originalBookUrl,
    required String targetSourceUrl,
  }) {
    final candidate = Uri.tryParse(url.trim());
    final original = Uri.tryParse(originalBookUrl.trim());
    if (candidate == null ||
        original == null ||
        !candidate.hasScheme ||
        candidate.host.isEmpty ||
        candidate.host.toLowerCase() != original.host.toLowerCase() ||
        candidate.port != original.port) {
      return url;
    }
    return replaceAuthority(url: url, targetSourceUrl: targetSourceUrl);
  }

  /// Migrates a book to a new source while preserving related local records.
  ///
  /// [rewriteChapterAuthority] is set only for a pure domain replacement, where
  /// the chapter paths stay valid and just move to the new host. A regular
  /// change of source resolves entirely different chapter paths, so rewriting
  /// the authority there would fabricate URLs that never existed.
  static Future<void> migrateBook({
    required AppDatabase database,
    required Book book,
    required BookSource targetSource,
    required String newBookUrl,
    required String newTocUrl,
    bool rewriteChapterAuthority = false,
  }) async {
    final oldBookUrl = book.bookUrl;
    if (oldBookUrl.isEmpty || newBookUrl.isEmpty) {
      throw ArgumentError('书籍 URL 不能为空');
    }

    final cacheDao = CacheDao(database);
    final chapters = await _cachedChapters(cacheDao, book);

    if (newBookUrl != oldBookUrl) {
      final duplicate = await (database.select(
        database.books,
      )..where((table) => table.bookUrl.equals(newBookUrl))).getSingleOrNull();
      if (duplicate != null) {
        throw StateError('目标书籍 URL 已存在于书架');
      }
    }

    // The statistics table is created lazily, so make the later update safe.
    await ReadingSessionDao(database).ensureReady();

    await database.transaction(() async {
      if (newBookUrl != oldBookUrl) {
        for (final table in const [
          'chapters',
          'bookmarks',
          'read_records',
          'book_group_relations',
          'book_toc_rules',
          'reading_sessions',
        ]) {
          await database.customStatement(
            'UPDATE $table SET book_url = ? WHERE book_url = ?',
            [newBookUrl, oldBookUrl],
          );
        }
      }

      await (database.update(
        database.books,
      )..where((table) => table.bookUrl.equals(oldBookUrl))).write(
        BooksCompanion(
          bookUrl: Value(newBookUrl),
          tocUrl: Value(newTocUrl),
          origin: Value(targetSource.bookSourceUrl),
          originName: Value(targetSource.bookSourceName),
        ),
      );
    });

    if (newBookUrl != oldBookUrl) {
      await _copyBookCaches(
        cacheDao: cacheDao,
        oldBookUrl: oldBookUrl,
        newBookUrl: newBookUrl,
        chapters: chapters,
        targetSourceUrl: rewriteChapterAuthority
            ? targetSource.bookSourceUrl
            : null,
      );
    }
  }

  /// Switches the source and replaces only the domain portion of book/toc URL.
  static Future<void> migrateDomain({
    required AppDatabase database,
    required Book book,
    required BookSource targetSource,
  }) {
    final newBookUrl = replaceAuthority(
      url: book.bookUrl,
      targetSourceUrl: targetSource.bookSourceUrl,
    );
    if (newBookUrl == book.bookUrl) {
      throw ArgumentError('无法从书籍 URL 或目标书源识别主域名');
    }
    return migrateBook(
      database: database,
      book: book,
      targetSource: targetSource,
      newBookUrl: newBookUrl,
      newTocUrl: replaceMatchingAuthority(
        url: book.tocUrl,
        originalBookUrl: book.bookUrl,
        targetSourceUrl: targetSource.bookSourceUrl,
      ),
      rewriteChapterAuthority: true,
    );
  }

  static Future<List<BookChapter>> _cachedChapters(
    CacheDao cacheDao,
    Book book,
  ) async {
    final chapters = <String, BookChapter>{};
    for (final chapter in await BookChapterListService.getStoredChapterList(
      book: book,
      cacheDao: cacheDao,
    )) {
      chapters[chapter.url] = chapter;
    }
    for (final chapter in await WebServiceReaderService.getCachedChapters(
      cacheDao,
      bookUrl: book.bookUrl,
    )) {
      chapters[chapter.url] = chapter;
    }
    return chapters.values.toList();
  }

  static Future<void> _copyBookCaches({
    required CacheDao cacheDao,
    required String oldBookUrl,
    required String newBookUrl,
    required List<BookChapter> chapters,
    String? targetSourceUrl,
  }) async {
    var copied = 0;
    if (targetSourceUrl == null) {
      copied += await _copyCache(
        cacheDao,
        BookChapterListService.tocCacheKey(oldBookUrl),
        BookChapterListService.tocCacheKey(newBookUrl),
      );
    } else {
      copied += await _copyRewrittenToc(
        cacheDao,
        oldBookUrl: oldBookUrl,
        newBookUrl: newBookUrl,
        targetSourceUrl: targetSourceUrl,
      );
    }
    copied += await WebServiceReaderService.copyBookCaches(
      cacheDao,
      oldBookUrl: oldBookUrl,
      newBookUrl: newBookUrl,
      targetSourceUrl: targetSourceUrl,
    );
    for (final chapter in chapters) {
      // A domain move keeps the chapter path, so the copied content must be
      // re-keyed to the new host; otherwise the reader looks it up under a URL
      // the refreshed table of contents will never produce again.
      final newChapterUrl = targetSourceUrl == null
          ? chapter.url
          : replaceMatchingAuthority(
              url: chapter.url,
              originalBookUrl: oldBookUrl,
              targetSourceUrl: targetSourceUrl,
            );
      for (final keys in [
        (
          BookContentService.contentCacheKey(oldBookUrl, chapter.url),
          BookContentService.contentCacheKey(newBookUrl, newChapterUrl),
        ),
        (
          BookContentService.rawHtmlCacheKey(oldBookUrl, chapter.url),
          BookContentService.rawHtmlCacheKey(newBookUrl, newChapterUrl),
        ),
        (
          BookContentService.imageCacheKey(oldBookUrl, chapter.url),
          BookContentService.imageCacheKey(newBookUrl, newChapterUrl),
        ),
      ]) {
        copied += await _copyCache(cacheDao, keys.$1, keys.$2);
      }
    }
    LogHelper.info('[换源] 已迁移 $copied 项本机缓存');
  }

  /// Copies the stored table of contents, moving every chapter URL that still
  /// points at the previous host onto the new one.
  static Future<int> _copyRewrittenToc(
    CacheDao cacheDao, {
    required String oldBookUrl,
    required String newBookUrl,
    required String targetSourceUrl,
  }) async {
    final oldKey = BookChapterListService.tocCacheKey(oldBookUrl);
    final newKey = BookChapterListService.tocCacheKey(newBookUrl);
    final oldCache = await cacheDao.getCacheByKey(oldKey);
    if (oldCache == null) return 0;
    final value = oldCache.value;
    if (value == null || value.isEmpty) return 0;
    if (await cacheDao.getCacheByKey(newKey) != null) return 0;

    final rewritten = rewriteTocChapterUrls(
      encodedToc: value,
      oldBookUrl: oldBookUrl,
      newBookUrl: newBookUrl,
      targetSourceUrl: targetSourceUrl,
    );
    if (rewritten == null) return 0;
    await cacheDao.saveCache(
      newKey,
      rewritten,
      oldCache.deadline,
      bookUrl: newBookUrl,
      kind: 'toc',
    );
    return 1;
  }

  /// Rewrites the host of every chapter entry inside an encoded chapter list.
  ///
  /// Returns null when the payload cannot be decoded, so the caller can leave
  /// the cache untouched rather than replacing it with something unusable.
  static String? rewriteTocChapterUrls({
    required String encodedToc,
    required String oldBookUrl,
    required String newBookUrl,
    required String targetSourceUrl,
  }) {
    try {
      final decoded = jsonDecode(encodedToc);
      if (decoded is! List) return null;
      final rewritten = decoded.whereType<Map>().map((value) {
        final chapter = Map<String, dynamic>.from(value);
        for (final field in const ['url', 'baseUrl', 'nextUrl']) {
          final raw = chapter[field]?.toString();
          if (raw == null || raw.isEmpty) continue;
          chapter[field] = replaceMatchingAuthority(
            url: raw,
            originalBookUrl: oldBookUrl,
            targetSourceUrl: targetSourceUrl,
          );
        }
        chapter['bookUrl'] = newBookUrl;
        return chapter;
      }).toList();
      if (rewritten.isEmpty) return null;
      return jsonEncode(rewritten);
    } catch (e) {
      LogHelper.warning('[换源] 目录缓存改写失败，跳过复制', error: e);
      return null;
    }
  }

  static Future<int> _copyCache(
    CacheDao cacheDao,
    String oldKey,
    String newKey, {
    String? newBookUrl,
  }) async {
    final oldCache = await cacheDao.getCacheByKey(oldKey);
    if (oldCache == null) return 0;
    final value = oldCache.value;
    if (value == null || value.isEmpty) return 0;
    final deadline = oldCache.deadline;
    final existing = await cacheDao.getCacheByKey(newKey);
    if (existing != null) return 0;
    await cacheDao.saveCache(
      newKey,
      value,
      deadline,
      // 换源后缓存归属切换到新 bookUrl，类别继承旧行。
      bookUrl: newBookUrl ?? oldCache.bookUrl,
      kind: oldCache.kind,
    );
    return 1;
  }
}
