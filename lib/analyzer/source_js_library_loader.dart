import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

import 'js_runtime.dart';
import 'source_js_binding.dart';

enum JsLibraryFailureKind {
  invalidDeclaration,
  download,
  timeout,
  cancelled,
  stale,
  limit,
}

class JsLibraryLoadException implements Exception {
  final JsLibraryFailureKind kind;
  final String sourceKey;
  final String message;
  final String? url;

  const JsLibraryLoadException(
    this.kind,
    this.sourceKey,
    this.message, {
    this.url,
  });

  @override
  String toString() {
    final uri = url == null ? null : Uri.tryParse(url!);
    final safeUrl = uri == null
        ? ''
        : ' (${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}${uri.path})';
    return 'jsLib ${kind.name}: $message$safeUrl';
  }
}

class _LibraryState {
  final String sourceKey;
  final String fingerprint;
  final int generation;

  const _LibraryState(this.sourceKey, this.fingerprint, this.generation);
}

class _CachedLibrary {
  final PreparedJsLibrary value;
  final int bytes;

  const _CachedLibrary(this.value, this.bytes);
}

class _PendingLibrary {
  final _LibraryState state;
  final String libraryText;
  final CancelToken cancellation = CancelToken();
  late final Future<PreparedJsLibrary> future;
  JsLibraryLoadException? failure;
  int waiters = 0;
  int downloadedBytes = 0;
  bool complete = false;

  _PendingLibrary(this.state, this.libraryText);
}

class _LibraryBody {
  final String script;
  final String hash;
  final int bytes;

  const _LibraryBody(this.script, this.hash, this.bytes);
}

/// Prepares source libraries before synchronous rule evaluation.
///
/// This cache contains only script text, never credentials or JS realms. The
/// default HTTP client deliberately has no source-header/Cookie interceptors:
/// resolving a scripted source header here would recurse into library loading.
class SourceJsLibraryLoader {
  static final SourceJsLibraryLoader shared = SourceJsLibraryLoader();

  final Dio _dio;
  final int maxCachedLibraries;
  final int maxCacheBytes;
  final int maxUrlsPerLibrary;
  final int maxBytesPerScript;
  final int maxBytesPerLibrary;
  final int maxConcurrentDownloads;
  final Duration requestTimeout;

  final Map<String, _LibraryState> _states = {};
  final Map<int, _PendingLibrary> _pending = {};
  final LinkedHashMap<String, _CachedLibrary> _cache = LinkedHashMap();
  final Queue<Completer<void>> _downloadQueue = Queue();
  int _nextGeneration = 0;
  int _cacheBytes = 0;
  int _activeDownloads = 0;

