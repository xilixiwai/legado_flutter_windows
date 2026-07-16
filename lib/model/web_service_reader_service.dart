import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

import '../data/dao/cache_dao.dart';
import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../utils/logger.dart';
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
  final Dio _dio;

  static String _key(String bookUrl) =>
      '$_mappingPrefix${md5.convert(utf8.encode(bookUrl)).toString()}';

  static Future<void> bindBook(
    CacheDao cacheDao, {
    required String bookUrl,
    required String serverUrl,
  }) async {
    await cacheDao.saveCache(
      _key(bookUrl),
      WebServiceImportService.normalizeServerUrl(serverUrl),
      0,
    );
  }

  /// Persist multiple book/server bindings in one database batch.
  static Future<void> bindBooks(
    CacheDao cacheDao, {
    required Iterable<String> bookUrls,
    required String serverUrl,
  }) async {
    final normalized = WebServiceImportService.normalizeServerUrl(serverUrl);
    final values = <String, String>{
      for (final bookUrl in bookUrls) _key(bookUrl): normalized,
    };
    if (values.isEmpty) return;
    await cacheDao.saveCaches(values);
  }

  static Future<String?> getBoundServer(CacheDao cacheDao, String bookUrl) {
    return cacheDao.getCacheValue(_key(bookUrl));
  }

  static Future<void> unbindBook(CacheDao cacheDao, String bookUrl) async {
    await cacheDao.deleteCache(_key(bookUrl));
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
