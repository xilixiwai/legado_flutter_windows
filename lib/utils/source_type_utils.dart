import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../data/entities/book_source.dart';

class SourceTypeUtils {
  SourceTypeUtils._();

  static const int bookSourceTypeDefault = 0;
  static const int bookSourceTypeAudio = 1;
  static const int bookSourceTypeImage = 2;
  static const int bookSourceTypeFile = 3;

  static const int bookTypeText = 8;
  static const int bookTypeAudio = 32;
  static const int bookTypeImage = 64;
  static const int bookTypeWebFile = 128;

  static bool hasBookType(Book book, int type) => book.type & type > 0;

  static bool isMangaBook(Book book, BookSource? source) {
    return hasBookType(book, bookTypeImage) ||
        source?.bookSourceType == bookSourceTypeImage;
  }

  static bool isWebFileBook(Book book) => hasBookType(book, bookTypeWebFile);

  static bool isAudioBook(Book book, BookSource? source) {
    return hasBookType(book, bookTypeAudio) ||
        source?.bookSourceType == bookSourceTypeAudio;
  }

  static bool isVideoBook({
    required Book book,
    BookSource? source,
    BookChapter? chapter,
  }) {
    if (isMangaBook(book, source) || isAudioBook(book, source)) {
      return false;
    }

    return looksLikeVideoUrl(book.bookUrl) ||
        looksLikeVideoUrl(book.tocUrl) ||
        looksLikeVideoUrl(chapter?.url) ||
        looksLikeVideoUrl(chapter?.resourceUrl) ||
        looksLikeVideoSource(source);
  }

  static bool looksLikeVideoSource(BookSource? source) {
    if (source == null) return false;
    if (source.bookSourceType == bookSourceTypeAudio ||
        source.bookSourceType == bookSourceTypeImage ||
        source.bookSourceType == bookSourceTypeFile) {
      return false;
    }

    final values = [
      source.bookSourceName,
      source.bookSourceUrl,
      source.bookUrlPattern,
      source.ruleContent,
      source.ruleToc,
      source.ruleBookInfo,
      source.exploreUrl,
      source.searchUrl,
    ].whereType<String>().join('\n').toLowerCase();

    if (values.contains('startbrowser')) return true;
    return values.contains('/video/') ||
        values.contains('.m3u8') ||
        values.contains('.mp4') ||
        values.contains('videourl') ||
        values.contains('playurl');
  }

  static bool looksLikeVideoUrl(String? url) {
    if (url == null || url.trim().isEmpty) return false;
    var value = url;
    try {
      value = Uri.decodeFull(url);
    } catch (_) {
      value = url;
    }
    final lower = value.toLowerCase();
    return lower.contains('/video/') ||
        lower.contains('/vod/') ||
        lower.contains('.m3u8') ||
        lower.contains('.mp4') ||
        lower.contains('.flv') ||
        lower.contains('.webm') ||
        lower.contains('.mkv') ||
        lower.contains('.avi');
  }

  static List<String> extractVideoUrls(String? content) {
    if (content == null || content.isEmpty) return const [];
    final urls = <String>[];
    final seen = <String>{};

    void addUrl(String rawUrl) {
      var url = rawUrl.replaceAll(r'\/', '/');
      try {
        if (url.contains('%2F') || url.contains('%2f')) {
          url = Uri.decodeFull(url);
        }
      } catch (_) {
        // Keep the original candidate if percent decoding is malformed.
      }
      url = url.replaceAll(RegExp(r'[)\],.!?]+$'), '');
      final uri = Uri.tryParse(url);
      if (uri == null || !uri.hasScheme) return;
      if (!looksLikeVideoUrl(url)) return;
      if (seen.add(url)) urls.add(url);
    }

    final normalizedContent = content.replaceAll(r'\/', '/');
    final matches = RegExp(
      r'''https?://[^\s"'<>，。；;]+''',
      caseSensitive: false,
    ).allMatches(normalizedContent);
    for (final match in matches) {
      addUrl(match.group(0) ?? '');
    }

    final encodedMatches = RegExp(
      r'''https?%3A%2F%2F[^\s"'<>，。；;]+''',
      caseSensitive: false,
    ).allMatches(content);
    for (final match in encodedMatches) {
      addUrl(match.group(0) ?? '');
    }
    return urls;
  }
}
