// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bookmark.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Bookmark _$BookmarkFromJson(Map<String, dynamic> json) => Bookmark(
  id: (json['id'] as num?)?.toInt() ?? 0,
  bookUrl: json['bookUrl'] as String,
  bookName: json['bookName'] as String? ?? '',
  chapterName: json['chapterName'] as String? ?? '',
  chapterUrl: json['chapterUrl'] as String? ?? '',
  bookAuthor: json['bookAuthor'] as String? ?? '',
  pageIndex: (json['pageIndex'] as num?)?.toInt() ?? 0,
  pagePos: json['pagePos'] as String?,
  content: json['content'] as String?,
  time: (json['time'] as num?)?.toInt() ?? 0,
  variable: json['variable'] as String?,
);

Map<String, dynamic> _$BookmarkToJson(Bookmark instance) => <String, dynamic>{
  'id': instance.id,
  'bookUrl': instance.bookUrl,
  'bookName': instance.bookName,
  'chapterName': instance.chapterName,
  'chapterUrl': instance.chapterUrl,
  'bookAuthor': instance.bookAuthor,
  'pageIndex': instance.pageIndex,
  'pagePos': instance.pagePos,
  'content': instance.content,
  'time': instance.time,
  'variable': instance.variable,
};
