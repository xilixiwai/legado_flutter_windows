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
    final lower = url.toLowerCase();
    return lower.contains('/video/') ||
        lower.contains('/vod/') ||
        lower.contains('/play/') ||
        lower.contains('.m3u8') ||
        lower.contains('.mp4') ||
        lower.contains('.flv') ||
        lower.contains('.webm') ||
        lower.contains('.mkv') ||
        lower.contains('.avi');
  }

  static List<String> extractVideoUrls(String? content) {
    if (content == null || content.isEmpty) return const [];
    final matches = RegExp(
      r'''https?://[^\s"'<>，。；;]+''',
      caseSensitive: false,
    ).allMatches(content);

    final urls = <String>[];
    final seen = <String>{};
    for (final match in matches) {
      var url = match.group(0) ?? '';
      url = url.replaceAll(RegExp(r'[)\],.!?]+$'), '');
      final uri = Uri.tryParse(url);
      if (uri == null || !uri.hasScheme) continue;
      if (!looksLikeVideoUrl(url)) continue;
      if (seen.add(url)) urls.add(url);
    }
    return urls;
  }
}
