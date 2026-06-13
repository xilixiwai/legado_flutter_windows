// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'search_rule.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SearchRule _$SearchRuleFromJson(Map<String, dynamic> json) => SearchRule(
  bookList: json['bookList'] as String?,
  name: json['name'] as String?,
  author: json['author'] as String?,
  bookUrl: json['bookUrl'] as String?,
  coverUrl: json['coverUrl'] as String?,
  intro: json['intro'] as String?,
  kind: json['kind'] as String?,
  wordCount: json['wordCount'] as String?,
  lastChapter: json['lastChapter'] as String?,
  tocUrl: json['tocUrl'] as String?,
  tag: json['tag'] as String?,
  bookSourceUrl: json['bookSourceUrl'] as String?,
);

Map<String, dynamic> _$SearchRuleToJson(SearchRule instance) =>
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
      'tocUrl': instance.tocUrl,
      'tag': instance.tag,
      'bookSourceUrl': instance.bookSourceUrl,
    };
