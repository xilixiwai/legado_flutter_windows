import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/dao/cookie_dao.dart';
import 'package:legado_windows/data/database/app_database.dart'
    show AppDatabase, BookSourcesCompanion, CookiesCompanion;
import 'package:legado_windows/model/dio_helper.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';
import 'package:legado_windows/utils/source_login_header_store.dart';

const _timeout = Duration(seconds: 5);
const _host = 'shared.example.test';
const _url = 'https://$_host/book';
const _aOnly = 'a-only.example.test';
const _bOnly = 'b-only.example.test';
const _cookiesA = {_host: 'session=A; keep=A', _aOnly: 'private=A'};
const _cookiesB = {_host: 'session=B; keep=B', _bOnly: 'private=B'};

/// Pauses a real SQL result before it reaches its awaiting caller.
class _SelectGate extends QueryInterceptor {
  _SelectGate(this.matches);

  final bool Function(String statement, List<Object?> args) matches;
  final entered = Completer<void>();
  final released = Completer<void>();
  final returned = Completer<void>();
  bool armed = false;
  bool _used = false;

  void release() {
    if (!released.isCompleted) released.complete();
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    final rows = await executor.runSelect(statement, args);
    if (armed && !_used && matches(statement, args)) {
      _used = true;
      entered.complete();
      await released.future;
      returned.complete();
    }
    return rows;
  }
}

class _DelayedResponse implements HttpClientAdapter {
  _DelayedResponse({required this.status, required this.setCookies});

  final int status;
  final List<String> setCookies;
  final entered = Completer<RequestOptions>();
  final _released = Completer<void>();

  void release() {
    if (!_released.isCompleted) _released.complete();
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    entered.complete(options);
    await _released.future;
    return ResponseBody.fromString(
      'synthetic response',
      status,
      headers: {'set-cookie': setCookies},
    );
  }

  @override
  void close({bool force = false}) => release();
}

class _ImmediateResponse implements HttpClientAdapter {
  _ImmediateResponse(this.setCookie);

