import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/model/web_file_download_service.dart';

void main() {
  late HttpServer server;
  late String baseUrl;
  late String requestMethod;
  late String requestBody;
  late Map<String, String> requestHeaders;
  var statusCode = 200;
  var responseBytes = <int>[];
  String? disposition;

  setUp(() async {
    requestMethod = '';
    requestBody = '';
    requestHeaders = {};
    statusCode = 200;
    responseBytes = [0, 255, 2, 10, 128];
    disposition = "attachment; filename*=UTF-8''remote.epub";
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://${server.address.host}:${server.port}';
    unawaited(() async {
      await for (final request in server) {
        requestMethod = request.method;
        requestBody = await utf8.decoder.bind(request).join();
        request.headers.forEach((key, values) {
          requestHeaders[key.toLowerCase()] = values.join(',');
        });
        request.response
          ..statusCode = statusCode
          ..headers.set('Content-Type', 'application/epub+zip');
        if (disposition != null) {
          request.response.headers.set('Content-Disposition', disposition!);
        }
        request.response.add(responseBytes);
        await request.response.close();
      }
    }());
  });

  tearDown(() => server.close(force: true));

  test(
    'request options and source headers reach raw-byte file download',
    () async {
      final book = Book(
        bookUrl: '$baseUrl/detail',
        origin: '$baseUrl/source',
        originName: '文件源',
        name: '测试书名',
        author: '测试作者',
      );
      final source = BookSource(
        bookSourceUrl: '$baseUrl/source',
        bookSourceName: '文件源',
        header: jsonEncode({'X-Source': 'source-header'}),
      );
      final service = const WebFileDownloadService();
      final downloaded = await service.download(
        url:
            '$baseUrl/file,${jsonEncode({
              'method': 'POST',
              'body': 'token=abc',
              'type': 'epub',
              'headers': {'X-Rule': 'rule-header'},
            })}',
        book: book,
        source: source,
      );

      expect(requestMethod, 'POST');
      expect(requestBody, 'token=abc');
      expect(requestHeaders['x-source'], 'source-header');
      expect(requestHeaders['x-rule'], 'rule-header');
      expect(downloaded.bytes, [0, 255, 2, 10, 128]);
      expect(downloaded.contentType, 'application/epub+zip');
      expect(downloaded.statusCode, 200);
      expect(downloaded.fileName, 'remote.epub');
      expect(downloaded.url, '$baseUrl/file');
      expect(
        WebFileDownloadService.isImportableBookFile(downloaded.fileName),
        isTrue,
      );
      expect(
        WebFileDownloadService.isImportableBookFile('backup.zip'),
        isFalse,
      );
    },
  );

  test(
    'data URL is decoded to the original bytes without a network request',
    () async {
      final downloaded = await const WebFileDownloadService().download(
        url: 'data:text/plain;base64,SGVsbG8=',
        book: const Book(bookUrl: 'https://example.com/detail', name: '测试书'),
        source: const BookSource(bookSourceUrl: 'https://example.com/source'),
      );

      expect(downloaded.bytes, utf8.encode('Hello'));
      expect(downloaded.fileName, '测试书.txt');
      expect(downloaded.contentType, 'text/plain');

      final defaultMime = await const WebFileDownloadService().download(
        url: 'data:,Hello%20world',
        book: const Book(bookUrl: 'https://example.com/detail', name: '测试书'),
        source: const BookSource(bookSourceUrl: 'https://example.com/source'),
      );
      expect(defaultMime.fileName, '测试书.txt');
      expect(defaultMime.bytes, utf8.encode('Hello world'));
    },
  );

  test('HTTP errors and empty responses cannot be saved as novels', () async {
    for (final status in [404, 500, 200]) {
      statusCode = status;
      if (status == 200) responseBytes = [];
      await expectLater(
        const WebFileDownloadService().download(
          url: '$baseUrl/file',
          book: Book(bookUrl: '$baseUrl/detail', name: '下载测试书'),
          source: BookSource(bookSourceUrl: '$baseUrl/source'),
        ),
        throwsA(status == 200 ? isA<FormatException>() : isA<HttpException>()),
      );
    }
  });

  test('URL type supplies a suffix for an extensionless download', () async {
    disposition = null;
    final result = await const WebFileDownloadService().download(
      url: '$baseUrl/download,{"type":"txt"}',
      book: Book(bookUrl: '$baseUrl/detail', name: '下载测试书'),
      source: BookSource(bookSourceUrl: '$baseUrl/source'),
    );
    expect(result.fileName, 'download.txt');
    expect(result.bytes, responseBytes);
  });

  test(
    'server filenames are decoded and restricted to a safe leaf name',
    () async {
      disposition = "attachment; filename*=UTF-8''..%2F%E4%B9%A6%E5%90%8D.epub";
      final result = await const WebFileDownloadService().download(
        url: '$baseUrl/download',
        book: Book(bookUrl: '$baseUrl/detail', name: '下载测试书'),
        source: BookSource(bookSourceUrl: '$baseUrl/source'),
      );
      expect(result.fileName, '书名.epub');
    },
  );

  test('already canceled request performs no download', () async {
    final token = CancelToken()..cancel('test cancel');
    await expectLater(
      const WebFileDownloadService().download(
        url: '$baseUrl/download',
        book: Book(bookUrl: '$baseUrl/detail'),
        source: BookSource(bookSourceUrl: '$baseUrl/source'),
        cancelToken: token,
      ),
      throwsA(isA<DioException>()),
    );
    expect(requestMethod, isEmpty);
  });
}
