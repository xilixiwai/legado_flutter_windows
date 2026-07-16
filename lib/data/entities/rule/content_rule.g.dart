// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'content_rule.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ContentRule _$ContentRuleFromJson(Map<String, dynamic> json) => ContentRule(
  content: json['content'] as String?,
  title: json['title'] as String?,
  nextContentUrl: json['nextContentUrl'] as String?,
  image: json['image'] as String?,
  replaceRegex: json['replaceRegex'] as String?,
  imageStyle: json['imageStyle'] as String?,
  imageDecode: json['imageDecode'] as String?,
  payAction: json['payAction'] as String?,
  sourceRegex: json['sourceRegex'] as String?,
  webJs: json['webJs'] as String?,
);

Map<String, dynamic> _$ContentRuleToJson(ContentRule instance) =>
    <String, dynamic>{
      'content': instance.content,
      'title': instance.title,
      'nextContentUrl': instance.nextContentUrl,
      'image': instance.image,
      'replaceRegex': instance.replaceRegex,
      'imageStyle': instance.imageStyle,
      'imageDecode': instance.imageDecode,
      'payAction': instance.payAction,
      'sourceRegex': instance.sourceRegex,
      'webJs': instance.webJs,
    };
