import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;

import '../data/entities/book.dart';
import '../data/entities/book_source.dart';
import '../analyzer/source_js_library.dart';
import '../utils/source_header_resolver.dart';
import '../utils/url_utils.dart';
import 'analyze_url.dart';

class WebFileDownloadResult {
  const WebFileDownloadResult({
    required this.bytes,
    required this.fileName,
    required this.contentType,
    required this.statusCode,
    required this.url,
  });

  final Uint8List bytes;
  final String fileName;
  final String? contentType;
  final int statusCode;
  final String url;
}

/// Downloads one file-source candidate using the same URL options, source
/// headers, login cookies, proxy and per-source rate limiting as other rules.
class WebFileDownloadService {
  const WebFileDownloadService();

  static bool isImportableBookFile(String fileName) {
    final extension = p.extension(fileName).toLowerCase();
    return extension == '.txt' || extension == '.epub';
  }

  Future<WebFileDownloadResult> download({
    required String url,
    required Book book,
    required BookSource source,
    CancelToken? cancelToken,
  }) async {
    if (cancelToken?.isCancelled ?? false) throw cancelToken!.cancelError!;
    if (!SourceJsLibrary.isActiveFor(source.bookSourceUrl, source.jsLib)) {
      return SourceJsLibrary.run(
        sourceKey: source.bookSourceUrl,
        jsLib: source.jsLib,
        action: () => download(
          url: url,
          book: book,
          source: source,
          cancelToken: cancelToken,
        ),
      );
    }
    final dataUrl = _decodeDataUrl(url);
    if (dataUrl != null) {
      final fileName = _safeFileName(
        '${_bookFileStem(book)}${dataUrl.extension}',
      );
      return WebFileDownloadResult(
        bytes: dataUrl.bytes,
        fileName: fileName,
        contentType: dataUrl.contentType,
        statusCode: 200,
        url: url,
      );
    }

    final sourceInfo = <String, String>{
      'bookSourceUrl': source.bookSourceUrl,
      'bookSourceName': source.bookSourceName,
      'bookSourceGroup': source.bookSourceGroup ?? '',
      'bookSourceType': '${source.bookSourceType}',
      'loginUrl': source.loginUrl ?? '',
      'header': source.header ?? '',
      'jsLib': source.jsLib ?? '',
      'variable': source.variable ?? '',
    };
    final bookInfo = <String, String>{
      'bookUrl': book.bookUrl,
      'origin': book.origin,
      'originName': book.originName,
      'name': book.name,
      'author': book.author,
      'kind': book.kind ?? '',
      'coverUrl': book.coverUrl ?? '',
      'intro': book.intro ?? '',
      'type': '${book.type}',
      'latestChapterTitle': book.latestChapterTitle ?? '',
      'tocUrl': book.tocUrl,
      'wordCount': book.wordCount ?? '',
      'variable': book.variable ?? '',
    };
    final headers = SourceHeaderResolver.parseStringMap(
      source.header,
      baseUrl: source.bookSourceUrl,
      variables: {'source': sourceInfo, 'book': bookInfo},
    );
    final request = AnalyzeUrl(
      rawUrl: url,
      baseUrl: book.bookUrl,
      headerMap: headers,
      bookInfo: bookInfo,
      sourceInfo: sourceInfo,
      sourceKey: source.bookSourceUrl,
      concurrentRate: source.concurrentRate,
    );
    if (!UrlUtils.isHttpUrl(request.url)) {
      throw FormatException('不支持的书源文件下载地址', url);
    }
    if (request.useWebView) {
      throw const FormatException('文件下载暂不支持 WebView 请求');
    }

    final response = await request.requestByteResponse(
      cancelToken: cancelToken,
    );
    if (response == null) throw const FormatException('文件下载请求失败');
    final statusCode = response.statusCode ?? 0;
    if (statusCode < 200 || statusCode >= 300) {
      throw HttpException(
        '文件下载返回 HTTP $statusCode',
        uri: response.requestOptions.uri,
      );
    }
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException('下载的文件内容为空');
    }

