// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'txt_toc_rule.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TxtTocRule _$TxtTocRuleFromJson(Map<String, dynamic> json) => TxtTocRule(
  name: json['name'] as String,
  rule: json['rule'] as String?,
  isEnabled: json['isEnabled'] as bool? ?? true,
  scope: json['scope'] as String?,
);

Map<String, dynamic> _$TxtTocRuleToJson(TxtTocRule instance) =>
    <String, dynamic>{
      'name': instance.name,
      'rule': instance.rule,
      'isEnabled': instance.isEnabled,
      'scope': instance.scope,
    };
