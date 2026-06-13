// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_list_rule.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BookListRule _$BookListRuleFromJson(Map<String, dynamic> json) => BookListRule(
  bookList: json['bookList'] as String?,
  name: json['name'] as String?,
  author: json['author'] as String?,
  bookUrl: json['bookUrl'] as String?,
  coverUrl: json['coverUrl'] as String?,
  intro: json['intro'] as String?,
  kind: json['kind'] as String?,
  wordCount: json['wordCount'] as String?,
  lastChapter: json['lastChapter'] as String?,
  tag: json['tag'] as String?,
);

Map<String, dynamic> _$BookListRuleToJson(BookListRule instance) =>
    <String, dynamic>{
      'bookList': instance.bookList,
      'name': instance.name,
      'author': instance.author,
      'bookUrl': instance.bookUrl,
      'coverUrl': instance.coverUrl,
      'intro': instance.intro,
      'kind': instance.kind,
      'wordCount': instance.wordCount,
      'lastChapter': instance.lastChapter,
      'tag': instance.tag,
    };
