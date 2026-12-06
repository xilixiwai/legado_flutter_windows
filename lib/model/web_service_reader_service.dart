import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

import '../data/dao/cache_dao.dart';
import '../data/dao/book_dao.dart';
import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../utils/logger.dart';
import 'book_chapter_list.dart';
import 'book_url_migration_service.dart';
import 'web_service_import_service.dart';

/// Reads the already cached book data exposed by Legado Web Service.
///
/// The mapping is kept in the local cache table rather than the Book schema,
/// so existing databases do not require a migration.
class WebServiceReaderService {
  WebServiceReaderService({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 25),
            ),
          );

  static const _mappingPrefix = 'web_service_book_';
  static const _chapterSnapshotPrefix = 'web_service_toc_';
  final Dio _dio;

  static String _key(String bookUrl) =>
      '$_mappingPrefix${md5.convert(utf8.encode(bookUrl)).toString()}';

  static String _chapterSnapshotKey(String bookUrl) =>
      '$_chapterSnapshotPrefix${md5.convert(utf8.encode(bookUrl)).toString()}';

  /// Existing snapshot key, also used by cache-only bookshelf backfill.
  static String chapterSnapshotCacheKey(String bookUrl) =>
      _chapterSnapshotKey(bookUrl);

  static Future<void> _syncChapterTotal(
    CacheDao cacheDao,
    String bookUrl,
    List<BookChapter> chapters,
  ) async {
    final total = chapters.where((chapter) => !chapter.isVolume).length;
    if (total <= 0) return;
    try {
      await BookDao(
        cacheDao.attachedDatabase,
      ).updateTotalChapterNum(bookUrl, total);
    } catch (error) {
      LogHelper.warning('[WebService] 同步目录有效总章数失败', error: error);
    }
  }

  static Future<void> bindBook(
    CacheDao cacheDao, {
    required String bookUrl,
    required String serverUrl,
  }) async {
    await cacheDao.saveCache(
      _key(bookUrl),
      WebServiceImportService.normalizeServerUrl(serverUrl),
      0,
      bookUrl: bookUrl,
      kind: 'webbind',
    );
  }

  /// Persist multiple book/server bindings in one database batch.
  static Future<void> bindBooks(
    CacheDao cacheDao, {
    required Iterable<String> bookUrls,
    required String serverUrl,
  }) async {
    final normalized = WebServiceImportService.normalizeServerUrl(serverUrl);
    // 逐行保存：每行需要各自的 book_url 打标，通用批量接口无法表达。
    for (final bookUrl in bookUrls) {
      await cacheDao.saveCache(
        _key(bookUrl),
        normalized,
        0,
        bookUrl: bookUrl,
        kind: 'webbind',
      );
    }
  }

  static Future<String?> getBoundServer(CacheDao cacheDao, String bookUrl) {
    return cacheDao.getCacheValue(_key(bookUrl));
  }

  static Future<void> unbindBook(CacheDao cacheDao, String bookUrl) async {
    await cacheDao.deleteCache(_key(bookUrl));
  }

  /// Copies the Web Service binding and chapter snapshot to a migrated book URL.
  ///
  /// When [targetSourceUrl] is set the move is a domain replacement, so the
  /// snapshot's chapter URLs are rehosted as well; copying them verbatim would
  /// keep pointing the reader at the previous site.
  static Future<int> copyBookCaches(
    CacheDao cacheDao, {
    required String oldBookUrl,
    required String newBookUrl,
    String? targetSourceUrl,
  }) async {
    var copied = 0;
    final snapshotKey = _chapterSnapshotKey(oldBookUrl);
    for (final keys in [
      (_key(oldBookUrl), _key(newBookUrl)),
      (snapshotKey, _chapterSnapshotKey(newBookUrl)),
    ]) {
      final oldCache = await cacheDao.getCacheByKey(keys.$1);
      if (oldCache == null) continue;
      var value = oldCache.value;
      if (value == null || value.isEmpty) continue;
      final deadline = oldCache.deadline;
      if (await cacheDao.getCacheByKey(keys.$2) != null) continue;
      if (keys.$1 == snapshotKey && targetSourceUrl != null) {
        final rewritten = BookUrlMigrationService.rewriteTocChapterUrls(
          encodedToc: value,
          oldBookUrl: oldBookUrl,
          newBookUrl: newBookUrl,
          targetSourceUrl: targetSourceUrl,
        );
        if (rewritten == null) continue;
        value = rewritten;
      }
      await cacheDao.saveCache(
        keys.$2,
        value,
        deadline,
        bookUrl: newBookUrl,
        kind: oldCache.kind,
      );
      copied++;
    }
    return copied;
  }

  /// 保存 Web Service 返回的目录快照。
  ///
  /// 正文缓存以章节 URL 为键；手机端 Web Service 离线时，必须恢复同一份
  /// 目录，才能继续命中已下载的正文，而不是重新从书源生成可能不同的章节 URL。
  static Future<void> saveCachedChapters(
    CacheDao cacheDao, {
    required String bookUrl,
    required List<BookChapter> chapters,
  }) async {
    if (chapters.isEmpty) return;
    final encoded = jsonEncode(
      chapters.map((chapter) => chapter.toJson()).toList(),
    );
    await cacheDao.saveCache(
      _chapterSnapshotKey(bookUrl),
      encoded,
      0,
      bookUrl: bookUrl,
      kind: 'chapterSnapshot',
    );
    await _syncChapterTotal(
      cacheDao,
      bookUrl,
      BookChapterListService.cachedChapterListFromJson(
        encoded,
        bookUrl: bookUrl,
      ),
    );
  }

  /// 读取最后一次成功获取的 Web Service 目录快照。
  ///
  /// 返回空列表表示本机尚无可用快照或缓存内容损坏；调用方随后可正常回退书源。
  static Future<List<BookChapter>> getCachedChapters(
    CacheDao cacheDao, {
    required String bookUrl,
  }) async {
    final cached = await cacheDao.getCacheValue(_chapterSnapshotKey(bookUrl));
    if (cached == null || cached.isEmpty) return const [];

    try {
      final values = jsonDecode(cached);
      if (values is! List) return const [];
      final chapters = values
          .whereType<Map>()
          .map(
            (value) => BookChapter.fromJson(
              Map<String, dynamic>.from(value),
            ).copyWith(bookUrl: bookUrl),
          )
          .where((chapter) => chapter.url.isNotEmpty)
          .toList();
      // Keep the old offline read tolerance. Only a whole, reliable snapshot
      // may publish a denominator; skipped malformed entries cannot shrink N.
      await _syncChapterTotal(
        cacheDao,
        bookUrl,
        BookChapterListService.cachedChapterListFromJson(
          cached,
          bookUrl: bookUrl,
        ),
      );
      return chapters;
    } catch (e) {
      LogHelper.warning('[WebService] 本机目录快照解析失败', error: e);
      return const [];
    }
  }

  Future<List<BookChapter>> fetchChapters({
    required String serverUrl,
    required Book book,
  }) async {
    final base = WebServiceImportService.normalizeServerUrl(serverUrl);
    final response = await _dio.get(
      '$base/getChapterList',
      queryParameters: {'url': book.bookUrl},
    );
    final items = WebServiceImportService.decodeItems(response.data);
    final chapters = <BookChapter>[];
    for (var i = 0; i < items.length; i++) {
      try {
        final item = Map<String, dynamic>.from(items[i]);
        item['bookUrl'] = item['bookUrl']?.toString().isNotEmpty == true
            ? item['bookUrl']
            : book.bookUrl;
        item['baseUrl'] = item['baseUrl']?.toString().isNotEmpty == true
            ? item['baseUrl']
            : book.bookUrl;
        item['url'] = item['url']?.toString() ?? '';
        item['index'] = int.tryParse('${item['index'] ?? i}') ?? i;
        chapters.add(BookChapter.fromJson(item));
      } catch (e) {
        LogHelper.warning('[WebService] 忽略无效章节记录', error: e);
      }
    }
    return chapters
        .where((chapter) => chapter.url.isNotEmpty)
        .map((chapter) => chapter.copyWith(bookUrl: book.bookUrl))
        .toList();
  }

  Future<String?> fetchContent({
    required String serverUrl,
    required Book book,
    required int index,
  }) async {
    final base = WebServiceImportService.normalizeServerUrl(serverUrl);
    final response = await _dio.get(
      '$base/getBookContent',
      queryParameters: {'url': book.bookUrl, 'index': index},
    );
    dynamic value = response.data;
    if (value is String) value = jsonDecode(value);
    if (value is Map) value = value['data'] ?? value['result'];
    final content = value?.toString() ?? '';
    return content.trim().isEmpty ? null : content;
  }
}
