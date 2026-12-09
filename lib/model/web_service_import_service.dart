import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:collection/collection.dart';

import '../data/dao/book_dao.dart';
import '../data/dao/cache_dao.dart';
import '../data/database/app_database.dart' hide Book, BookSource;
import '../data/entities/book.dart';
import '../data/entities/book_source.dart';
import '../utils/logger.dart';
import '../utils/source_type_utils.dart';
import '../utils/source_url_utils.dart';
import 'web_service_book_binding.dart';
import 'web_service_reader_service.dart';

enum WebServiceSourceMatchKind { exact, pattern, host, unmatched, ambiguous }

class WebServiceBookMatch {
  const WebServiceBookMatch(this.kind, {this.source});

  final WebServiceSourceMatchKind kind;
  final BookSource? source;

  bool get isResolved => source != null;
}

class WebServiceSnapshot {
  const WebServiceSnapshot({
    required this.serverUrl,
    required this.sources,
    required this.books,
    this.skippedSourceCount = 0,
    this.skippedBookCount = 0,
  });

  final String serverUrl;
  final List<BookSource> sources;
  final List<Book> books;
  final int skippedSourceCount;
  final int skippedBookCount;

  int get localBookCount =>
      books.where(WebServiceImportService.isLocalBook).length;
}

class WebServiceImportResult {
  const WebServiceImportResult({
    this.imported = 0,
    this.merged = 0,
    this.skippedLocal = 0,
    this.skippedUnsupported = 0,
    this.unmatched = 0,
  });

  final int imported;
  final int merged;
  final int skippedLocal;
  final int skippedUnsupported;
  final int unmatched;
}