  SourceJsLibraryLoader({
    Dio? dio,
    this.maxCachedLibraries = 16,
    this.maxCacheBytes = 16 * 1024 * 1024,
    this.maxUrlsPerLibrary = 16,
    this.maxBytesPerScript = 2 * 1024 * 1024,
    this.maxBytesPerLibrary = 8 * 1024 * 1024,
    this.maxConcurrentDownloads = 4,
    this.requestTimeout = const Duration(seconds: 30),
  }) : assert(maxCachedLibraries > 0),
       assert(maxCacheBytes > 0),
       assert(maxUrlsPerLibrary > 0),
       assert(maxBytesPerScript > 0),
       assert(maxBytesPerLibrary > 0),
       assert(maxConcurrentDownloads > 0),
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 10),
               sendTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 20),
             ),
           );

  /// Empty libraries keep the existing no-library execution path.
  ///
  /// A changed declaration supersedes older preparation for the same source.
  /// Concurrent callers of the same source/declaration share one operation;
  /// cancelling one caller does not cancel other callers' preparations.
  Future<PreparedJsLibrary?> prepare(
    String sourceKey,
    String? jsLib, {
    CancelToken? cancelToken,
  }) async {
    if (cancelToken?.isCancelled == true) {
      throw JsLibraryLoadException(
        JsLibraryFailureKind.cancelled,
        sourceKey,
        'Preparation cancelled',
      );
    }
    if (jsLib == null || jsLib.trim().isEmpty) {
      if (_states.containsKey(sourceKey)) invalidate(sourceKey);
      return null;
    }
    final warm = _cache[sourceKey];
    if (warm != null && warm.value.libraryText == jsLib) {
      _cache.remove(sourceKey);
      _cache[sourceKey] = warm;
      return warm.value;
    }
    final current = _states[sourceKey];
    final running = current == null ? null : _pending[current.generation];
    if (running != null && running.libraryText == jsLib) {
      return _waitFor(running, cancelToken);
    }
    // A UTF-16 code unit requires at least one UTF-8 byte. Reject oversized
    // declarations before allocating their encoded representation.
    if (jsLib.length > maxBytesPerLibrary) {
      if (_states.containsKey(sourceKey)) invalidate(sourceKey);
      throw JsLibraryLoadException(
        JsLibraryFailureKind.limit,
        sourceKey,
        'Declaration exceeds $maxBytesPerLibrary bytes',
      );
    }
    final declarationBytes = utf8.encode(jsLib);
    if (declarationBytes.length > maxBytesPerLibrary) {
      if (_states.containsKey(sourceKey)) invalidate(sourceKey);
      throw JsLibraryLoadException(
        JsLibraryFailureKind.limit,
        sourceKey,
        'Declaration exceeds $maxBytesPerLibrary bytes',
      );
    }
    final fingerprint = sha256.convert(declarationBytes).toString();
    var state = _states[sourceKey];
    if (state != null && state.fingerprint != fingerprint) {
      invalidate(sourceKey);
      state = null;
    }
    state ??= _LibraryState(sourceKey, fingerprint, ++_nextGeneration);
    _states[sourceKey] = state;

    final cached = _cache.remove(sourceKey);
    if (cached != null) {
      _cache[sourceKey] = cached;
      return cached.value;
    }
    final existing = _pending[state.generation];
    if (existing != null) return _waitFor(existing, cancelToken);

    final pending = _PendingLibrary(state, jsLib);
    _pending[state.generation] = pending;
    pending.future = _prepare(pending, jsLib, declarationBytes)
        .then((body) {
          _assertCurrent(pending);
          final hashes = body.map((part) => part.hash).toList();
          final identity = sha256
              .convert(
                utf8.encode(
                  '${pending.state.sourceKey}\u0000${pending.state.fingerprint}\u0000'
                  '${pending.state.generation}\u0000${hashes.join('\u0000')}',
                ),
              )
              .toString();
          final prepared = PreparedJsLibrary(
            sourceKey: pending.state.sourceKey,
            libraryText: jsLib,
            cacheKey: identity,
            generation: pending.state.generation,
            scripts: body.map((part) => part.script).toList(),
            resolvedBodyHashes: hashes,
          );
          final unique = <String, int>{
            for (final part in body) part.hash: part.bytes,
          };
          // Account for the declaration as well: URL maps and inline libraries
          // must not escape the budget by retaining large declaration strings.
          final bytes =
              declarationBytes.length +
              unique.values.fold<int>(0, (sum, size) => sum + size);
          _publish(prepared, bytes);
          return prepared;
        })
        .whenComplete(() {
          pending.complete = true;
          if (pending.waiters == 0) {
            _pending.remove(pending.state.generation);
            _releaseUnusedState(pending.state);
          }
        });
    return _waitFor(pending, cancelToken);
  }

  Future<PreparedJsLibrary> _waitFor(
    _PendingLibrary pending,
    CancelToken? cancellation,
  ) async {
    pending.waiters++;
    try {
      final value = cancellation == null
          ? await pending.future
          : await Future.any<PreparedJsLibrary>([
              pending.future,
              cancellation.whenCancel.then<PreparedJsLibrary>((_) {
                throw JsLibraryLoadException(
                  JsLibraryFailureKind.cancelled,
                  pending.state.sourceKey,
                  'Preparation cancelled',
                );
              }),
            ]);
      _assertCurrent(pending);
      return value;
    } finally {
      pending.waiters--;
      if (pending.waiters == 0 && !pending.complete) {
        pending.failure ??= JsLibraryLoadException(
          JsLibraryFailureKind.cancelled,
          pending.state.sourceKey,
          'Preparation cancelled',
        );
        if (identical(_states[pending.state.sourceKey], pending.state)) {
          _states.remove(pending.state.sourceKey);
        }
        pending.cancellation.cancel('No remaining library consumers');
      }
      if (pending.waiters == 0 && pending.complete) {
        _pending.remove(pending.state.generation);
        _releaseUnusedState(pending.state);
      }
    }
  }

  Future<List<_LibraryBody>> _prepare(
    _PendingLibrary pending,
    String declaration,
    List<int> declarationBytes,
  ) async {
    final trimmed = declaration.trim();
    if (!trimmed.startsWith('{') || !trimmed.endsWith('}')) {
      if (declarationBytes.length > maxBytesPerScript) {
        throw _failure(
          pending,
          JsLibraryFailureKind.limit,
          'Inline script exceeds $maxBytesPerScript bytes',
        );
      }
      return [
        _LibraryBody(
          declaration,
          sha256.convert(declarationBytes).toString(),
          declarationBytes.length,
        ),
      ];
    }

    final Object? decoded;
    try {
      decoded = json.decode(declaration);
    } catch (_) {
      throw _failure(
        pending,
        JsLibraryFailureKind.invalidDeclaration,
        'Invalid JSON library map',
      );
    }
    if (decoded is! Map) {
      throw _failure(
        pending,
        JsLibraryFailureKind.invalidDeclaration,
        'Library map must be a JSON object',
      );
    }
    final urls = <String>[];
    for (final value in decoded.values) {
      if (value is! String) continue;
      final lower = value.toLowerCase();
      if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
        continue;
      }
      final uri = Uri.tryParse(value);
      if (uri == null || uri.host.isEmpty) {
        throw _failure(
          pending,
          JsLibraryFailureKind.invalidDeclaration,
          'Invalid HTTP library URL',
          url: value,
        );
      }
      urls.add(value);
      if (urls.length > maxUrlsPerLibrary) {
        throw _failure(
          pending,
          JsLibraryFailureKind.limit,
          'Library exceeds $maxUrlsPerLibrary URL declarations',
        );
      }
    }
    final downloads = <String, Future<_LibraryBody>>{};
    for (final url in urls) {
      downloads.putIfAbsent(url, () => _download(pending, url));
    }
    // Download in parallel under a shared concurrency gate. Preserve map order
    // and repeated declarations: deduplicating fetches must not skip execution.
    return Future.wait([
      for (final url in urls) downloads[url]!,
    ], eagerError: true);
  }

  Future<_LibraryBody> _download(_PendingLibrary pending, String url) async {
    try {
      return await _withDownloadSlot(pending, () async {
        return _downloadBody(pending, url).timeout(
          requestTimeout,
          onTimeout: () {
            final error = _failure(
              pending,
              JsLibraryFailureKind.timeout,
              'Library request timed out',
              url: url,
            );
            pending.failure ??= error;
            pending.cancellation.cancel('Library request timed out');
            throw error;
          },
        );
      });
    } catch (error) {
      _assertCurrent(pending);
      final failure =
          pending.failure ??
          (error is JsLibraryLoadException
              ? error
              : _failure(
                  pending,
                  JsLibraryFailureKind.download,
                  'Library download failed',
                  url: url,
                ));
      pending.failure = failure;
      pending.cancellation.cancel('Library preparation failed');
      throw failure;
    }
  }

  Future<_LibraryBody> _downloadBody(
    _PendingLibrary pending,
    String url,
  ) async {
    final response = await _dio.get<ResponseBody>(
      url,
      options: Options(
        responseType: ResponseType.stream,
        validateStatus: (_) => true,
        followRedirects: true,
        maxRedirects: 5,
      ),
      cancelToken: pending.cancellation,
    );
    _assertCurrent(pending);
    final body = response.data;
    if ((response.statusCode ?? 0) < 200 ||
        (response.statusCode ?? 0) >= 300 ||
        body == null) {
      if (body != null) await body.stream.listen((_) {}).cancel();
      throw _failure(
        pending,
        JsLibraryFailureKind.download,
        'HTTP ${response.statusCode ?? 'unknown'}',
        url: url,
      );
    }
    final declaredSize = int.tryParse(
      response.headers.value(Headers.contentLengthHeader) ?? '',
    );
    if (declaredSize != null && declaredSize > maxBytesPerScript) {
      // Cancelling a stream subscription closes the response immediately,
      // rather than draining an arbitrarily large error or oversized body.
      await body.stream.listen((_) {}).cancel();
      throw _failure(
        pending,
        JsLibraryFailureKind.limit,
        'Library script exceeds $maxBytesPerScript bytes',
        url: url,
      );
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in body.stream) {
      _assertCurrent(pending);
      pending.downloadedBytes += chunk.length;
      if (bytes.length + chunk.length > maxBytesPerScript ||
          pending.downloadedBytes > maxBytesPerLibrary) {
        throw _failure(
          pending,
          JsLibraryFailureKind.limit,
          'Library byte limit exceeded',
          url: url,
        );
      }
      bytes.add(chunk);
    }
    final data = bytes.takeBytes();
    var script = utf8.decode(data, allowMalformed: true);
    if (script.startsWith('\uFEFF')) script = script.substring(1);
    return _LibraryBody(script, sha256.convert(data).toString(), data.length);
  }

  Future<T> _withDownloadSlot<T>(
    _PendingLibrary pending,
    Future<T> Function() action,
  ) async {
    try {
      while (_activeDownloads >= maxConcurrentDownloads) {
        final ready = Completer<void>();
        _downloadQueue.addLast(ready);
        try {
          await Future.any<void>([
            ready.future,
            pending.cancellation.whenCancel.then<void>((_) {
              throw pending.failure ??
                  _failure(
                    pending,
                    JsLibraryFailureKind.cancelled,
                    'Preparation cancelled',
                  );
            }),
          ]);
        } finally {
          _downloadQueue.remove(ready);
        }
      }
      _assertCurrent(pending);
      if (pending.cancellation.isCancelled) {
        throw pending.failure ??
            _failure(
              pending,
              JsLibraryFailureKind.cancelled,
              'Preparation cancelled',
            );
      }
    } catch (_) {
      // A woken waiter may be invalidated before it claims the free slot.
      // Relay that vacancy rather than leaving later waiters asleep forever.
      _wakeDownloadWaiter();
      rethrow;
    }
    _activeDownloads++;
    try {
      return await action();
    } finally {
      _activeDownloads--;
      _wakeDownloadWaiter();
    }
  }

  void _wakeDownloadWaiter() {
    if (_activeDownloads < maxConcurrentDownloads &&
        _downloadQueue.isNotEmpty) {
      _downloadQueue.removeFirst().complete();
    }
  }

  void _assertCurrent(_PendingLibrary pending) {
    if (!identical(_states[pending.state.sourceKey], pending.state)) {
      throw _failure(
        pending,
        JsLibraryFailureKind.stale,
        'Library declaration was edited or invalidated',
      );
    }
    final error = pending.failure;
    if (error != null) throw error;
  }

  JsLibraryLoadException _failure(
    _PendingLibrary pending,
    JsLibraryFailureKind kind,
    String message, {
    String? url,
  }) =>
      JsLibraryLoadException(kind, pending.state.sourceKey, message, url: url);

  void _publish(PreparedJsLibrary prepared, int bytes) {
    if (bytes > maxCacheBytes) return;
    _cache[prepared.sourceKey] = _CachedLibrary(prepared, bytes);
    _cacheBytes += bytes;
    while (_cache.length > maxCachedLibraries || _cacheBytes > maxCacheBytes) {
      final evicted = _cache.remove(_cache.keys.first)!;
      _cacheBytes -= evicted.bytes;
      final state = _states[evicted.value.sourceKey];
      if (state != null) _releaseUnusedState(state);
    }
  }

  void _releaseUnusedState(_LibraryState state) {
    if (!_cache.containsKey(state.sourceKey) &&
        !_pending.containsKey(state.generation) &&
        identical(_states[state.sourceKey], state)) {
      _states.remove(state.sourceKey);
    }
  }

  /// Invalidates synchronously; old asynchronous completions cannot publish.
  /// Active runtime leases are retired by the runtime's own lifetime contract.
  void invalidate(String sourceKey) {
    _states.remove(sourceKey);
    final cached = _cache.remove(sourceKey);
    if (cached != null) _cacheBytes -= cached.bytes;
    for (final pending in _pending.values) {
      if (pending.state.sourceKey != sourceKey) continue;
      pending.failure = _failure(
        pending,
        JsLibraryFailureKind.stale,
        'Library declaration was edited or invalidated',
      );
      pending.cancellation.cancel('Library declaration changed');
    }
    JsRuntime.invalidateLibrarySource(sourceKey);
  }

  /// DAO writes unrelated to jsLib do not discard a warm library.
  void invalidateIfChanged(String sourceKey, String? jsLib) {
    final current = _states[sourceKey];
    if (current == null) return;
    if (jsLib != null &&
        (_cache[sourceKey]?.value.libraryText == jsLib ||
            _pending[current.generation]?.libraryText == jsLib)) {
      return;
    }
    if (jsLib == null ||
        jsLib.trim().isEmpty ||
        sha256.convert(utf8.encode(jsLib)).toString() != current.fingerprint) {
      invalidate(sourceKey);
    }
  }

  void invalidateAll() {
    final sources = <String>{
      ..._states.keys,
      for (final pending in _pending.values) pending.state.sourceKey,
    };
    for (final sourceKey in sources) {
      invalidate(sourceKey);
    }
    JsRuntime.invalidateAllLibraries();
  }

  void resetForTesting() {
    invalidateAll();
  }
}
