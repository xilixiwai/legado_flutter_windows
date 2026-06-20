import 'package:json_annotation/json_annotation.dart';

part 'book_chapter.g.dart';

@JsonSerializable()
class BookChapter {
  final String url;
  final String title;
  final bool isVolume;
  final String baseUrl;
  final String bookUrl;
  final int index;
  final bool isVip;
  final bool isPay;
  final String? resourceUrl;
  final String? tag;
  final String? wordCount;
  final int? start;
  final int? end;
  final String? startFragmentId;
  final String? endFragmentId;
  final int level;
  final String? parentId;
  final String? variable;

  const BookChapter({
    required this.url,
    this.title = '',
    this.isVolume = false,
    required this.baseUrl,
    required this.bookUrl,
    required this.index,
    this.isVip = false,
    this.isPay = false,
    this.resourceUrl,
    this.tag,
    this.wordCount,
    this.start,
    this.end,
    this.startFragmentId,
    this.endFragmentId,
    this.level = 1,
    this.parentId,
    this.variable,
  });

  factory BookChapter.fromJson(Map<String, dynamic> json) => _$BookChapterFromJson(json);

  Map<String, dynamic> toJson() => _$BookChapterToJson(this);

  BookChapter copyWith({
    String? url,
    String? title,
    bool? isVolume,
    String? baseUrl,
    String? bookUrl,
    int? index,
    bool? isVip,
    bool? isPay,
    String? resourceUrl,
    String? tag,
    String? wordCount,
    int? start,
    int? end,
    String? startFragmentId,
    String? endFragmentId,
    int? level,
    String? parentId,
    String? variable,
  }) {
    return BookChapter(
      url: url ?? this.url,
      title: title ?? this.title,
      isVolume: isVolume ?? this.isVolume,
      baseUrl: baseUrl ?? this.baseUrl,
      bookUrl: bookUrl ?? this.bookUrl,
      index: index ?? this.index,
      isVip: isVip ?? this.isVip,
      isPay: isPay ?? this.isPay,
      resourceUrl: resourceUrl ?? this.resourceUrl,
      tag: tag ?? this.tag,
      wordCount: wordCount ?? this.wordCount,
      start: start ?? this.start,
      end: end ?? this.end,
      startFragmentId: startFragmentId ?? this.startFragmentId,
      endFragmentId: endFragmentId ?? this.endFragmentId,
      level: level ?? this.level,
      parentId: parentId ?? this.parentId,
      variable: variable ?? this.variable,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BookChapter &&
          runtimeType == other.runtimeType &&
          url == other.url &&
          bookUrl == other.bookUrl;

  @override
  int get hashCode => url.hashCode ^ bookUrl.hashCode;

  @override
  String toString() => 'BookChapter(url: $url, title: $title, index: $index)';
}
