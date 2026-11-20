import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../analyzer/source_js_library.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/search_book.dart';
import '../../data/database/app_database.dart'
    show SubscriptionArticle, SubscriptionSource;
import '../../model/book_content.dart';
import '../../model/dio_helper.dart';
import '../../utils/logger.dart';
import '../../utils/source_header_resolver.dart';
import '../../utils/source_image_decode.dart';
import '../../utils/source_request_headers.dart';

class SourceDecodedImage extends StatefulWidget {
  final String imageUrl;
  final Book book;
  final BookSource? source;
  final BoxFit fit;
  final double? width;
  final double? height;
  final FilterQuality? filterQuality;
  final Widget Function(BuildContext context)? placeholder;
  final Widget Function(BuildContext context, Object error)? errorWidget;

  const SourceDecodedImage({
    super.key,
    required this.imageUrl,
    required this.book,
    this.source,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.filterQuality,
    this.placeholder,
    this.errorWidget,
  });

  factory SourceDecodedImage.fromSearchBook({
    Key? key,
    required String imageUrl,
    required SearchBook searchBook,
    BookSource? source,
    BoxFit fit = BoxFit.cover,
    double? width,
    double? height,
    Widget Function(BuildContext context)? placeholder,
    Widget Function(BuildContext context, Object error)? errorWidget,
  }) {
    return SourceDecodedImage(
      key: key,
      imageUrl: imageUrl,
      book: Book(
        bookUrl: searchBook.bookUrl,
        tocUrl: searchBook.bookUrl,
        origin: searchBook.origin,
        originName: searchBook.originName,
        name: searchBook.name,
        author: searchBook.author,
        kind: searchBook.kind,
        coverUrl: searchBook.coverUrl,
        intro: searchBook.intro,
        type: searchBook.type,
        latestChapterTitle: searchBook.latestChapterTitle,
        wordCount: searchBook.wordCount,
        originOrder: searchBook.originOrder,
        variable: searchBook.variable,
      ),
      source: source,
      fit: fit,
      width: width,
      height: height,
      placeholder: placeholder,
      errorWidget: errorWidget,
    );
  }

  @override
  State<SourceDecodedImage> createState() => _SourceDecodedImageState();
}

class _SourceDecodedImageState extends State<SourceDecodedImage> {
  Future<Uint8List?>? _decodedBytesFuture;

  bool get _needsDecode =>
      (widget.source?.coverDecodeJs ?? '').trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _decodedBytesFuture = _needsDecode ? _loadAndDecode() : null;
  }

  @override
  void didUpdateWidget(covariant SourceDecodedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed =
        oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.book.bookUrl != widget.book.bookUrl ||
        oldWidget.source?.bookSourceUrl != widget.source?.bookSourceUrl ||
        oldWidget.source?.coverDecodeJs != widget.source?.coverDecodeJs ||
        oldWidget.source?.jsLib != widget.source?.jsLib;
    if (changed) {
      _decodedBytesFuture = _needsDecode ? _loadAndDecode() : null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_needsDecode) {
      return CachedNetworkImage(
        imageUrl: widget.imageUrl,
        fit: widget.fit,
        width: widget.width,
        height: widget.height,
        filterQuality: widget.filterQuality ?? FilterQuality.low,
        placeholder: widget.placeholder == null
            ? null
            : (context, _) => widget.placeholder!(context),
        errorWidget: widget.errorWidget == null
            ? null
            : (context, _, error) => widget.errorWidget!(context, error),
      );
    }

    return FutureBuilder<Uint8List?>(
      future: _decodedBytesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return widget.placeholder?.call(context) ?? const SizedBox.shrink();
        }
        final bytes = snapshot.data;
        if (snapshot.hasError || bytes == null || bytes.isEmpty) {
          return widget.errorWidget?.call(
                context,
                snapshot.error ?? 'decoded image is empty',
              ) ??
              const SizedBox.shrink();
        }
        return Image.memory(
          bytes,
          fit: widget.fit,
          width: widget.width,
          height: widget.height,
          filterQuality: widget.filterQuality ?? FilterQuality.medium,
          errorBuilder: widget.errorWidget == null
              ? null
              : (context, error, _) => widget.errorWidget!(context, error),
        );
      },
    );
  }

  Future<Uint8List?> _loadAndDecode() async {
    try {
      final source = widget.source;
      if (source != null &&
          !SourceJsLibrary.isActiveFor(source.bookSourceUrl, source.jsLib)) {
        return await SourceJsLibrary.run(
          sourceKey: source.bookSourceUrl,
          jsLib: source.jsLib,
          action: _loadAndDecode,
        );
      }
      final headers = SourceHeaderResolver.parse(
        widget.source?.header,
        baseUrl: widget.imageUrl,
        variables: {if (source != null) 'source': source.toJson()},
      );
      SourceRequestHeaders.applyDefaults(headers);
      final proxy = SourceRequestHeaders.proxyFromMetadata(headers);
      final requestHeaders = SourceRequestHeaders.withCookie(
        headers: headers,
        url: widget.imageUrl,
        enabledCookieJar: widget.source?.enabledCookieJar == true,
      );
      final dio = proxy == null
          ? DioHelper.create()
          : DioHelper.create(proxy: proxy);
      final response = await dio.get<List<int>>(
        widget.imageUrl,
        options: Options(
          headers: requestHeaders,
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 30),
          validateStatus: (_) => true,
        ),
      );
      final statusCode = response.statusCode ?? 0;
      if (statusCode >= 400) {
        throw DioException(
          requestOptions: response.requestOptions,
          response: response,
          message: 'cover image request failed: $statusCode',
        );
      }
      final data = response.data;
      if (data == null || data.isEmpty) return null;
      return BookContentService.decodeCoverBytes(
        source: widget.source,
        book: widget.book,
        imageUrl: widget.imageUrl,
        bytes: Uint8List.fromList(data),
      );
    } catch (e, stackTrace) {
      LogHelper.warning(
        '[封面] coverDecodeJs 图片加载失败: ${widget.imageUrl}',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }
}

