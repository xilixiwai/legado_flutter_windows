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
  final bool isVolume;
  final int level;
  final String? parentId;

  const LocalChapter({
    required this.title,
    required this.startIndex,
    required this.endIndex,
    this.isVolume = false,
    this.level = 1,
    this.parentId,
  });

  int get length => endIndex - startIndex;

  String getContent(String fullContent) {
    if (startIndex >= fullContent.length) return '';
    final end = endIndex > fullContent.length ? fullContent.length : endIndex;
    return fullContent.substring(startIndex, end);
  }
}
