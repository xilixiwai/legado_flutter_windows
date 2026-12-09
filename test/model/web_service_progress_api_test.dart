import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/model/web_service_book_binding.dart';
import 'package:legado_windows/model/web_service_reader_service.dart';

const _binding = WebServiceBookBinding(
  serverUrl: 'http://android.example:1122///',
  remoteBookUrl: '/storage/emulated/0/Books/本地 文本.epub',
  name: '书名',
  author: '作者',
  remoteOrigin: 'loc_book',
);
const _progress = WebServiceBookProgress(
  chapterIndex: 17,
  charPos: 123456,
  durChapterTime: 1800000000123,
  chapterTitle: '第十七章',
);

Map<String, dynamic> _remoteBook({
  String? url,
  String name = '书名',
  String author = '作者',
  WebServiceBookProgress progress = _progress,
}) => {
  'bookUrl': url ?? _binding.remoteBookUrl,
  'name': name,
  'author': author,
  ...progress.toRemoteJson(),
};

ResponseBody _json(dynamic body) => ResponseBody.fromString(
  jsonEncode(body),
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

ResponseBody _raw(String body, {String contentType = 'text/html'}) =>
    ResponseBody.fromString(
      body,
      200,
      headers: {
        Headers.contentTypeHeader: [contentType],
      },
    );

_Api _api(
  FutureOr<ResponseBody> Function(
    RequestOptions options,
    Future<void>? cancelFuture,
  )
  respond,
) {
  final adapter = _RecordingAdapter(respond);
  final dio = Dio()..httpClientAdapter = adapter;
  addTearDown(() => dio.close(force: true));
  return _Api(WebServiceReaderService(dio: dio), adapter);
}

void main() {
  group('fetchRemoteBookProgress', () {
    test(
      'raw remote URL outranks renamed metadata and a title match',
      () async {
        final api = _api(
          (_, _) => _json({
            'isSuccess': true,
            'data': [
              _remoteBook(
                url: 'https://other.example/same-title',
                progress: const WebServiceBookProgress(
                  chapterIndex: 1,
                  charPos: 2,
                  durChapterTime: 3,
                ),
              ),
              _remoteBook(name: '安卓端已重命名', author: '安卓端作者名已更改'),
            ],
          }),
        );

        expect(
          await api.service.fetchRemoteBookProgress(binding: _binding),
          _progress,
        );
        final request = api.adapter.requests.single.options;
        expect(request.method, 'GET');
        expect(request.uri.origin, 'http://android.example:1122');
        expect(request.uri.path, '/getBookshelf');
        expect(request.receiveTimeout, const Duration(milliseconds: 1200));
        expect(request.sendTimeout, const Duration(milliseconds: 1200));
      },
    );

    test('missing URL falls back to exact trimmed name and author', () async {
      final api = _api(
        (_, _) => _json({
          'result': [
            _remoteBook(
              url: 'https://new.example/id',
              name: ' 书名 ',
              author: ' 作者 ',
            ),
            _remoteBook(url: 'https://new.example/other', author: '不同作者'),
          ],
        }),
      );
      expect(
        await api.service.fetchRemoteBookProgress(
          binding: const WebServiceBookBinding(
            serverUrl: 'http://android.example:1122',
            remoteBookUrl: 'https://old.example/id',
            name: '  书名',
            author: '作者  ',
          ),
        ),
        _progress,
      );
    });

    test(
      'numeric string progress is parsed as character-based integers',
      () async {
        final api = _api(
          (_, _) => _json([
            {
              ..._remoteBook(),
              'durChapterIndex': '17',
              'durChapterPos': '123456',
              'durChapterTime': '1800000000123',
            },
          ]),
        );
        expect(
          await api.service.fetchRemoteBookProgress(binding: _binding),
          _progress,
        );
      },
    );

    final ambiguousBodies = <String, dynamic>{
      'duplicate exact URL': {
        'data': [_remoteBook(), _remoteBook(name: 'another name')],
      },
      'duplicate name and author': {
        'data': [
          _remoteBook(url: 'https://example.test/one'),
          _remoteBook(url: 'https://example.test/two'),
        ],
      },
      'unmatched author': {
        'data': [_remoteBook(url: 'https://example.test/one', author: '其他作者')],
      },
      'unmatched title': {
        'data': [_remoteBook(url: 'https://example.test/one', name: '另一本书')],
      },
      'empty shelf': {'data': []},
      'invalid list payload': {'data': 'not a shelf'},
      'null payload': null,
      'explicit ReturnData failure': {
        'isSuccess': false,
        'data': [_remoteBook()],
      },
      'malformed exact progress cannot fall through to another URL': {
        'data': [
          {..._remoteBook(), 'durChapterPos': -10},
          _remoteBook(url: 'https://example.test/different-book'),
        ],
      },
      'missing character position': {
        'data': [
          Map<String, dynamic>.from(_remoteBook())..remove('durChapterPos'),
        ],
      },
      'fractional chapter index': {
        'data': [
          {..._remoteBook(), 'durChapterIndex': 1.5},
        ],
      },
    };
    for (final entry in ambiguousBodies.entries) {
      test('${entry.key} silently returns null', () async {
        final api = _api((_, _) => _json(entry.value));
        expect(
          await api.service.fetchRemoteBookProgress(binding: _binding),
          isNull,
        );
      });
    }

    test(
      'empty binding name never matches an unnamed unrelated book',
      () async {
        final api = _api(
          (_, _) => _json([
            _remoteBook(
              url: 'https://example.test/other',
              name: '',
              author: '',
            ),
          ]),
        );
        expect(
          await api.service.fetchRemoteBookProgress(
            binding: const WebServiceBookBinding(
              serverUrl: 'http://android.example:1122',
              remoteBookUrl: 'https://example.test/missing',
            ),
          ),
          isNull,
        );
      },
    );

    for (final raw in ['<html>offline gateway</html>', 'not JSON']) {
      test('non-JSON $raw silently returns null', () async {
        final api = _api((_, _) => _raw(raw));
        expect(
          await api.service.fetchRemoteBookProgress(binding: _binding),
          isNull,
        );
      });
    }

    for (final failure in [
      DioExceptionType.connectionError,
      DioExceptionType.receiveTimeout,
    ]) {
      test('$failure silently returns null', () async {
        final api = _api((request, _) {
          throw DioException(requestOptions: request, type: failure);
        });
        expect(
          await api.service.fetchRemoteBookProgress(binding: _binding),
          isNull,
        );
      });
    }

    test('zero timeout does not start a request', () async {
      final api = _api(
        (_, _) => _json({
          'data': [_remoteBook()],
        }),
      );
      expect(
        await api.service.fetchRemoteBookProgress(
          binding: _binding,
          timeout: Duration.zero,
        ),
        isNull,
      );
      expect(api.adapter.requests, isEmpty);
    });

    testWidgets('20ms total deadline returns null and cancels hung transport', (
      tester,
    ) async {
      final gate = Completer<ResponseBody>();
      var cancelled = false;
      Future<void>? capturedCancellation;
      final api = _api((_, cancelFuture) {
        // This callback runs while pump owns a guarded async scope. Capture
        // evidence here and assert it below, outside that callback's zone.
        capturedCancellation = cancelFuture;
        unawaited(
          cancelFuture?.then((_) {
            cancelled = true;
          }),
        );
        return gate.future;
      });
      var finished = false;
      WebServiceBookProgress? result;
      unawaited(
        api.service
            .fetchRemoteBookProgress(
              binding: _binding,
              timeout: const Duration(milliseconds: 20),
            )
            .then((value) {
              result = value;
              finished = true;
            }),
      );
      try {
        // Dio's interceptor chain uses zero-delay event Futures in addition
        // to microtasks. Run those without advancing the 20ms deadline.
        for (var turn = 0; turn < 10 && capturedCancellation == null; turn++) {
          await tester.pump(Duration.zero);
        }
        expect(api.adapter.requests, hasLength(1));
        expect(capturedCancellation, isNotNull);
        expect(
          finished,
          isFalse,
          reason: 'mock transport is still hung at t=0',
        );
        await tester.pump(const Duration(milliseconds: 19));
        expect(finished, isFalse);
        await tester.pump(const Duration(milliseconds: 1));
        expect(finished, isTrue);
        expect(result, isNull);
        expect(cancelled, isTrue);
      } finally {
        gate.complete(
          _json({
            'data': [_remoteBook()],
          }),
        );
        await tester.pump();
      }
      expect(
        result,
        isNull,
        reason: 'late HTTP success cannot change the result',
      );
    });
  });

  group('saveRemoteBookProgress', () {
    test('POST serializes the six Android progress fields as JSON', () async {
      final api = _api((_, _) => _json({'isSuccess': true, 'data': 'ok'}));
      expect(
        await api.service.saveRemoteBookProgress(
          binding: _binding,
          progress: _progress,
        ),
        isTrue,
      );
      final request = api.adapter.requests.single;
      expect(request.options.method, 'POST');
      expect(request.options.uri.origin, 'http://android.example:1122');
      expect(request.options.uri.path, '/saveBookProgress');
      expect(request.options.contentType, Headers.jsonContentType);
      expect(request.options.queryParameters, isEmpty);
      expect(request.options.receiveTimeout, const Duration(seconds: 2));
      expect(jsonDecode(request.body!), {
        'name': '书名',
        'author': '作者',
        'durChapterIndex': 17,
        'durChapterPos': 123456,
        'durChapterTime': 1800000000123,
        'durChapterTitle': '第十七章',
      });
    });

    final nonAcknowledgements = <String, dynamic>{
      'isSuccess false': {'isSuccess': false},
      'isSuccess string true': {'isSuccess': 'true'},
      'isSuccess numeric one': {'isSuccess': 1},
      'HTTP success with data only': {'data': 'saved'},
      'nested acknowledgement': {
        'data': {'isSuccess': true},
      },
      'null JSON': null,
      'JSON boolean true': true,
      'JSON list': [true],
    };
    for (final entry in nonAcknowledgements.entries) {
      test('${entry.key} is not a write acknowledgement', () async {
        final api = _api((_, _) => _json(entry.value));
        expect(
          await api.service.saveRemoteBookProgress(
            binding: _binding,
            progress: _progress,
          ),
          isFalse,
        );
      });
    }

    for (final response in [
      '<html>saved</html>',
      'saved',
      '{"isSuccess":true',
    ]) {
      test('raw non-JSON response $response returns false', () async {
        final api = _api((_, _) => _raw(response));
        expect(
          await api.service.saveRemoteBookProgress(
            binding: _binding,
            progress: _progress,
          ),
          isFalse,
        );
      });
    }

    for (final failure in [
      DioExceptionType.connectionError,
      DioExceptionType.receiveTimeout,
    ]) {
      test('$failure returns false', () async {
        final api = _api((request, _) {
          throw DioException(requestOptions: request, type: failure);
        });
        expect(
          await api.service.saveRemoteBookProgress(
            binding: _binding,
            progress: _progress,
          ),
          isFalse,
        );
      });
    }

    test('empty name and zero timeout do not issue a POST', () async {
      final api = _api((_, _) => _json({'isSuccess': true}));
      expect(
        await api.service.saveRemoteBookProgress(
          binding: const WebServiceBookBinding(
            serverUrl: 'http://android.example:1122',
            remoteBookUrl: '/storage/emulated/0/book.txt',
            name: '  ',
          ),
          progress: _progress,
        ),
        isFalse,
      );
      expect(
        await api.service.saveRemoteBookProgress(
          binding: _binding,
          progress: _progress,
          timeout: Duration.zero,
        ),
        isFalse,
      );
      expect(api.adapter.requests, isEmpty);
    });

    testWidgets('20ms deadline rejects and cancels a hung POST', (
      tester,
    ) async {
      final gate = Completer<ResponseBody>();
      var cancelled = false;
      final api = _api((_, cancelFuture) {
        unawaited(
          cancelFuture!.then((_) {
            cancelled = true;
          }),
        );
        return gate.future;
      });
      bool? saved;
      unawaited(
        api.service
            .saveRemoteBookProgress(
              binding: _binding,
              progress: _progress,
              timeout: const Duration(milliseconds: 20),
            )
            .then((value) {
              saved = value;
            }),
      );
      try {
        for (var turn = 0; turn < 10 && api.adapter.requests.isEmpty; turn++) {
          await tester.pump(Duration.zero);
        }
        expect(api.adapter.requests, hasLength(1));
        expect(api.adapter.requests.single.body, isNotEmpty);
        await tester.pump(const Duration(milliseconds: 19));
        expect(saved, isNull);
        await tester.pump(const Duration(milliseconds: 1));
        expect(saved, isFalse);
        expect(cancelled, isTrue);
      } finally {
        gate.complete(_json({'isSuccess': true}));
        await tester.pump();
      }
      expect(
        saved,
        isFalse,
        reason: 'late success is not an earlier acknowledgement',
      );
    });
  });

  test(
    'raw remote book identity and chapter indices survive filtered TOC',
    () async {
      final api = _api((request, _) {
        if (request.uri.path == '/getChapterList') {
          return _json({
            'isSuccess': true,
            'data': [
              {'url': '', 'title': '过滤空地址', 'index': 0},
              {'url': 'volume/1', 'title': '第一卷', 'isVolume': 1, 'index': 5},
              {'url': 'chapter/8', 'title': '第八章', 'index': 8},
              {'url': '', 'title': '另一个空地址', 'index': 9},
              {'url': 'chapter/14', 'title': '第十四章', 'index': '14'},
              {'url': 'invalid', 'index': 'bad-index'},
            ],
          });
        }
        return _json({'data': '安卓缓存正文'});
      });
      const desktopBook = Book(
        bookUrl: 'https://desktop.example/existing-merged-book',
        origin: 'https://desktop-source.example',
        name: '本机标题',
      );
      final chapters = await api.service.fetchChapters(
        serverUrl: 'http://ignored.example',
        book: desktopBook,
        binding: _binding,
      );
      expect(chapters.map((chapter) => chapter.remoteChapterIndex), [5, 8, 14]);
      expect(
        chapters.map((chapter) => chapter.bookUrl),
        everyElement(desktopBook.bookUrl),
      );
      expect(
        chapters.map((chapter) => chapter.baseUrl),
        everyElement(_binding.remoteBookUrl),
      );
      final readable = chapters.where((chapter) => !chapter.isVolume).toList();
      expect(readable.map((chapter) => chapter.remoteChapterIndex), [8, 14]);
      final restored = BookChapter.fromJson(
        Map<String, dynamic>.from(
          jsonDecode(jsonEncode(readable.first.toJson())) as Map,
        ),
      );
      expect(restored.remoteChapterIndex, 8);

      expect(
        await api.service.fetchContent(
          serverUrl: 'http://ignored.example',
          book: desktopBook,
          index: 0,
          chapter: restored,
          binding: _binding,
        ),
        '安卓缓存正文',
      );
      await api.service.fetchContent(
        serverUrl: 'http://ignored.example',
        book: desktopBook,
        index: 0,
        chapter: restored,
        remoteChapterIndex: readable.last.remoteChapterIndex,
        binding: _binding,
      );
      expect(api.adapter.requests, hasLength(3));
      for (final request in api.adapter.requests) {
        expect(request.options.uri.origin, 'http://android.example:1122');
        expect(request.options.queryParameters['url'], _binding.remoteBookUrl);
      }
      expect(api.adapter.requests[1].options.queryParameters['index'], 8);
      expect(api.adapter.requests[2].options.queryParameters['index'], 14);
    },
  );

  group('binding and progress contract', () {
    test('pending character offset roundtrips in its own metadata fields', () {
      const binding = WebServiceBookBinding(
        serverUrl: 'http://android.example:1122',
        remoteBookUrl: '/storage/emulated/0/book.txt',
        name: '书名',
        author: '作者',
        pendingRemoteProgress: _progress,
      );
      final encoded = binding.toJson();
      expect(encoded['pendingRemoteCharPos'], 123456);
      expect(encoded['pendingRemoteChapterIndex'], 17);
      expect(encoded['pendingRemoteDurChapterTime'], 1800000000123);
      expect(encoded, isNot(contains('durChapterPos')));
      final restored = WebServiceBookBinding.fromJson(
        Map<String, dynamic>.from(jsonDecode(jsonEncode(encoded)) as Map),
      );
      expect(restored.pendingRemoteProgress, _progress);
      expect(restored.pendingRemoteCharPos, 123456);
      expect(restored.remoteBookUrl, binding.remoteBookUrl);
      expect(_progress.toRemoteJson()['durChapterPos'], 123456);
      expect(
        binding
            .copyWith(clearPendingRemoteProgress: true)
            .pendingRemoteProgress,
        isNull,
      );
    });

    for (final field in [
      'pendingRemoteCharPos',
      'pendingRemoteChapterIndex',
      'pendingRemoteDurChapterTime',
    ]) {
      for (final invalid in <dynamic>[-1, 1.5, 'garbage', null]) {
        test('malformed $field=$invalid drops only pending progress', () {
          final value = {
            ..._binding.toJson(),
            'pendingRemoteCharPos': 123456,
            'pendingRemoteChapterIndex': 17,
            'pendingRemoteDurChapterTime': 1800000000123,
            field: invalid,
          };
          final restored = WebServiceBookBinding.fromJson(value);
          expect(restored.pendingRemoteProgress, isNull);
          expect(restored.remoteBookUrl, _binding.remoteBookUrl);
          expect(restored.serverUrl, _binding.serverUrl);
        });
      }
    }

    test(
      'Android local identity is server-isolated and never a local EPUB path',
      () {
        final first = WebServiceBookBinding.localBookUrl(
          'http://android.example:1122/',
          _binding.remoteBookUrl,
        );
        expect(
          WebServiceBookBinding.localBookUrl(
            ' http://android.example:1122/// ',
            _binding.remoteBookUrl,
          ),
          first,
        );
        expect(first, startsWith('https://web-service.invalid/books/'));
        expect(first.toLowerCase().endsWith('.epub'), isFalse);
        expect(first, isNot(contains('/storage/')));
        expect(
          WebServiceBookBinding.localBookUrl(
            'http://other-android.example:1122',
            _binding.remoteBookUrl,
          ),
          isNot(first),
        );
      },
    );
  });
}

class _Api {
  const _Api(this.service, this.adapter);

  final WebServiceReaderService service;
  final _RecordingAdapter adapter;
}

class _CapturedRequest {
  _CapturedRequest(this.options);

  final RequestOptions options;
  String? body;
}

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this.respond);

  final FutureOr<ResponseBody> Function(
    RequestOptions options,
    Future<void>? cancelFuture,
  )
  respond;
  final List<_CapturedRequest> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final captured = _CapturedRequest(options);
    requests.add(captured);
    if (requestStream != null) {
      captured.body = utf8.decode(
        await requestStream.expand((chunk) => chunk).toList(),
      );
    }
    return respond(options, cancelFuture);
  }

  @override
  void close({bool force = false}) {}
}
