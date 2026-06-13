// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_source.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

/// 将 JSON 值转为 String：Map/List → json.encode，String → 直接返回，null → null
String? _stringify(dynamic value) {
  if (value == null) return null;
  if (value is String) return value;
  return json.encode(value);
}

BookSource _$BookSourceFromJson(Map<String, dynamic> json) => BookSource(
  bookSourceUrl: json['bookSourceUrl'] as String,
  bookSourceName: json['bookSourceName'] as String? ?? '',
  bookSourceGroup: json['bookSourceGroup'] as String?,
  bookSourceType: (json['bookSourceType'] as num?)?.toInt() ?? 0,
  bookUrlPattern: json['bookUrlPattern'] as String?,
  customOrder: (json['customOrder'] as num?)?.toInt() ?? 0,
  enabled: json['enabled'] as bool? ?? true,
  enabledExplore: json['enabledExplore'] as bool? ?? true,
  jsLib: json['jsLib'] as String?,
  enabledCookieJar: json['enabledCookieJar'] as bool?,
  concurrentRate: json['concurrentRate'] as String?,
  header: json['header'] as String?,
  loginUrl: json['loginUrl'] as String?,
  loginUi: json['loginUi'] as String?,
  loginCheckJs: json['loginCheckJs'] as String?,
  coverDecodeJs: json['coverDecodeJs'] as String?,
  bookSourceComment: json['bookSourceComment'] as String?,
  variableComment: json['variableComment'] as String?,
  lastUpdateTime: (json['lastUpdateTime'] as num?)?.toInt() ?? 0,
  respondTime: (json['respondTime'] as num?)?.toInt() ?? 180000,
  weight: (json['weight'] as num?)?.toInt() ?? 0,
  exploreUrl: json['exploreUrl'] as String?,
  exploreScreen: json['exploreScreen'] as String?,
  searchUrl: json['searchUrl'] as String?,
  ruleExplore: _stringify(json['ruleExplore']),
  ruleSearch: _stringify(json['ruleSearch']),
  ruleBookInfo: _stringify(json['ruleBookInfo']),
  ruleToc: _stringify(json['ruleToc']),
  ruleContent: _stringify(json['ruleContent']),
  ruleReview: _stringify(json['ruleReview']),
  charset: json['charset'] as String?,
  variable: json['variable'] as String?,
);

Map<String, dynamic> _$BookSourceToJson(BookSource instance) =>
    <String, dynamic>{
      'bookSourceUrl': instance.bookSourceUrl,
      'bookSourceName': instance.bookSourceName,
      'bookSourceGroup': instance.bookSourceGroup,
      'bookSourceType': instance.bookSourceType,
      'bookUrlPattern': instance.bookUrlPattern,
      'customOrder': instance.customOrder,
      'enabled': instance.enabled,
      'enabledExplore': instance.enabledExplore,
      'jsLib': instance.jsLib,
      'enabledCookieJar': instance.enabledCookieJar,
      'concurrentRate': instance.concurrentRate,
      'header': instance.header,
      'loginUrl': instance.loginUrl,
      'loginUi': instance.loginUi,
      'loginCheckJs': instance.loginCheckJs,
      'coverDecodeJs': instance.coverDecodeJs,
      'bookSourceComment': instance.bookSourceComment,
      'variableComment': instance.variableComment,
      'lastUpdateTime': instance.lastUpdateTime,
      'respondTime': instance.respondTime,
      'weight': instance.weight,
      'exploreUrl': instance.exploreUrl,
      'exploreScreen': instance.exploreScreen,
      'searchUrl': instance.searchUrl,
      'ruleExplore': instance.ruleExplore,
      'ruleSearch': instance.ruleSearch,
      'ruleBookInfo': instance.ruleBookInfo,
      'ruleToc': instance.ruleToc,
      'ruleContent': instance.ruleContent,
      'ruleReview': instance.ruleReview,
      'charset': instance.charset,
      'variable': instance.variable,
    };
