// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_info_rule.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BookInfoRule _$BookInfoRuleFromJson(Map<String, dynamic> json) => BookInfoRule(
  init: json['init'] as String?,
  name: json['name'] as String?,
  author: json['author'] as String?,
  coverUrl: json['coverUrl'] as String?,
  intro: json['intro'] as String?,
  kind: json['kind'] as String?,
  wordCount: json['wordCount'] as String?,
  lastChapter: json['lastChapter'] as String?,
  tocUrl: json['tocUrl'] as String?,
  canReName: json['canReName'] as String?,
  downloadUrls: json['downloadUrls'] as String?,
  tag: json['tag'] as String?,
  canUpdate: json['canUpdate'] as String?,
);

Map<String, dynamic> _$BookInfoRuleToJson(BookInfoRule instance) =>
    <String, dynamic>{
      'init': instance.init,
      'name': instance.name,
      'author': instance.author,
      'coverUrl': instance.coverUrl,
      'intro': instance.intro,
      'kind': instance.kind,
      'wordCount': instance.wordCount,
      'lastChapter': instance.lastChapter,
      'tocUrl': instance.tocUrl,
      'canReName': instance.canReName,
      'downloadUrls': instance.downloadUrls,
      'tag': instance.tag,
      'canUpdate': instance.canUpdate,
    };
