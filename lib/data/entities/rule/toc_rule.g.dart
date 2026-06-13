// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'toc_rule.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TocRule _$TocRuleFromJson(Map<String, dynamic> json) => TocRule(
  chapterList: json['chapterList'] as String?,
  chapterName: json['chapterName'] as String?,
  chapterUrl: json['chapterUrl'] as String?,
  isVip: json['isVip'] as String?,
  isPay: json['isPay'] as String?,
  updateTime: json['updateTime'] as String?,
  tag: json['tag'] as String?,
  wordCount: json['wordCount'] as String?,
  nextTocUrl: json['nextTocUrl'] as String?,
);

Map<String, dynamic> _$TocRuleToJson(TocRule instance) => <String, dynamic>{
  'chapterList': instance.chapterList,
  'chapterName': instance.chapterName,
  'chapterUrl': instance.chapterUrl,
  'isVip': instance.isVip,
  'isPay': instance.isPay,
  'updateTime': instance.updateTime,
  'tag': instance.tag,
  'wordCount': instance.wordCount,
  'nextTocUrl': instance.nextTocUrl,
};
