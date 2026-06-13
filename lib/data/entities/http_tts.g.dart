// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'http_tts.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

HttpTts _$HttpTtsFromJson(Map<String, dynamic> json) => HttpTts(
  name: json['name'] as String,
  url: json['url'] as String? ?? '',
  contentType: json['contentType'] as String?,
  body: json['body'] as String?,
  lastUpdateTime: (json['lastUpdateTime'] as num?)?.toInt() ?? 0,
  enabled: json['enabled'] as bool? ?? true,
  variable: json['variable'] as String?,
);

Map<String, dynamic> _$HttpTtsToJson(HttpTts instance) => <String, dynamic>{
  'name': instance.name,
  'url': instance.url,
  'contentType': instance.contentType,
  'body': instance.body,
  'lastUpdateTime': instance.lastUpdateTime,
  'enabled': instance.enabled,
  'variable': instance.variable,
};
