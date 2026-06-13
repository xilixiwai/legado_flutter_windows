import 'package:json_annotation/json_annotation.dart';

part 'bookmark.g.dart';

@JsonSerializable()
class Bookmark {
  final int id;
  final String bookUrl;
  final String bookName;
  final String chapterName;
  final String chapterUrl;
  final String bookAuthor;
  final int pageIndex;
  final String? pagePos;
  final String? content;
  final int time;
  final String? variable;

  const Bookmark({
    this.id = 0,
    required this.bookUrl,
    this.bookName = '',
    this.chapterName = '',
    this.chapterUrl = '',
    this.bookAuthor = '',
    this.pageIndex = 0,
    this.pagePos,
    this.content,
    this.time = 0,
    this.variable,
  });

  factory Bookmark.fromJson(Map<String, dynamic> json) => _$BookmarkFromJson(json);

  Map<String, dynamic> toJson() => _$BookmarkToJson(this);

  Bookmark copyWith({
    int? id,
    String? bookUrl,
    String? bookName,
    String? chapterName,
    String? chapterUrl,
    String? bookAuthor,
    int? pageIndex,
    String? pagePos,
    String? content,
    int? time,
    String? variable,
  }) {
    return Bookmark(
      id: id ?? this.id,
      bookUrl: bookUrl ?? this.bookUrl,
      bookName: bookName ?? this.bookName,
      chapterName: chapterName ?? this.chapterName,
      chapterUrl: chapterUrl ?? this.chapterUrl,
      bookAuthor: bookAuthor ?? this.bookAuthor,
      pageIndex: pageIndex ?? this.pageIndex,
      pagePos: pagePos ?? this.pagePos,
      content: content ?? this.content,
      time: time ?? this.time,
      variable: variable ?? this.variable,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Bookmark &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Bookmark(id: $id, bookName: $bookName, chapterName: $chapterName)';
}