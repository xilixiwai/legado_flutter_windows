import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/source_js_library_loader.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

typedef _ResponseHandler =
    FutureOr<ResponseBody> Function(
      RequestOptions request,
      Future<void>? cancellation,
    );

class _Adapter implements HttpClientAdapter {
  final _ResponseHandler handler;
  final List<RequestOptions> requests = [];

  _Adapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options, cancelFuture);
  }

  @override
  void close({bool force = false}) {}
}

Matcher _failure(JsLibraryFailureKind kind) => isA<JsLibraryLoadException>()
    .having((error) => error.kind, 'failure kind', kind);

void main() {
  late List<SourceJsLibraryLoader> loaders;
  late List<Dio> clients;

  setUp(() {
    loaders = [];
    clients = [];
  });

  tearDown(() {
    for (final loader in loaders) {
      loader.resetForTesting();
    }
    for (final client in clients) {
      client.close(force: true);
    }
    SourceCookieStore.replaceAll({});
    SourceLoginHeaderStore.replaceAll({});
  });

  SourceJsLibraryLoader create(
    _Adapter adapter, {
    int maxCachedLibraries = 16,
    int maxCacheBytes = 16 * 1024 * 1024,
    int maxUrlsPerLibrary = 16,
    int maxBytesPerScript = 2 * 1024 * 1024,
    int maxBytesPerLibrary = 8 * 1024 * 1024,
    int maxConcurrentDownloads = 4,
    Duration requestTimeout = const Duration(seconds: 5),
  }) {
    final dio = Dio()..httpClientAdapter = adapter;
    clients.add(dio);
    final loader = SourceJsLibraryLoader(
      dio: dio,
      maxCachedLibraries: maxCachedLibraries,
      maxCacheBytes: maxCacheBytes,
      maxUrlsPerLibrary: maxUrlsPerLibrary,
      maxBytesPerScript: maxBytesPerScript,
      maxBytesPerLibrary: maxBytesPerLibrary,
      maxConcurrentDownloads: maxConcurrentDownloads,
      requestTimeout: requestTimeout,
    );
    loaders.add(loader);
    return loader;
  }

  group('source JS library preparation', () {
    test(
      'empty and inline declarations do not perform HTTP requests',
      () async {
        final adapter = _Adapter(
          (_, _) => ResponseBody.fromString('wrong', 200),
        );
        final loader = create(adapter);
        expect(await loader.prepare('source', null), isNull);
        expect(await loader.prepare('source', ' \n '), isNull);

        const script = 'var value = 1; function helper() { return value; }';
        final prepared = (await loader.prepare('source', script))!;
        expect(prepared.scripts, [script]);
        expect(prepared.libraryText, script);
        expect(prepared.resolvedBodyHashes, [
          sha256.convert(utf8.encode(script)).toString(),
        ]);
        expect(adapter.requests, isEmpty);
        expect(
          identical(prepared, await loader.prepare('source', script)),
          isTrue,
        );
      },
    );

    test(
      'map order survives parallel downloads and duplicate URL entries',
      () async {
        final firstStarted = Completer<void>();
        final releaseFirst = Completer<void>();
        final adapter = _Adapter((request, _) async {
          if (request.uri.path == '/first.js') {
            firstStarted.complete();
            await releaseFirst.future;
            return ResponseBody.fromString('var first = 1;', 200);
          }
          releaseFirst.complete();
          return ResponseBody.fromString('var second = first + 1;', 200);
        });
        final loader = create(adapter);
        final future = loader.prepare(
          'source',
          json.encode({
            'first': 'https://library.invalid/first.js',
            'relative': '/ignored.js',
            'file': 'file:///ignored.js',
            'other': 7,
            'second': 'https://library.invalid/second.js',
            'first-again': 'https://library.invalid/first.js',
          }),
        );
        await firstStarted.future;
        final prepared = (await future)!;
        expect(prepared.scripts, [
          'var first = 1;',
          'var second = first + 1;',
          'var first = 1;',
        ]);
        expect(adapter.requests, hasLength(2));
        expect(prepared.resolvedBodyHashes[0], prepared.resolvedBodyHashes[2]);
      },
    );

    test(
      'concurrent identical requests share preparation and warm results',
      () async {
        final entered = Completer<void>();
        final release = Completer<void>();
        final adapter = _Adapter((_, _) async {
          entered.complete();
          await release.future;
          return ResponseBody.fromString('function helper() {}', 200);
        });
        final loader = create(adapter);
        const spec = '{"lib":"https://library.invalid/shared.js"}';
        final first = loader.prepare('source', spec);
        final second = loader.prepare('source', spec);
        await entered.future;
        release.complete();
        final values = await Future.wait([first, second]);
        expect(identical(values[0], values[1]), isTrue);
        expect(
          identical(values[0], await loader.prepare('source', spec)),
          isTrue,
        );
        expect(adapter.requests, hasLength(1));
      },
    );

    test('source identities isolate prepared state and cache keys', () async {
      final loader = create(
        _Adapter((_, _) => ResponseBody.fromString('', 200)),
      );
      final first = (await loader.prepare('first', 'var count = 0;'))!;
      final second = (await loader.prepare('second', 'var count = 0;'))!;
      expect(first.cacheKey, isNot(second.cacheKey));
      expect(first.sourceKey, 'first');
      expect(second.sourceKey, 'second');
      expect(() => first.scripts.add('wrong'), throwsUnsupportedError);
    });

    test(
      'library requests do not inherit source login headers or cookies',
      () async {
        SourceCookieStore.save(
          'library.invalid',
          'secret=private',
          persist: false,
        );
        SourceLoginHeaderStore.saveInMemory('https://library.invalid', {
          'Authorization': 'Bearer private',
        });
        final adapter = _Adapter(
          (_, _) => ResponseBody.fromString('var ready = 1;', 200),
        );
        final loader = create(adapter);
        await loader.prepare(
          'https://library.invalid',
          '{"lib":"https://library.invalid/helper.js"}',
        );
        final headers = adapter.requests.single.headers.map(
          (key, value) => MapEntry(key.toLowerCase(), value),
        );
        expect(headers.containsKey('authorization'), isFalse);
        expect(headers.containsKey('cookie'), isFalse);
      },
    );

    test(
      'failed downloads are not cached and a later request retries',
      () async {
        var attempts = 0;
        final adapter = _Adapter((_, _) {
          attempts++;
          return ResponseBody.fromString(
            'var ready = 1;',
            attempts == 1 ? 503 : 200,
          );
        });
        final loader = create(adapter);
        const spec = '{"lib":"https://library.invalid/retry.js"}';
        await expectLater(
          loader.prepare('source', spec),
          throwsA(_failure(JsLibraryFailureKind.download)),
        );
        expect((await loader.prepare('source', spec))!.scripts, [
          'var ready = 1;',
        ]);
        expect(attempts, 2);
      },
    );

    test(
      'editing an in-flight declaration rejects its old completion',
      () async {
        final entered = Completer<void>();
        final release = Completer<void>();
        final adapter = _Adapter((_, _) async {
          entered.complete();
          await release.future;
          return ResponseBody.fromString('var obsolete = true;', 200);
        });
        final loader = create(adapter);
        final obsolete = loader.prepare(
          'source',
          '{"lib":"https://library.invalid/old.js"}',
        );
        final rejection = expectLater(
          obsolete,
          throwsA(_failure(JsLibraryFailureKind.stale)),
        );
        await entered.future;
        final current = (await loader.prepare(
          'source',
          'var current = true;',
        ))!;
        release.complete();
        await rejection;
        expect(
          identical(
            current,
            await loader.prepare('source', current.libraryText),
          ),
          isTrue,
        );
      },
    );

    test(
      'explicit invalidation rejects pending work and allows retry',
      () async {
        final entered = Completer<void>();
        final release = Completer<void>();
        var attempts = 0;
        final adapter = _Adapter((_, _) async {
          attempts++;
          if (attempts == 1) {
            entered.complete();
            await release.future;
          }
          return ResponseBody.fromString('var ready = true;', 200);
        });
        final loader = create(adapter);
        const spec = '{"lib":"https://library.invalid/refresh.js"}';
        final obsolete = loader.prepare('source', spec);
        final rejection = expectLater(
          obsolete,
          throwsA(_failure(JsLibraryFailureKind.stale)),
        );
        await entered.future;
        loader.invalidate('source');
        final current = (await loader.prepare('source', spec))!;
        release.complete();
        await rejection;
        expect(current.scripts, ['var ready = true;']);
        expect(attempts, 2);
      },
    );

    test(
      'unrelated source saves preserve warm state and removed libraries clear it',
      () async {
        final loader = create(
          _Adapter((_, _) => ResponseBody.fromString('', 200)),
        );
        const script = 'var ready = true;';
        final prepared = (await loader.prepare('source', script))!;
        loader.invalidateIfChanged('source', script);
        expect(
          identical(prepared, await loader.prepare('source', script)),
          isTrue,
        );
        loader.invalidateIfChanged('source', '');
        final reloaded = (await loader.prepare('source', script))!;
        expect(reloaded.cacheKey, isNot(prepared.cacheKey));
        loader.invalidateAll();
        expect(
          (await loader.prepare('source', script))!.cacheKey,
          isNot(reloaded.cacheKey),
        );
      },
    );

    test(
      'one cancelled waiter does not cancel another shared caller',
      () async {
        final entered = Completer<void>();
        final release = Completer<void>();
        final adapter = _Adapter((_, _) async {
          entered.complete();
          await release.future;
          return ResponseBody.fromString('var ready = true;', 200);
        });
        final loader = create(adapter);
        const spec = '{"lib":"https://library.invalid/cancel.js"}';
        final cancellation = CancelToken();
        final first = loader.prepare('source', spec, cancelToken: cancellation);
        final second = loader.prepare('source', spec);
        final rejection = expectLater(
          first,
          throwsA(_failure(JsLibraryFailureKind.cancelled)),
        );
        await entered.future;
        cancellation.cancel();
        await rejection;
        release.complete();
        expect((await second)!.scripts, ['var ready = true;']);
        expect(adapter.requests, hasLength(1));
      },
    );

    test('a cancelled sole caller never publishes a reusable result', () async {
      final entered = Completer<void>();
      final release = Completer<void>();
      var attempts = 0;
      final adapter = _Adapter((_, _) async {
        if (++attempts == 1) {
          entered.complete();
          await release.future;
        }
        return ResponseBody.fromString('var ready = true;', 200);
      });
      final loader = create(adapter);
      const spec = '{"lib":"https://library.invalid/sole.js"}';
      final cancellation = CancelToken();
      final first = loader.prepare('source', spec, cancelToken: cancellation);
      final rejection = expectLater(
        first,
        throwsA(_failure(JsLibraryFailureKind.cancelled)),
      );
      await entered.future;
      cancellation.cancel();
      await rejection;
      release.complete();
      // Retiring the cancelled operation need not finish before a retry starts.
      expect((await loader.prepare('source', spec))!.scripts, [
        'var ready = true;',
      ]);
      expect(attempts, 2);
    });

    test(
      'an invalidated granted waiter relays its vacant slot to the next caller',
      () async {
        final firstStarted = Completer<void>();
        final releaseFirst = Completer<void>();
        final adapter = _Adapter((request, _) async {
          if (request.uri.path == '/first.js') {
            firstStarted.complete();
            await releaseFirst.future;
          }
          return ResponseBody.fromString('var ready = true;', 200);
        });
        final loader = create(adapter, maxConcurrentDownloads: 1);
        final first = loader.prepare(
          'first',
          '{"lib":"https://library.invalid/first.js"}',
        );
        await firstStarted.future;

        // Pause only the second caller's continuations. The first can release
        // its slot and grant it to the second before that caller resumes.
        // This fixes the race ordering without sleeping or adding a loader hook.
        var pauseSecond = true;
        final heldMicrotasks = <void Function()>[];
        final secondZone = Zone.current.fork(
          specification: ZoneSpecification(
            scheduleMicrotask: (self, parent, zone, callback) {
              if (pauseSecond) {
                heldMicrotasks.add(
                  () => parent.scheduleMicrotask(zone, callback),
                );
              } else {
                parent.scheduleMicrotask(zone, callback);
              }
            },
          ),
        );
        final second = secondZone.run(
          () => loader.prepare(
            'second',
            '{"lib":"https://library.invalid/second.js"}',
          ),
        );
        final secondRejected = expectLater(
          second,
          throwsA(_failure(JsLibraryFailureKind.stale)),
        );
        final third = loader.prepare(
          'third',
          '{"lib":"https://library.invalid/third.js"}',
        );
        try {
          releaseFirst.complete();
          await first;
          expect(heldMicrotasks, isNotEmpty);
          expect(adapter.requests.map((request) => request.uri.path), [
            '/first.js',
          ]);
          // Invalidating cancels the second operation synchronously, after its
          // wakeup but before it claims the slot. No further active download
          // remains that could otherwise wake the third caller.
          loader.invalidate('second');
        } finally {
          pauseSecond = false;
          final resume = List<void Function()>.of(heldMicrotasks);
          heldMicrotasks.clear();
          for (final schedule in resume) {
            schedule();
          }
        }
        await secondRejected;
        expect((await third.timeout(const Duration(seconds: 2)))!.scripts, [
          'var ready = true;',
        ]);
        expect(adapter.requests.map((request) => request.uri.path), [
          '/first.js',
          '/third.js',
        ]);
      },
    );

    test('LRU capacity evicts the least recently used library', () async {
      final loader = create(
        _Adapter((_, _) => ResponseBody.fromString('', 200)),
        maxCachedLibraries: 2,
      );
      final first = (await loader.prepare('first', 'var first = 1;'))!;
      final second = (await loader.prepare('second', 'var second = 1;'))!;
      await loader.prepare('first', first.libraryText);
      await loader.prepare('third', 'var third = 1;');
      expect(
        identical(first, await loader.prepare('first', first.libraryText)),
        isTrue,
      );
      expect(
        (await loader.prepare('second', second.libraryText))!.cacheKey,
        isNot(second.cacheKey),
      );
    });

    test(
      'byte budget bounds retained libraries without rejecting a valid uncached result',
      () async {
        final loader = create(
          _Adapter((_, _) => ResponseBody.fromString('', 200)),
          maxCacheBytes: 8,
        );
        final first = (await loader.prepare('source', 'var ready = 1;'))!;
        final second = (await loader.prepare('source', 'var ready = 1;'))!;
        expect(first.scripts, ['var ready = 1;']);
        expect(second.cacheKey, isNot(first.cacheKey));
      },
    );

    test(
      'malformed JSON maps fail instead of becoming executable inline code',
      () async {
        final loader = create(
          _Adapter((_, _) => ResponseBody.fromString('', 200)),
        );
        await expectLater(
          loader.prepare('source', '{"lib":}'),
          throwsA(_failure(JsLibraryFailureKind.invalidDeclaration)),
        );
        expect(
          (await loader.prepare('source', 'var recovered = 1;'))!.scripts,
          ['var recovered = 1;'],
        );
      },
    );

    test(
      'URL count and actual streamed bytes enforce explicit limits',
      () async {
        final adapter = _Adapter(
          (_, _) => ResponseBody.fromString('123456789', 200),
        );
        final loader = create(
          adapter,
          maxUrlsPerLibrary: 1,
          maxBytesPerScript: 8,
        );
        await expectLater(
          loader.prepare(
            'source',
            '{"a":"https://library.invalid/a","b":"https://library.invalid/b"}',
          ),
          throwsA(_failure(JsLibraryFailureKind.limit)),
        );
        expect(adapter.requests, isEmpty);
        await expectLater(
          loader.prepare('source', '{"a":"https://library.invalid/a"}'),
          throwsA(_failure(JsLibraryFailureKind.limit)),
        );
        await expectLater(
          loader.prepare('source', '123456789'),
          throwsA(_failure(JsLibraryFailureKind.limit)),
        );
      },
    );

    test('combined scripts cannot exceed a library byte budget', () async {
      final adapter = _Adapter(
        (_, _) => ResponseBody.fromString('x' * 150, 200),
      );
      final loader = create(
        adapter,
        maxBytesPerScript: 160,
        maxBytesPerLibrary: 200,
      );
      await expectLater(
        loader.prepare(
          'source',
          '{"a":"https://library.invalid/a","b":"https://library.invalid/b"}',
        ),
        throwsA(_failure(JsLibraryFailureKind.limit)),
      );
    });

    test(
      'declared oversized bodies cancel their response subscription',
      () async {
        final cancelled = Completer<void>();
        final body = StreamController<Uint8List>(
          onCancel: () {
            cancelled.complete();
          },
        );
        final adapter = _Adapter(
          (_, _) => ResponseBody(
            body.stream,
            200,
            headers: {
              Headers.contentLengthHeader: ['999'],
            },
          ),
        );
        final loader = create(adapter, maxBytesPerScript: 8);
        await expectLater(
          loader.prepare('source', '{"a":"https://library.invalid/a"}'),
          throwsA(_failure(JsLibraryFailureKind.limit)),
        );
        // Dio propagates CancelToken to the upstream subscription in a
        // microtask; wait for the observed cancellation, not a timer delay.
        await cancelled.future.timeout(const Duration(seconds: 1));
        await body.close();
      },
    );

    test(
      'a hanging request times out without poisoning the next request',
      () async {
        var attempts = 0;
        final adapter = _Adapter((_, cancellation) async {
          if (++attempts == 1) {
            await cancellation;
          }
          return ResponseBody.fromString('var ready = true;', 200);
        });
        final loader = create(
          adapter,
          requestTimeout: const Duration(milliseconds: 30),
        );
        const spec = '{"lib":"https://library.invalid/timeout.js"}';
        await expectLater(
          loader.prepare('source', spec),
          throwsA(_failure(JsLibraryFailureKind.timeout)),
        );
        expect((await loader.prepare('source', spec))!.scripts, [
          'var ready = true;',
        ]);
      },
    );

    test(
      'all preparations share one bounded download concurrency gate',
      () async {
        final firstBatch = Completer<void>();
        final release = Completer<void>();
        var active = 0;
        var peak = 0;
        final adapter = _Adapter((_, _) async {
          active++;
          if (active > peak) peak = active;
          if (active == 2 && !firstBatch.isCompleted) firstBatch.complete();
          await release.future;
          active--;
          return ResponseBody.fromString('var ready = true;', 200);
        });
        final loader = create(adapter, maxConcurrentDownloads: 2);
        final pending = [
          for (var index = 0; index < 6; index++)
            loader.prepare(
              'source-$index',
              '{"lib":"https://library.invalid/$index.js"}',
            ),
        ];
        await firstBatch.future;
        expect(adapter.requests, hasLength(2));
        release.complete();
        await Future.wait(pending);
        expect(peak, 2);
        expect(adapter.requests, hasLength(6));
      },
    );
  });
}
