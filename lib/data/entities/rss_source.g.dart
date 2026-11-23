// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_source.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RssSource _$RssSourceFromJson(Map<String, dynamic> json) => RssSource(
  sourceUrl: json['sourceUrl'] as String,
  sourceName: json['sourceName'] as String? ?? '',
  sourceIcon: json['sourceIcon'] as String?,
  enabledCookieJar: json['enabledCookieJar'] as bool? ?? true,
  sourceGroup: json['sourceGroup'] as String?,
  customOrder: (json['customOrder'] as num?)?.toInt() ?? 0,
  enabled: json['enabled'] as bool? ?? true,
  singleUrl: json['singleUrl'] as String?,
  lastUpdateTime: (json['lastUpdateTime'] as num?)?.toInt() ?? 0,
  sort: (json['sort'] as num?)?.toInt() ?? 0,
  concurrentRate: json['concurrentRate'] as String?,
  header: json['header'] as String?,
  loginUrl: json['loginUrl'] as String?,
  variable: json['variable'] as String?,
  jsLib: json['jsLib'] as String?,
);

Map<String, dynamic> _$RssSourceToJson(RssSource instance) => <String, dynamic>{
  'sourceUrl': instance.sourceUrl,
  'sourceName': instance.sourceName,
  'sourceIcon': instance.sourceIcon,
  'enabledCookieJar': instance.enabledCookieJar,
  'sourceGroup': instance.sourceGroup,
  'customOrder': instance.customOrder,
  'enabled': instance.enabled,
  'singleUrl': instance.singleUrl,
  'lastUpdateTime': instance.lastUpdateTime,
  'sort': instance.sort,
  'concurrentRate': instance.concurrentRate,
  'header': instance.header,
  'loginUrl': instance.loginUrl,
  'variable': instance.variable,
  'jsLib': instance.jsLib,
};
