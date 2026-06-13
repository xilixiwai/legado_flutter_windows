import '../../data/entities/book.dart';

class LocalBookResult {
  final Book book;
  final List<LocalChapter> chapters;
  final String fullContent;

  const LocalBookResult({
    required this.book,
    required this.chapters,
    required this.fullContent,
  });
}

class LocalChapter {
  final String title;
  final int startIndex;
  final int endIndex;

  const LocalChapter({
    required this.title,
    required this.startIndex,
    required this.endIndex,
  });

  int get length => endIndex - startIndex;

  String getContent(String fullContent) {
    if (startIndex >= fullContent.length) return '';
    final end = endIndex > fullContent.length ? fullContent.length : endIndex;
    return fullContent.substring(startIndex, end);
  }
}
