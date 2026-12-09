import 'dart:async';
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
import 'web_service_book_binding.dart';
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

  static String _chapterSnapshotKey(
    String bookUrl, {
    String? serverUrl,
    String? remoteBookUrl,
  }) {
    final identity = serverUrl == null
        ? bookUrl
        : jsonEncode([
            WebServiceImportService.normalizeServerUrl(serverUrl),
            remoteBookUrl ?? bookUrl,
            bookUrl,
          ]);
    return '$_chapterSnapshotPrefix${md5.convert(utf8.encode(identity))}';
  }

  /// Omitting the server returns the active snapshot mirror used by the
  /// cache-only bookshelf backfill. Bound readers use the server-scoped key.
  static String chapterSnapshotCacheKey(
    String bookUrl, {
    String? serverUrl,
    String? remoteBookUrl,
  }) => _chapterSnapshotKey(
    bookUrl,
    serverUrl: serverUrl,
    remoteBookUrl: remoteBookUrl,
  );

  /// Service body caches must not share the ordinary source's namespace or
  /// another Android server's content, even for identical chapter URLs.
  static String contentCacheKey({
    required String bookUrl,
    required String chapterUrl,
    required String serverUrl,
    required String remoteBookUrl,
    required int remoteChapterIndex,
  }) {
    final identity = jsonEncode([
      WebServiceImportService.normalizeServerUrl(serverUrl),
      remoteBookUrl,
      bookUrl,
      chapterUrl,
      remoteChapterIndex,
    ]);
    return 'web_service_content_${md5.convert(utf8.encode(identity))}';
  }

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
    String? remoteBookUrl,
    String? name,
    String? author,
    String? remoteOrigin,
    WebServiceBookProgress? pendingRemoteProgress,
  }) async {
    final server = WebServiceImportService.normalizeServerUrl(serverUrl);
    if (pendingRemoteProgress != null && !pendingRemoteProgress.isValid) {
      throw ArgumentError.value(pendingRemoteProgress, 'pendingRemoteProgress');
    }
    await cacheDao.attachedDatabase.transaction(() async {
      final previous = await getBinding(cacheDao, bookUrl);
      final remote = remoteBookUrl ?? previous?.remoteBookUrl ?? bookUrl;
      if (remote.isEmpty) throw const FormatException('Empty remote book URL');
      final sameIdentity =
          previous?.serverUrl == server && previous?.remoteBookUrl == remote;
      if (previous?.isLegacy == true) {
        // Assign the historical unscoped snapshot to its known old server
        // before an import can rebind this desktop identity to another phone.
        final old = await cacheDao.getCacheByKey(_chapterSnapshotKey(bookUrl));
        if (old?.value case final value?) {
          await cacheDao.saveCache(
            _chapterSnapshotKey(
              bookUrl,
              serverUrl: previous!.serverUrl,
              remoteBookUrl: previous.remoteBookUrl,
            ),
            value,
            old!.deadline,
            bookUrl: bookUrl,
            kind: 'chapterSnapshot',
          );
        }
      }
      if (!sameIdentity) {
        await cacheDao.deleteCache(_chapterSnapshotKey(bookUrl));
      }
      final binding = WebServiceBookBinding(
        serverUrl: server,
        remoteBookUrl: remote,
        name: name ?? (sameIdentity ? previous?.name : null) ?? '',
        author: author ?? (sameIdentity ? previous?.author : null) ?? '',
        remoteOrigin:
            remoteOrigin ??
            (sameIdentity ? previous?.remoteOrigin : null) ??
            '',
        pendingRemoteProgress:
            pendingRemoteProgress ??
            (sameIdentity ? previous?.pendingRemoteProgress : null),
      );
      await _saveBinding(cacheDao, bookUrl, binding);
    });
  }

  static Future<void> _saveBinding(
    CacheDao cacheDao,
    String bookUrl,
    WebServiceBookBinding binding,
  ) => cacheDao.saveCache(
    _key(bookUrl),
    jsonEncode(binding.toJson()),
    0,
    bookUrl: bookUrl,
    kind: 'webbind',
  );

  /// Persist multiple book/server bindings in one database batch.
  static Future<void> bindBooks(
    CacheDao cacheDao, {
    required Iterable<String> bookUrls,
    required String serverUrl,
  }) async {
    for (final bookUrl in bookUrls) {
      await bindBook(cacheDao, bookUrl: bookUrl, serverUrl: serverUrl);
    }
  }

  static Future<WebServiceBookBinding?> getBinding(
    CacheDao cacheDao,
    String bookUrl,
  ) async {
    final raw = (await cacheDao.getCacheByKey(_key(bookUrl)))?.value;
    if (raw == null || raw.isEmpty) return null;
    try {
      if (!raw.trimLeft().startsWith('{')) {
        return WebServiceBookBinding(
          serverUrl: WebServiceImportService.normalizeServerUrl(raw),
          remoteBookUrl: bookUrl,
          isLegacy: true,
        );
      }
      final value = jsonDecode(raw);
      if (value is! Map<String, dynamic>) return null;
      value['serverUrl'] = WebServiceImportService.normalizeServerUrl(
        value['serverUrl'] as String,
      );
      final binding = WebServiceBookBinding.fromJson(value);
      return binding;
    } catch (error) {
      LogHelper.warning('[WebService] 绑定信息无效', error: error);
      return null;
    }
  }

  static Future<String?> getBoundServer(
    CacheDao cacheDao,
    String bookUrl,
  ) async => (await getBinding(cacheDao, bookUrl))?.serverUrl;

  /// Call only after the first layout has actually restored the character
  /// offset. Comparing the whole snapshot prevents a late layout callback from
  /// consuming a newer import's pending position or a different phone binding.
  static Future<bool> consumePendingRemoteProgress(
    CacheDao cacheDao, {
    required String bookUrl,
    required WebServiceBookBinding expectedBinding,
  }) => cacheDao.attachedDatabase.transaction(() async {
    final current = await getBinding(cacheDao, bookUrl);
    if (current == null ||
        current.serverUrl != expectedBinding.serverUrl ||
        current.remoteBookUrl != expectedBinding.remoteBookUrl ||
        current.pendingRemoteProgress == null ||
        current.pendingRemoteProgress !=
            expectedBinding.pendingRemoteProgress) {
      return false;
    }
    await _saveBinding(
      cacheDao,
      bookUrl,
      current.copyWith(clearPendingRemoteProgress: true),
    );
    return true;
  });

  static Future<void> unbindBook(CacheDao cacheDao, String bookUrl) async {
    await cacheDao.deleteCache(_key(bookUrl));
    await cacheDao.deleteCache(_chapterSnapshotKey(bookUrl));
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
    final binding = await getBinding(cacheDao, oldBookUrl);
    for (final keys in [
      (_key(oldBookUrl), _key(newBookUrl)),
      (snapshotKey, _chapterSnapshotKey(newBookUrl)),
      if (binding != null)
        (
          _chapterSnapshotKey(
            oldBookUrl,
            serverUrl: binding.serverUrl,
            remoteBookUrl: binding.remoteBookUrl,
          ),
          _chapterSnapshotKey(
            newBookUrl,
            serverUrl: binding.serverUrl,
            remoteBookUrl: binding.remoteBookUrl,
          ),
        ),
      if (binding?.isLegacy == true)
        (
          snapshotKey,
          _chapterSnapshotKey(
            newBookUrl,
            serverUrl: binding!.serverUrl,
            remoteBookUrl: binding.remoteBookUrl,
          ),
        ),
    ]) {
      final oldCache = await cacheDao.getCacheByKey(keys.$1);
      if (oldCache == null) continue;
      var value = oldCache.value;
      if (value == null || value.isEmpty) continue;
      if (keys.$1 == _key(oldBookUrl) && binding != null) {
        // Upgrade even a plain legacy binding while the original identity is
        // still known; decoding it under newBookUrl would lose remoteBookUrl.
        value = jsonEncode(binding.toJson());
      }
      final deadline = oldCache.deadline;
      if (await cacheDao.getCacheByKey(keys.$2) != null) continue;
      if (keys.$1 != _key(oldBookUrl) && targetSourceUrl != null) {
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
    String? serverUrl,
    String? remoteBookUrl,
    WebServiceBookBinding? binding,
  }) async {
    if (chapters.isEmpty) return;
    await cacheDao.attachedDatabase.transaction(() async {
      final active = await getBinding(cacheDao, bookUrl);
      final selected = binding ?? active;
      final rawServer = serverUrl ?? selected?.serverUrl;
      final server = rawServer == null
          ? null
          : WebServiceImportService.normalizeServerUrl(rawServer);
      final remote = remoteBookUrl ?? selected?.remoteBookUrl ?? bookUrl;
      final encoded = jsonEncode(
        chapters.map((chapter) => chapter.toJson()).toList(),
      );
      final key = _chapterSnapshotKey(
        bookUrl,
        serverUrl: server,
        remoteBookUrl: remote,
      );
      await cacheDao.saveCache(
        key,
        encoded,
        0,
        bookUrl: bookUrl,
        kind: 'chapterSnapshot',
      );
      // The provider's synchronous key is a mirror of the current binding only.
      // An old request completing after a rebind cannot replace that mirror or N.
      final current = await getBinding(cacheDao, bookUrl);
      final isActive = current == null
          ? server == null
          : current.serverUrl == server && current.remoteBookUrl == remote;
      if (!isActive) return;
      if (server != null) {
        await cacheDao.saveCache(
          _chapterSnapshotKey(bookUrl),
          encoded,
          0,
          bookUrl: bookUrl,
          kind: 'chapterSnapshot',
        );
      }
      await _syncChapterTotal(
        cacheDao,
        bookUrl,
        BookChapterListService.cachedChapterListFromJson(
          encoded,
          bookUrl: bookUrl,
        ),
      );
    });
  }

  /// 读取最后一次成功获取的 Web Service 目录快照。
  ///
  /// 返回空列表表示本机尚无可用快照或缓存内容损坏；调用方随后可正常回退书源。
  static Future<List<BookChapter>> getCachedChapters(
    CacheDao cacheDao, {
    required String bookUrl,
    String? serverUrl,
    String? remoteBookUrl,
    WebServiceBookBinding? binding,
  }) async {
    return cacheDao.attachedDatabase.transaction(() async {
      final selected = binding ?? await getBinding(cacheDao, bookUrl);
      final rawServer = serverUrl ?? selected?.serverUrl;
      final server = rawServer == null
          ? null
          : WebServiceImportService.normalizeServerUrl(rawServer);
      final remote = remoteBookUrl ?? selected?.remoteBookUrl ?? bookUrl;
      var cached = await _readSnapshot(
        cacheDao,
        _chapterSnapshotKey(bookUrl, serverUrl: server, remoteBookUrl: remote),
      );
      if (cached == null &&
          selected?.isLegacy == true &&
          selected?.serverUrl == server) {
        cached = await _readSnapshot(cacheDao, _chapterSnapshotKey(bookUrl));
      }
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
            .where((chapter) => chapter.isVolume || chapter.url.isNotEmpty)
            .toList();
        // Keep the old offline read tolerance. Only a whole, reliable snapshot
        // may publish a denominator; skipped malformed entries cannot shrink N.
        final active = await getBinding(cacheDao, bookUrl);
        if ((active == null && server == null) ||
            (active?.serverUrl == server && active?.remoteBookUrl == remote)) {
          await _syncChapterTotal(
            cacheDao,
            bookUrl,
            BookChapterListService.cachedChapterListFromJson(
              cached,
              bookUrl: bookUrl,
            ),
          );
        }
        return chapters;
      } catch (e) {
        LogHelper.warning('[WebService] 本机目录快照解析失败', error: e);
        return const [];
      }
    });
  }

  static Future<String?> _readSnapshot(CacheDao cacheDao, String key) async {
    final cached = await cacheDao.getCacheByKey(key);
    if (cached == null ||
        (cached.deadline > 0 &&
            cached.deadline < DateTime.now().millisecondsSinceEpoch)) {
      return null;
    }
    return cached.value;
  }

  Future<List<BookChapter>> fetchChapters({
    required String serverUrl,
    required Book book,
    WebServiceBookBinding? binding,
  }) async {
    final base = WebServiceImportService.normalizeServerUrl(
      binding?.serverUrl ?? serverUrl,
    );
    final remoteUrl = binding?.remoteBookUrl ?? book.bookUrl;
    final response = await _dio.get(
      '$base/getChapterList',
      queryParameters: {'url': remoteUrl},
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
            : remoteUrl;
        item['url'] = item['url']?.toString() ?? '';
        // Use the raw entity index, never chapters.length after filtering.
        final index = int.tryParse('${item['index'] ?? i}');
        if (index == null || index < 0) continue;
        item['index'] = index;
        if (item['isVolume'] is num) {
          item['isVolume'] = item['isVolume'] != 0;
        } else if (item['isVolume'] is String) {
          item['isVolume'] =
              item['isVolume'] == 'true' || item['isVolume'] == '1';
        }
        chapters.add(BookChapter.fromJson(item));
      } catch (e) {
        LogHelper.warning('[WebService] 忽略无效章节记录', error: e);
      }
    }
    return chapters
        .where((chapter) => chapter.isVolume || chapter.url.isNotEmpty)
        .map((chapter) => chapter.copyWith(bookUrl: book.bookUrl))
        .toList();
  }

  Future<String?> fetchContent({
    required String serverUrl,
    required Book book,
    int? index,
    int? remoteChapterIndex,
    BookChapter? chapter,
    WebServiceBookBinding? binding,
  }) async {
    final base = WebServiceImportService.normalizeServerUrl(
      binding?.serverUrl ?? serverUrl,
    );
    // `index` remains source compatible, but it too must be a raw remote index.
    // New callers should pass the chapter, or explicit remoteChapterIndex.
    final remoteIndex =
        remoteChapterIndex ?? chapter?.remoteChapterIndex ?? index;
    if (remoteIndex == null || remoteIndex < 0) {
      throw ArgumentError.value(remoteIndex, 'remoteChapterIndex');
    }
    final response = await _dio.get(
      '$base/getBookContent',
      queryParameters: {
        'url': binding?.remoteBookUrl ?? book.bookUrl,
        'index': remoteIndex,
      },
    );
    dynamic value = response.data;
    if (value is String) value = jsonDecode(value);
    if (value is Map) {
      if (value['isSuccess'] == false) return null;
      value = value['data'] ?? value['result'];
    }
    final content = value?.toString() ?? '';
    return content.trim().isEmpty ? null : content;
  }

  /// Short, silent best-effort lookup. Ambiguous titles/authors never select an
  /// arbitrary book; exact raw Android URL has priority over renamed metadata.
  Future<WebServiceBookProgress?> fetchRemoteBookProgress({
    required WebServiceBookBinding binding,
    Duration timeout = const Duration(milliseconds: 1200),
  }) async {
    if (timeout <= Duration.zero) return null;
    final cancel = CancelToken();
    try {
      final base = WebServiceImportService.normalizeServerUrl(
        binding.serverUrl,
      );
      final response = await _dio
          .get(
            '$base/getBookshelf',
            cancelToken: cancel,
            options: Options(receiveTimeout: timeout, sendTimeout: timeout),
          )
          .timeout(timeout);
      dynamic body = response.data;
      if (body is String) body = jsonDecode(body);
      if (body is Map && body['isSuccess'] == false) return null;
      final books = WebServiceImportService.decodeItems(body);
      final exact = books
          .where((book) => book['bookUrl'] == binding.remoteBookUrl)
          .toList();
      if (exact.isNotEmpty) {
        return exact.length == 1
            ? WebServiceBookProgress.fromRemoteJson(exact.single)
            : null;
      }
      if (binding.name.trim().isEmpty) return null;
      final named = books.where(
        (book) =>
            book['name']?.toString().trim() == binding.name.trim() &&
            (book['author']?.toString().trim() ?? '') == binding.author.trim(),
      );
      if (named.length != 1) return null;
      return WebServiceBookProgress.fromRemoteJson(named.single);
    } catch (_) {
      // Offline, timeout, bad JSON and malformed progress all mean no update.
      return null;
    } finally {
      if (!cancel.isCancelled) cancel.cancel('progress lookup finished');
    }
  }

  /// Android identifies progress writes by name/author. HTTP 200 alone cannot
  /// acknowledge a write; only the JSON boolean ReturnData.isSuccess == true
  /// does. The deadline cancels transport and bounds the complete operation.
  Future<bool> saveRemoteBookProgress({
    required WebServiceBookBinding binding,
    required WebServiceBookProgress progress,
    Duration timeout = const Duration(seconds: 2),
  }) async {
    if (timeout <= Duration.zero ||
        binding.name.trim().isEmpty ||
        !progress.isValid) {
      return false;
    }
    final cancel = CancelToken();
    try {
      final base = WebServiceImportService.normalizeServerUrl(
        binding.serverUrl,
      );
      final response = await _dio
          .post(
            '$base/saveBookProgress',
            data: {
              'name': binding.name,
              'author': binding.author,
              ...progress.toRemoteJson(),
            },
            cancelToken: cancel,
            options: Options(
              contentType: Headers.jsonContentType,
              receiveTimeout: timeout,
              sendTimeout: timeout,
            ),
          )
          .timeout(timeout);
      dynamic body = response.data;
      if (body is String) body = jsonDecode(body);
      return body is Map && body['isSuccess'] == true;
    } catch (_) {
      return false;
    } finally {
      if (!cancel.isCancelled) cancel.cancel('progress save finished');
    }
  }
}