  final String setCookie;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      'synthetic response',
      200,
      headers: {
        'set-cookie': [setCookie],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Library {
  _Library(this.marker, {this.gate}) {
    final executor = NativeDatabase.memory();
    database = AppDatabase.forTesting(
      gate == null ? executor : executor.interceptWith(gate!),
    );
  }

  final String marker;
  final _SelectGate? gate;
  late final AppDatabase database;
  BookSourceProvider? provider;
  bool _closed = false;

  Future<void> seed(Map<String, String> cookies) async {
    for (final entry in cookies.entries) {
      await database
          .into(database.cookies)
          .insert(
            CookiesCompanion.insert(
              host: entry.key,
              cookie: Value(entry.value),
            ),
          );
    }
    // A real source is loaded too. Its host is independent of the cookie
    // under test, so the normal empty login-header state cannot delete it.
    await database
        .into(database.bookSources)
        .insert(
          BookSourcesCompanion.insert(
            bookSourceUrl: 'https://catalog-$marker.example.test',
            bookSourceName: marker,
          ),
        );
  }

  void start() {
    provider = BookSourceProvider(database);
  }

  Future<void> ready(Map<String, String> cookies) async {
    await _waitFor(
      () =>
          provider != null &&
          !provider!.isLoading &&
          provider!.allSources.length == 1 &&
          provider!.allSources.single.bookSourceName == marker &&
          cookies.entries.every(
            (entry) =>
                SourceCookieStore.cookieForUrl('https://${entry.key}/') ==
                entry.value,
          ),
      'library $marker sources and cookies initialized',
    );
    await drain();
  }

  Future<Map<String, String>> savedCookies() async => {
    for (final row in await CookieDao(database).getAllCookies())
      row.host: row.cookie,
  };

  Future<void> drain() async {
    // Cookie persistence first reads the existing row, then writes it. A SQL
    // barrier and an event turn cover both stages and cache access touches.
    for (var i = 0; i < 4; i++) {
      await Future<void>.delayed(Duration.zero);
      await database.customSelect('SELECT 1').get().timeout(_timeout);
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    gate?.release();
    final currentProvider = provider;
    try {
      if (currentProvider != null) {
        await _waitFor(
          () => !currentProvider.isLoading,
          'library $marker source load settled before dispose',
        );
      }
      await drain();
    } finally {
      try {
        currentProvider?.dispose();
      } finally {
        await database.close().timeout(_timeout);
      }
    }
  }
}

Future<void> _cleanup({
  Future<dynamic>? pending,
  Dio? dio,
  List<_Library> libraries = const [],
}) async {
  Object? firstError;
  StackTrace? firstStack;
  try {
    if (pending != null) await pending.timeout(_timeout);
  } catch (error, stack) {
    firstError = error;
    firstStack = stack;
  }
  try {
    dio?.close(force: true);
  } catch (error, stack) {
    firstError ??= error;
    firstStack ??= stack;
  }
  for (final library in libraries) {
    try {
      await library.close();
    } catch (error, stack) {
      firstError ??= error;
      firstStack ??= stack;
    }
  }
  if (firstError != null) {
    Error.throwWithStackTrace(firstError, firstStack!);
  }
}

String _normalizedSql(String statement) =>
    statement.toLowerCase().replaceAll('"', '');

Future<void> _waitFor(bool Function() ready, String description) async {
  final watch = Stopwatch()..start();
  while (!ready() && watch.elapsed < _timeout) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(ready(), isTrue, reason: description);
}

String? _requestCookie(RequestOptions request) {
  for (final entry in request.headers.entries) {
    if (entry.key.toLowerCase() == 'cookie') return entry.value.toString();
  }
  return null;
}

Future<int?> _responseStatus(Future<Response<dynamic>> request) async {
  try {
    return (await request).statusCode;
  } on DioException catch (error) {
    if (error.response == null) rethrow;
    return error.response!.statusCode;
  }
}

void _expectCurrentCookies(Map<String, String> expected) {
  for (final host in {_host, _aOnly, _bOnly, ...expected.keys}) {
    expect(
      SourceCookieStore.cookieForUrl('https://$host/'),
      expected[host],
      reason: 'active memory cookie for $host',
    );
  }
}

void main() {
  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    SourceCookieStore.reset();
    SourceLoginHeaderStore.replaceAll({});
  });

  tearDown(() {
    SourceCookieStore.reset();
    SourceLoginHeaderStore.replaceAll({});
  });

  for (final scenario in [
    (
      name: 'successful merge',
      status: 200,
      cookies: ['session=A-late; Path=/'],
    ),
    (
      name: 'error response merge',
      status: 403,
      cookies: ['challenge=A; Path=/'],
    ),
    (
      name: 'last-cookie deletion',
      status: 200,
      cookies: ['session=; Max-Age=0; Path=/', 'keep=; Max-Age=0; Path=/'],
    ),
  ]) {
    test(
      'late A HTTP ${scenario.name} cannot change B memory or database',
      () async {
        final a = _Library('A');
        final b = _Library('B');
        final adapter = _DelayedResponse(
          status: scenario.status,
          setCookies: scenario.cookies,
        );
        Dio? dio;
        Future<int?>? pending;
        try {
          await a.seed(_cookiesA);
          await b.seed(_cookiesB);
          a.start();
          await a.ready(_cookiesA);
          dio = DioHelper.create()..httpClientAdapter = adapter;
          pending = _responseStatus(dio.get<dynamic>(_url));
          final sent = await adapter.entered.future.timeout(_timeout);
          expect(_requestCookie(sent), _cookiesA[_host]);

          b.start();
          await b.ready(_cookiesB);
          final before = await b.savedCookies();
          expect(before, _cookiesB);
          _expectCurrentCookies(_cookiesB);

          adapter.release();
          expect(await pending.timeout(_timeout), scenario.status);
          await a.drain();
          await b.drain();

          _expectCurrentCookies(_cookiesB);
          expect(await b.savedCookies(), before);
          expect(await a.savedCookies(), _cookiesA);
        } finally {
          adapter.release();
          await _cleanup(pending: pending, dio: dio, libraries: [a, b]);
        }
      },
    );
  }

  test(
    'late A cookie initialization cannot replace initialized B cookies',
    () async {
      final gate = _SelectGate(
        (statement, _) => _normalizedSql(statement).contains('from cookies'),
      );
      final a = _Library('A', gate: gate);
      final b = _Library('B');
      try {
        await a.seed(_cookiesA);
        await b.seed(_cookiesB);
        gate.armed = true;
        a.start();
        await gate.entered.future.timeout(_timeout);
        b.start();
        await b.ready(_cookiesB);
        final before = await b.savedCookies();

        gate.release();
        await gate.returned.future.timeout(_timeout);
        await a.drain();
        await b.drain();

        _expectCurrentCookies(_cookiesB);
        expect(await b.savedCookies(), before);
        expect(await a.savedCookies(), _cookiesA);
      } finally {
        gate.release();
        await _cleanup(libraries: [a, b]);
      }
    },
  );

  for (final hasCookie in [false, true]) {
    test(
      'late A ${hasCookie ? 'Cookie' : 'empty'} login header cannot modify B',
      () async {
        const sourceUrl = 'https://$_host/source';
        final key = SourceLoginHeaderStore.cacheKey(sourceUrl);
        final gate = _SelectGate(
          (statement, args) =>
              _normalizedSql(statement).contains('from caches') &&
              args.contains(key),
        );
        final a = _Library('A', gate: gate);
        final b = _Library('B');
        Future<Map<String, String>>? pending;
        try {
          await a.seed(_cookiesA);
          await b.seed(_cookiesB);
          if (hasCookie) {
            await CacheDao(a.database).saveCache(
              key,
              jsonEncode({'Cookie': 'session=A-late', 'X-Library': 'A'}),
              0,
            );
          }
          a.start();
          await a.ready(_cookiesA);
          gate.armed = true;
          pending = SourceLoginHeaderStore.load(
            CacheDao(a.database),
            sourceUrl,
          );
          await gate.entered.future.timeout(_timeout);

          b.start();
          await b.ready(_cookiesB);
          SourceLoginHeaderStore.saveInMemory(sourceUrl, {
            'Cookie': _cookiesB[_host]!,
            'X-Library': 'B',
          });
          await b.drain();
          final before = await b.savedCookies();

          gate.release();
          await pending.timeout(_timeout);
          await a.drain();
          await b.drain();

          _expectCurrentCookies(_cookiesB);
          expect(await b.savedCookies(), before);
          expect(SourceLoginHeaderStore.headersForUrl(_url), {
            'Cookie': _cookiesB[_host]!,
            'X-Library': 'B',
          });
        } finally {
          gate.release();
          await _cleanup(pending: pending, libraries: [a, b]);
        }
      },
    );
  }

  test(
    'old database DAO save and cleanup never synchronize into active B',
    () async {
      final a = _Library('A');
      final b = _Library('B');
      try {
        await a.seed(_cookiesA);
        await b.seed(_cookiesB);
        a.start();
        await a.ready(_cookiesA);
        final daoA = CookieDao(a.database);
        b.start();
        await b.ready(_cookiesB);

        for (final dao in [daoA, CookieDao(a.database)]) {
          await dao.saveCookie(_host, 'session=A-late');
          _expectCurrentCookies(_cookiesB);
          await dao.deleteCookie(_host);
          _expectCurrentCookies(_cookiesB);
          await dao.deleteAllCookies();
          _expectCurrentCookies(_cookiesB);
        }
        await a.drain();
        await b.drain();
        expect(await a.savedCookies(), isEmpty);
        expect(await b.savedCookies(), _cookiesB);
      } finally {
        await _cleanup(libraries: [a, b]);
      }
    },
  );

  test(
    'owner reuse cannot reactivate an old access or revoke the new generation',
    () async {
      final ownerA = Object();
      final oldWrites = <String>[];
      final newWrites = <String>[];
      final a1 = SourceCookieStore.activate(
        owner: ownerA,
        save: (host, value) async => oldWrites.add('$host:$value'),
        delete: (host) async => oldWrites.add('delete:$host'),
      );
      a1.save(_host, 'generation=A1', persist: false);
      final b = SourceCookieStore.activate(owner: Object());
      b.save(_host, 'generation=B', persist: false);
      final a2 = SourceCookieStore.activate(
        owner: ownerA,
        save: (host, value) async => newWrites.add('$host:$value'),
        delete: (host) async => newWrites.add('delete:$host'),
      );
      a2.save(_host, 'generation=A2', persist: false);

      expect(a1.isActive, isFalse);
      expect(b.isActive, isFalse);
      expect(a2.isActive, isTrue);
      expect(a1.cookieForUrl(_url), isNull);
      expect(a1.getCookie(_url), isEmpty);
      a1.replaceAll({_host: 'late=replace'});
      a1.save(_host, 'late=save');
      a1.merge(_host, 'late=merge');
      a1.putCookie(_url, 'late', 'put');
      a1.remove(_host);
      a1.revoke();
      await Future<void>.delayed(Duration.zero);

      expect(a2.isActive, isTrue);
      expect(SourceCookieStore.cookieForUrl(_url), 'generation=A2');
      expect(oldWrites, isEmpty);
      expect(newWrites, isEmpty);
      a2.merge(_host, 'current=ok');
      await Future<void>.delayed(Duration.zero);
      expect(newWrites, ['$_host:generation=A2; current=ok']);
    },
  );

  test(
    'disposing the previous Provider cannot revoke the current library',
    () async {
      final a = _Library('A');
      final b = _Library('B');
      try {
        await a.seed(_cookiesA);
        await b.seed(_cookiesB);
        a.start();
        await a.ready(_cookiesA);
        final old = SourceCookieStore.capture();
        b.start();
        await b.ready(_cookiesB);
        final current = SourceCookieStore.capture();
        await a.close();

        expect(old.isActive, isFalse);
        expect(current.isActive, isTrue);
        current.merge(_host, 'after_dispose=B');
        await b.drain();
        expect(await b.savedCookies(), {
          ..._cookiesB,
          _host: '${_cookiesB[_host]}; after_dispose=B',
        });
      } finally {
        await _cleanup(libraries: [a, b]);
      }
    },
  );

  test(
    'an explicitly bound Dio session never borrows the next owner',
    () async {
      final a = _Library('A');
      final b = _Library('B');
      final adapter = _ImmediateResponse('session=A-late; Path=/');
      Dio? dio;
      try {
        await a.seed(_cookiesA);
        await b.seed(_cookiesB);
        a.start();
        await a.ready(_cookiesA);
        dio = DioHelper.create(cookieAccess: SourceCookieStore.capture())
          ..httpClientAdapter = adapter;
        b.start();
        await b.ready(_cookiesB);

        // Login headers can also contain Cookie, ahead of the Cookie jar path.
        SourceLoginHeaderStore.saveInMemory(_url, {
          'Cookie': _cookiesB[_host]!,
          'X-Library': 'B',
        });
        await b.drain();

        await dio.get<dynamic>(_url);
        await a.drain();
        await b.drain();
        expect(_requestCookie(adapter.requests.single), isNull);
        expect(
          adapter.requests.single.headers.containsKey('X-Library'),
          isFalse,
        );
        _expectCurrentCookies(_cookiesB);
        expect(await b.savedCookies(), _cookiesB);
        expect(await a.savedCookies(), _cookiesA);
      } finally {
        await _cleanup(dio: dio, libraries: [a, b]);
      }
    },
  );

  test(
    'shared Dio captures the new owner separately for each new request',
    () async {
      final a = _Library('A');
      final b = _Library('B');
      final adapterA = _ImmediateResponse('response=A; Path=/');
      final adapterB = _ImmediateResponse('response=B; Path=/');
      Dio? dio;
      try {
        await a.seed(_cookiesA);
        await b.seed(_cookiesB);
        a.start();
        await a.ready(_cookiesA);
        dio = DioHelper.create()..httpClientAdapter = adapterA;
        await dio.get<dynamic>(_url);
        await a.drain();
        expect(_requestCookie(adapterA.requests.single), _cookiesA[_host]);
        expect(await a.savedCookies(), {
          ..._cookiesA,
          _host: '${_cookiesA[_host]}; response=A',
        });

        b.start();
        await b.ready(_cookiesB);
        dio.httpClientAdapter = adapterB;
        await dio.get<dynamic>(_url);
        await b.drain();
        expect(_requestCookie(adapterB.requests.single), _cookiesB[_host]);
        final expected = {
          ..._cookiesB,
          _host: '${_cookiesB[_host]}; response=B',
        };
        _expectCurrentCookies(expected);
        expect(await b.savedCookies(), expected);
      } finally {
        await _cleanup(dio: dio, libraries: [a, b]);
      }
    },
  );

  test(
    'a request captures its owner before asynchronous interceptors run',
    () async {
      final ownerA = SourceCookieStore.activate(owner: Object());
      ownerA.save(_host, 'session=A', persist: false);
      final adapter = _ImmediateResponse('late=A; Path=/');
      final dio = DioHelper.create()..httpClientAdapter = adapter;
      Future<Response<dynamic>>? pending;
      try {
        pending = dio.get<dynamic>(_url);
        final ownerB = SourceCookieStore.activate(owner: Object());
        ownerB.save(_host, 'session=B', persist: false);
        await pending.timeout(_timeout);

        expect(_requestCookie(adapter.requests.single), isNot('session=B'));
        expect(ownerB.isActive, isTrue);
        expect(ownerB.cookieForUrl(_url), 'session=B');
      } finally {
        await _cleanup(pending: pending, dio: dio);
      }
    },
  );

  test(
    'current owner preserves normal read merge persistence and cleanup',
    () async {
      final library = _Library('single');
      try {
        await library.seed(_cookiesA);
        library.start();
        await library.ready(_cookiesA);
        final access = SourceCookieStore.capture();
        expect(access.isActive, isTrue);
        expect(access.getCookie(_url, 'session'), 'A');
        expect(
          access.cookieForUrl('https://child.$_host/chapter'),
          _cookiesA[_host],
        );

        access.merge(_host, 'session=fresh; token=2');
        access.putCookie(_url, 'keep', '');
        await library.drain();
        expect(await library.savedCookies(), {
          ..._cookiesA,
          _host: 'session=fresh; token=2',
        });
        access.save(_host, 'only=1');
        await library.drain();
        expect(access.getCookie(_url), 'only=1');
        access.putCookie(_url, 'only', '');
        await library.drain();
        expect(access.cookieForUrl(_url), isNull);
        expect(await library.savedCookies(), {_aOnly: 'private=A'});

        final dao = CookieDao(library.database);
        await dao.saveCookie(_host, 'direct=ok');
        expect(access.cookieForUrl(_url), 'direct=ok');
        await dao.deleteCookie(_host);
        expect(access.cookieForUrl(_url), isNull);
        await dao.deleteAllCookies();
        expect(access.cookieForUrl('https://$_aOnly/'), isNull);
        expect(await library.savedCookies(), isEmpty);
      } finally {
        await _cleanup(libraries: [library]);
      }
    },
  );
}