class WebServiceImportService {
  WebServiceImportService(this._database, {Dio? dio})
    : _bookDao = BookDao(_database),
      _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
            ),
          );

  final AppDatabase _database;
  final BookDao _bookDao;
  final Dio _dio;

  Future<WebServiceSnapshot> fetchSnapshot(String serverUrl) async {
    final normalizedUrl = normalizeServerUrl(serverUrl);
    final responses = await Future.wait([
      _dio.get('$normalizedUrl/getBookSources'),
      _dio.get('$normalizedUrl/getBookshelf'),
    ]);

    final sourceItems = decodeItems(responses[0].data);
    final bookItems = decodeItems(responses[1].data);
    var skippedSourceCount = 0;
    var skippedBookCount = 0;
    final sources = <BookSource>[];
    final books = <Book>[];

    final sourceByUrl = <String, BookSource>{};
    for (final item in sourceItems) {
      try {
        final source = parseSourceItem(item);
        final key = SourceUrlUtils.normalizeSourceLookupUrl(
          source.bookSourceUrl,
        );
        sourceByUrl[key] = source;
      } catch (e) {
        skippedSourceCount++;
        LogHelper.warning('Web Service source record invalid', error: e);
      }
    }
    sources.addAll(sourceByUrl.values);
    for (final item in bookItems) {
      try {
        books.add(parseBookItem(item));
      } catch (e) {
        skippedBookCount++;
        LogHelper.warning('Web Service 书籍记录无效', error: e);
      }
    }

    return WebServiceSnapshot(
      serverUrl: normalizedUrl,
      sources: sources,
      books: books,
      skippedSourceCount: skippedSourceCount,
      skippedBookCount: skippedBookCount,
    );
  }

  Future<WebServiceImportResult> importBooks(
    Iterable<Book> selectedBooks,
    Iterable<BookSource> sources, {
    Map<String, String> sourceOverrides = const {},
    Iterable<BookSource> knownRemoteSources = const [],
    String? serverUrl,
    Future<void> Function(int processed, int total)? onProgress,
  }) async {
    final books = selectedBooks.toList(growable: false);
    final existingBooks = await _bookDao.getAllBookEntities();
    final byUrl = {for (final book in existingBooks) book.bookUrl: book};
    final importedAt = DateTime.now().millisecondsSinceEpoch;
    var imported = 0;
    var merged = 0;
    var skippedLocal = 0;
    var skippedUnsupported = 0;
    var unmatched = 0;
    final booksToSave = <Book>[];
    final bindings =
        <
          ({Book desktop, Book remote, WebServiceBookProgress? pendingProgress})
        >[];
    final normalizedServer = serverUrl == null || serverUrl.trim().isEmpty
        ? null
        : normalizeServerUrl(serverUrl);

    await _database.transaction(() async {
      for (var i = 0; i < books.length; i++) {
        final importedBook = books[i];
        if (importedBook.bookUrl.trim().isEmpty) {
          skippedUnsupported++;
          continue;
        }
        final local = isLocalBook(importedBook);
        if (!isSupportedTextBook(importedBook)) {
          skippedUnsupported++;
          continue;
        }
        // Eligibility follows Android's original source classification even
        // when a caller deselects that source or chooses a text-source override.
        final remoteSource = local
            ? null
            : matchBook(importedBook, knownRemoteSources).source;
        if (!isSupportedTextBook(importedBook, source: remoteSource)) {
          skippedUnsupported++;
          continue;
        }
        // Android filesystem/content URIs have no meaning on this PC. A local
        // text import is useful only when its remote identity can be bound.
        if (local && normalizedServer == null) {
          skippedLocal++;
          continue;
        }

        final overriddenSourceUrl = sourceOverrides[importedBook.bookUrl];
        final overriddenSource = overriddenSourceUrl == null
            ? null
            : sources
                  .where(
                    (source) => source.bookSourceUrl == overriddenSourceUrl,
                  )
                  .firstOrNull;
        final match = local
            ? const WebServiceBookMatch(WebServiceSourceMatchKind.unmatched)
            : overriddenSource == null
            ? matchBook(importedBook, sources)
            : WebServiceBookMatch(
                WebServiceSourceMatchKind.exact,
                source: overriddenSource,
              );
        if (!isSupportedTextBook(importedBook, source: match.source)) {
          skippedUnsupported++;
          continue;
        }
        if (!local && !match.isResolved) unmatched++;
        final remoteProgress = WebServiceBookProgress.fromRemoteJson(
          importedBook.toJson(),
        );
        // The phone's own timestamps would scatter freshly imported books into
        // the middle of the shelf, so stamp the import itself as the activity
        // that puts them first.
        final incoming = importedBook.copyWith(
          bookUrl: local
              ? WebServiceBookBinding.localBookUrl(
                  normalizedServer!,
                  importedBook.bookUrl,
                )
              : importedBook.bookUrl,
          tocUrl: local ? '' : importedBook.tocUrl,
          origin: local
              ? WebServiceBookBinding.localOrigin
              : match.source?.bookSourceUrl ?? importedBook.origin,
          originName: local
              ? 'Android Web Service'
              : match.source?.bookSourceName ?? importedBook.originName,
          group: 0,
          order: 0,
          originOrder: 0,
          syncTime: importedAt,
          durChapterIndex: remoteProgress?.chapterIndex ?? 0,
          durChapterTitle: remoteProgress?.chapterTitle ?? '',
          durChapterTime: remoteProgress?.durChapterTime ?? 0,
          // Android stores a character offset; Windows stores a page index.
          // Preserve the offset in binding metadata until layout can map it.
          durChapterPos: 0,
        );

        final existing =
            byUrl[incoming.bookUrl] ??
            (local ? null : _findSameBook(byUrl.values, incoming));
        final useRemoteProgress =
            remoteProgress != null &&
            (existing == null ||
                remoteProgress.durChapterTime > existing.durChapterTime);
        final bookToSave = existing == null
            ? incoming
            : _mergeBook(
                existing,
                incoming,
                useImportedProgress: useRemoteProgress,
              );
        booksToSave.add(bookToSave);
        bindings.add((
          desktop: bookToSave,
          remote: importedBook,
          pendingProgress: useRemoteProgress ? remoteProgress : null,
        ));
        byUrl[bookToSave.bookUrl] = bookToSave;
        if (existing == null) {
          imported++;
        } else {
          merged++;
        }
        if ((i + 1) % 50 == 0 || i + 1 == books.length) {
          await onProgress?.call(i + 1, books.length);
          await Future<void>.delayed(Duration.zero);
        }
      }
      await _bookDao.insertOrUpdateEntities(booksToSave);
      if (normalizedServer != null) {
        final cacheDao = CacheDao(_database);
        for (final binding in bindings) {
          final remote = binding.remote;
          await WebServiceReaderService.bindBook(
            cacheDao,
            bookUrl: binding.desktop.bookUrl,
            serverUrl: normalizedServer,
            remoteBookUrl: remote.bookUrl,
            name: remote.name,
            author: remote.author,
            remoteOrigin: remote.origin,
            pendingRemoteProgress: binding.pendingProgress,
          );
        }
      }
    });

    return WebServiceImportResult(
      imported: imported,
      merged: merged,
      skippedLocal: skippedLocal,
      skippedUnsupported: skippedUnsupported,
      unmatched: unmatched,
    );
  }

  static String normalizeServerUrl(String value) {
    var result = value.trim();
    while (result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    final uri = Uri.tryParse(result);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw const FormatException('请输入有效 Web Service 地址');
    }
    return result;
  }

  static List<Map<String, dynamic>> decodeItems(dynamic body) {
    dynamic decoded = body;
    if (decoded is String) {
      decoded = jsonDecode(decoded);
    }
    if (decoded is Map) {
      decoded = decoded['data'] ?? decoded['result'] ?? decoded;
    }
    if (decoded is! List) {
      throw const FormatException('Web Service 返回格式错误');
    }
    return decoded
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static bool isLocalBook(Book book) {
    final url = book.bookUrl.toLowerCase();
    final localOrigin =
        book.origin == 'loc_book' ||
        book.origin == 'local' ||
        book.origin.startsWith('webDav::');
    final path = Uri.tryParse(url)?.path ?? url;
    final legacyLocalFile =
        localOrigin && (path.endsWith('.epub') || path.endsWith('.txt'));
    // Android local/archived books can have a URI rather than a file suffix.
    // Do not use origin alone: Book's legacy default is also `loc_book` for
    // HTTP records that did not include an origin in the exported JSON.
    return legacyLocalFile ||
        book.type & _androidLocalType != 0 ||
        url.startsWith('content://') ||
        url.startsWith('local://') ||
        !(url.startsWith('http://') || url.startsWith('https://'));
  }

  /// Android BookType uses flags: text=8, updateError=16, local=256,
  /// archive=512, notShelf=1024. Local TXT/EPUB carry text|local, potentially
  /// archive as well. Media flags are rejected even when text is also set.
  static bool isSupportedTextBook(Book book, {BookSource? source}) {
    const unsupported =
        SourceTypeUtils.bookTypeAudio |
        SourceTypeUtils.bookTypeImage |
        SourceTypeUtils.bookTypeWebFile;
    const supported =
        SourceTypeUtils.bookTypeText |
        _androidUpdateErrorType |
        _androidLocalType |
        _androidArchiveType |
        _androidNotShelfType;
    final textType =
        book.type == 0 ||
        (book.type & SourceTypeUtils.bookTypeText != 0 &&
            book.type & ~supported == 0);
    return textType &&
        book.type & unsupported == 0 &&
        !SourceTypeUtils.isAudioBook(book, source) &&
        !SourceTypeUtils.isMangaBook(book, source) &&
        source?.bookSourceType != SourceTypeUtils.bookSourceTypeFile &&
        !SourceTypeUtils.isVideoBook(book: book, source: source);
  }

  static const _androidUpdateErrorType = 16;
  static const _androidLocalType = 256;
  static const _androidArchiveType = 512;
  static const _androidNotShelfType = 1024;

  static WebServiceBookMatch matchBook(
    Book book,
    Iterable<BookSource> sources,
  ) {
    final items = sources.toList();
    final exact = items
        .where((source) => source.bookSourceUrl == book.origin)
        .toList();
    if (exact.length == 1) {
      return WebServiceBookMatch(
        WebServiceSourceMatchKind.exact,
        source: exact.single,
      );
    }

    final normalizedOrigin = SourceUrlUtils.normalizeSourceLookupUrl(
      book.origin,
    );
    final normalized = items
        .where(
          (source) =>
              SourceUrlUtils.normalizeSourceLookupUrl(source.bookSourceUrl) ==
              normalizedOrigin,
        )
        .toList();
    if (normalized.length == 1) {
      return WebServiceBookMatch(
        WebServiceSourceMatchKind.exact,
        source: normalized.single,
      );
    }

    final patterns = <BookSource>[];
    for (final source in items) {
      final pattern = source.bookUrlPattern;
      if (pattern == null || pattern.trim().isEmpty) continue;
      try {
        if (RegExp(pattern).hasMatch(book.bookUrl)) patterns.add(source);
      } catch (e) {
        LogHelper.warning(
          '书源 bookUrlPattern 无效: ${source.bookSourceUrl}',
          error: e,
        );
      }
    }
    if (patterns.length == 1) {
      return WebServiceBookMatch(
        WebServiceSourceMatchKind.pattern,
        source: patterns.single,
      );
    }
    if (patterns.length > 1) {
      return const WebServiceBookMatch(WebServiceSourceMatchKind.ambiguous);
    }

    final host = _hostOf(book.origin);
    final hostMatches = host == null
        ? const <BookSource>[]
        : items
              .where((source) => _hostOf(source.bookSourceUrl) == host)
              .toList();
    if (hostMatches.length == 1) {
      return WebServiceBookMatch(
        WebServiceSourceMatchKind.host,
        source: hostMatches.single,
      );
    }
    return WebServiceBookMatch(
      hostMatches.isEmpty
          ? WebServiceSourceMatchKind.unmatched
          : WebServiceSourceMatchKind.ambiguous,
    );
  }

  static List<BookSource> ambiguousCandidates(
    Book book,
    Iterable<BookSource> sources,
  ) {
    final items = sources.toList();
    final patterns = <BookSource>[];
    for (final source in items) {
      final pattern = source.bookUrlPattern;
      if (pattern == null || pattern.trim().isEmpty) continue;
      try {
        if (RegExp(pattern).hasMatch(book.bookUrl)) patterns.add(source);
      } catch (_) {}
    }
    if (patterns.length > 1) return patterns;

    final host = _hostOf(book.origin);
    if (host == null) return const [];
    return items
        .where((source) => _hostOf(source.bookSourceUrl) == host)
        .toList();
  }

  static String? _hostOf(String value) {
    final host = Uri.tryParse(
      SourceUrlUtils.normalizeSourceLookupUrl(value),
    )?.host.toLowerCase();
    return host == null || host.isEmpty ? null : host;
  }

  static Book parseBookItem(Map<String, dynamic> json) {
    final value = Map<String, dynamic>.from(json);
    final rawType = value['type'];
    if (rawType != null &&
        !((rawType is int && rawType >= 0) ||
            (rawType is String && (int.tryParse(rawType) ?? -1) >= 0))) {
      throw const FormatException('Invalid Android book type');
    }
    // Reject a malformed record before the permissive integer normalization
    // used by older non-progress fields can turn an invalid position into 0.
    // fetchSnapshot isolates the record and continues with the remaining shelf.
    for (final key in _progressIntFields) {
      final raw = value[key];
      if (raw == null) continue;
      final parsed = raw is int
          ? raw
          : raw is String
          ? int.tryParse(raw)
          : null;
      if (parsed == null || parsed < 0) {
        throw FormatException('Web Service 进度字段无效: $key');
      }
      value[key] = parsed;
    }
    _normalizeInts(value, _bookIntFields);
    _normalizeBools(value, _bookBoolFields);
    _encodeStructuredFields(value, _bookStructuredFields);
    final bookUrl = value['bookUrl']?.toString() ?? '';
    if (bookUrl.trim().isEmpty) {
      throw const FormatException('Web Service 书籍地址为空');
    }
    value['bookUrl'] = bookUrl;
    return Book.fromJson(value);
  }

  static BookSource parseSourceItem(Map<String, dynamic> json) {
    final value = Map<String, dynamic>.from(json);
    _normalizeInts(value, _sourceIntFields);
    _normalizeBools(value, _sourceBoolFields);
    _encodeStructuredFields(value, _sourceStructuredFields);
    value['bookSourceUrl'] = value['bookSourceUrl']?.toString() ?? '';
    return BookSource.fromJson(value);
  }

  static void _encodeStructuredFields(
    Map<String, dynamic> value,
    Set<String> keys,
  ) {
    for (final key in keys) {
      final raw = value[key];
      if (raw is Map || raw is List) value[key] = jsonEncode(raw);
    }
  }

  static void _normalizeInts(Map<String, dynamic> value, Set<String> keys) {
    for (final key in keys) {
      final raw = value[key];
      if (raw is num) {
        value[key] = raw.toInt();
      } else if (raw is String) {
        value[key] = int.tryParse(raw) ?? 0;
      }
    }
  }

  static void _normalizeBools(Map<String, dynamic> value, Set<String> keys) {
    for (final key in keys) {
      final raw = value[key];
      if (raw is num) {
        value[key] = raw != 0;
      } else if (raw is String) {
        value[key] = raw.toLowerCase() == 'true' || raw == '1';
      }
    }
  }

  static Book? _findSameBook(Iterable<Book> books, Book target) {
    final name = target.name.trim();
    final author = target.author.trim();
    if (name.isEmpty || author.isEmpty) return null;
    final targetHost = _hostOf(target.origin);
    for (final book in books) {
      if (isLocalBook(book) ||
          book.origin == WebServiceBookBinding.localOrigin) {
        continue;
      }
      if (book.name.trim() != name || book.author.trim() != author) continue;
      final bookHost = _hostOf(book.origin);
      if (targetHost != null && bookHost != null && targetHost == bookHost) {
        return book;
      }
    }
    return null;
  }

  static Book _mergeBook(
    Book local,
    Book imported, {
    required bool useImportedProgress,
  }) {
    final merged = imported.copyWith(
      bookUrl: local.bookUrl,
      group: local.group,
      order: local.order,
      originOrder: local.originOrder,
      customTag: local.customTag,
      customCoverUrl: local.customCoverUrl,
      customIntro: local.customIntro,
      readConfig: local.readConfig,
    );
    if (useImportedProgress) return merged;
    return merged.copyWith(
      durChapterTitle: local.durChapterTitle,
      durChapterIndex: local.durChapterIndex,
      durChapterPos: local.durChapterPos,
      durChapterTime: local.durChapterTime,
    );
  }

  static const _bookIntFields = {
    'type',
    'group',
    'latestChapterTime',
    'lastCheckTime',
    'lastCheckCount',
    'totalChapterNum',
    'durChapterIndex',
    'durChapterPos',
    'durChapterTime',
    'order',
    'originOrder',
    'syncTime',
  };
  static const _progressIntFields = {
    'durChapterIndex',
    'durChapterPos',
    'durChapterTime',
  };
  static const _bookBoolFields = {'canUpdate'};
  static const _bookStructuredFields = {'readConfig', 'variable'};
  static const _sourceIntFields = {
    'bookSourceType',
    'customOrder',
    'lastUpdateTime',
    'respondTime',
    'weight',
  };
  static const _sourceBoolFields = {
    'enabled',
    'enabledExplore',
    'enabledCookieJar',
  };
  static const _sourceStructuredFields = {
    'ruleExplore',
    'ruleSearch',
    'ruleBookInfo',
    'ruleToc',
    'ruleContent',
    'ruleReview',
    'variable',
  };
}
