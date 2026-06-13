// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rule_sub.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RuleSub _$RuleSubFromJson(Map<String, dynamic> json) => RuleSub(
  sourceUrl: json['sourceUrl'] as String,
  sourceName: json['sourceName'] as String? ?? '',
  sourceIcon: json['sourceIcon'] as String?,
  sourceGroup: json['sourceGroup'] as String?,
  customOrder: (json['customOrder'] as num?)?.toInt() ?? 0,
  enabled: json['enabled'] as bool? ?? true,
  concurrentRate: json['concurrentRate'] as String?,
  header: json['header'] as String?,
  loginUrl: json['loginUrl'] as String?,
  variable: json['variable'] as String?,
  lastUpdateTime: (json['lastUpdateTime'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$RuleSubToJson(RuleSub instance) => <String, dynamic>{
  'sourceUrl': instance.sourceUrl,
  'sourceName': instance.sourceName,
  'sourceIcon': instance.sourceIcon,
  'sourceGroup': instance.sourceGroup,
  'customOrder': instance.customOrder,
  'enabled': instance.enabled,
  'concurrentRate': instance.concurrentRate,
  'header': instance.header,
  'loginUrl': instance.loginUrl,
  'variable': instance.variable,
  'lastUpdateTime': instance.lastUpdateTime,
};