class SubscriptionDecodedImage extends StatefulWidget {
  final String imageUrl;
  final SubscriptionArticle article;
  final SubscriptionSource? source;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget Function(BuildContext context)? placeholder;
  final Widget Function(BuildContext context, Object error)? errorWidget;

  const SubscriptionDecodedImage({
    super.key,
    required this.imageUrl,
    required this.article,
    this.source,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.placeholder,
    this.errorWidget,
  });

  @override
  State<SubscriptionDecodedImage> createState() =>
      _SubscriptionDecodedImageState();
}

class _SubscriptionDecodedImageState extends State<SubscriptionDecodedImage> {
  Future<Uint8List?>? _decodedBytesFuture;

  bool get _needsDecode =>
      (widget.source?.coverDecodeJs ?? '').trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _decodedBytesFuture = _needsDecode ? _loadAndDecode() : null;
  }

  @override
  void didUpdateWidget(covariant SubscriptionDecodedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed =
        oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.article.articleUrl != widget.article.articleUrl ||
        oldWidget.source?.sourceUrl != widget.source?.sourceUrl ||
        oldWidget.source?.coverDecodeJs != widget.source?.coverDecodeJs;
    if (changed) {
      _decodedBytesFuture = _needsDecode ? _loadAndDecode() : null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_needsDecode) {
      return CachedNetworkImage(
        imageUrl: widget.imageUrl,
        fit: widget.fit,
        width: widget.width,
        height: widget.height,
        placeholder: widget.placeholder == null
            ? null
            : (context, _) => widget.placeholder!(context),
        errorWidget: widget.errorWidget == null
            ? null
            : (context, _, error) => widget.errorWidget!(context, error),
      );
    }

    return FutureBuilder<Uint8List?>(
      future: _decodedBytesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return widget.placeholder?.call(context) ?? const SizedBox.shrink();
        }
        final bytes = snapshot.data;
        if (snapshot.hasError || bytes == null || bytes.isEmpty) {
          return widget.errorWidget?.call(
                context,
                snapshot.error ?? 'decoded image is empty',
              ) ??
              const SizedBox.shrink();
        }
        return Image.memory(
          bytes,
          fit: widget.fit,
          width: widget.width,
          height: widget.height,
          errorBuilder: widget.errorWidget == null
              ? null
              : (context, error, _) => widget.errorWidget!(context, error),
        );
      },
    );
  }

  Future<Uint8List?> _loadAndDecode() async {
    try {
      final headers = SourceHeaderResolver.parse(
        widget.source?.header,
        baseUrl: widget.imageUrl,
      );
      SourceRequestHeaders.applyDefaults(headers);
      final proxy = SourceRequestHeaders.proxyFromMetadata(headers);
      final requestHeaders = SourceRequestHeaders.withCookie(
        headers: headers,
        url: widget.imageUrl,
        enabledCookieJar: widget.source?.enabledCookieJar == true,
      );
      final dio = proxy == null
          ? DioHelper.create()
          : DioHelper.create(proxy: proxy);
      final response = await dio.get<List<int>>(
        widget.imageUrl,
        options: Options(
          headers: requestHeaders,
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 30),
          validateStatus: (_) => true,
        ),
      );
      final statusCode = response.statusCode ?? 0;
      if (statusCode >= 400) {
        throw DioException(
          requestOptions: response.requestOptions,
          response: response,
          message: 'subscription image request failed: $statusCode',
        );
      }
      final data = response.data;
      if (data == null || data.isEmpty) return null;
      return SourceImageDecode.decodeBytes(
        script: widget.source?.coverDecodeJs,
        imageUrl: widget.imageUrl,
        bytes: Uint8List.fromList(data),
        book: {
          'bookUrl': widget.article.articleUrl,
          'name': widget.article.title,
          'intro': widget.article.description ?? '',
          'coverUrl': widget.article.imageUrl ?? '',
          'variable': widget.article.variable ?? '',
        },
        source: {
          'sourceUrl': widget.source?.sourceUrl ?? widget.article.sourceUrl,
          'sourceName': widget.source?.sourceName ?? '',
          'header': widget.source?.header ?? '',
          'variable': widget.source?.variable ?? '',
        },
        logLabel: 'SubscriptionSource.coverDecodeJs',
      );
    } catch (e, stackTrace) {
      LogHelper.warning(
        '[订阅源] coverDecodeJs 图片加载失败: ${widget.imageUrl}',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }
}
