// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dict_rule.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DictRule _$DictRuleFromJson(Map<String, dynamic> json) => DictRule(
  id: (json['id'] as num?)?.toInt() ?? 0,
  name: json['name'] as String,
  rule: json['rule'] as String?,
  enabled: json['enabled'] as bool? ?? true,
  variable: json['variable'] as String?,
);

Map<String, dynamic> _$DictRuleToJson(DictRule instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'rule': instance.rule,
  'enabled': instance.enabled,
  'variable': instance.variable,
};