    final contentType = response.headers.value(Headers.contentTypeHeader);
    final fileName = _resolveFileName(
      response: response,
      request: request,
      book: book,
    );
    return WebFileDownloadResult(
      bytes: Uint8List.fromList(bytes),
      fileName: fileName,
      contentType: contentType,
      statusCode: statusCode,
      url: request.responseUrl,
    );
  }

  static String candidateLabel(String url, Book book) {
    final base = url.split(',').first.trim();
    final uri = Uri.tryParse(base);
    final pathName = uri == null ? '' : p.basename(uri.path);
    if (pathName.isNotEmpty && !_isUnhelpfulName(pathName)) {
      return _safeFileName(pathName);
    }
    return _safeFileName(_bookFileStem(book));
  }

  static String _resolveFileName({
    required Response<List<int>> response,
    required AnalyzeUrl request,
    required Book book,
  }) {
    final disposition = response.headers.value('content-disposition');
    var name = _contentDispositionFileName(disposition) ?? '';
    if (name.isEmpty) {
      name = _queryFileName(request.url) ?? '';
    }
    final resolved = Uri.tryParse(request.responseUrl);
    final pathName = resolved == null ? '' : p.basename(resolved.path);
    if (name.isEmpty && !_isUnhelpfulName(pathName)) name = pathName;
    if (name.isEmpty || _isUnhelpfulName(name)) name = _bookFileStem(book);

    final suffix = request.type?.trim().replaceFirst(RegExp(r'^\.'), '');
    if (suffix != null && suffix.isNotEmpty && p.extension(name).isEmpty) {
      name = '$name.$suffix';
    }
    return _safeFileName(name);
  }

  static String? _contentDispositionFileName(String? value) {
    if (value == null) return null;
    final extended = RegExp(
      r"filename\*\s*=\s*(?:UTF-8'')?([^;]+)",
      caseSensitive: false,
    ).firstMatch(value)?.group(1);
    if (extended != null) {
      final raw = _unquote(extended.trim());
      try {
        return Uri.decodeComponent(raw);
      } catch (_) {
        return raw;
      }
    }
    final ordinary = RegExp(
      r'filename\s*=\s*("[^"]*"|[^;]+)',
      caseSensitive: false,
    ).firstMatch(value)?.group(1);
    return ordinary == null ? null : _unquote(ordinary.trim());
  }

  static String? _queryFileName(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    for (final key in const ['filename', 'fileName', 'name']) {
      final value = uri.queryParameters[key]?.trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  static String _unquote(String value) {
    if (value.length >= 2 &&
        ((value.startsWith('"') && value.endsWith('"')) ||
            (value.startsWith("'") && value.endsWith("'")))) {
      return value.substring(1, value.length - 1);
    }
    return value;
  }

  static bool _isUnhelpfulName(String value) {
    final extension = p.extension(value).toLowerCase();
    return extension == '.php' ||
        extension == '.html' ||
        extension == '.htm' ||
        value.trim().isEmpty;
  }

  static String _bookFileStem(Book book) {
    final author = book.author.trim();
    return author.isEmpty || author == '未知作者'
        ? book.name
        : '${book.name} 作者：$author';
  }

  static String _safeFileName(String value) {
    final leaf = p.basename(value.trim());
    final safe = leaf
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')
        .replaceAll(RegExp(r'[. ]+$'), '')
        .trim();
    return safe.isEmpty ? 'download.bin' : safe;
  }

  static _DecodedDataUrl? _decodeDataUrl(String url) {
    if (!url.toLowerCase().startsWith('data:')) return null;
    final comma = url.indexOf(',');
    if (comma < 0) throw FormatException('无效的 Data URL', url);
    final metadata = url.substring(5, comma);
    final contentType = metadata.split(';').first.trim().isEmpty
        ? 'text/plain;charset=US-ASCII'
        : metadata.split(';').first.trim();
    final payload = url.substring(comma + 1);
    if (payload.length > 180 * 1024 * 1024) {
      throw const FormatException('文件超过 128 MiB 下载上限');
    }
    final isBase64 = metadata
        .split(';')
        .skip(1)
        .any((part) => part.trim().toLowerCase() == 'base64');
    final bytes = isBase64
        ? base64.decode(base64.normalize(payload.trim()))
        : utf8.encode(Uri.decodeComponent(payload));
    if (bytes.isEmpty || bytes.length > 128 * 1024 * 1024) {
      throw const FormatException('下载的文件为空或超过 128 MiB 下载上限');
    }
    final subtype = contentType.split(';').first.split('/').last.toLowerCase();
    final extension = switch (subtype) {
      'plain' => '.txt',
      'epub+zip' => '.epub',
      'pdf' => '.pdf',
      'zip' => '.zip',
      'html' => '.html',
      _ => '.bin',
    };
    return _DecodedDataUrl(Uint8List.fromList(bytes), contentType, extension);
  }
}

class _DecodedDataUrl {
  const _DecodedDataUrl(this.bytes, this.contentType, this.extension);

  final Uint8List bytes;
  final String contentType;
  final String extension;
}
