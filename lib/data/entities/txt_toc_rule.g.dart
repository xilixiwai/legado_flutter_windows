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
  sourceId: (json['sourceId'] as num?)?.toInt(),
  example: json['example'] as String?,
  serialNumber: (json['serialNumber'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$TxtTocRuleToJson(TxtTocRule instance) =>
    <String, dynamic>{
      'name': instance.name,
      'rule': instance.rule,
      'isEnabled': instance.isEnabled,
      'scope': instance.scope,
      'sourceId': instance.sourceId,
      'example': instance.example,
      'serialNumber': instance.serialNumber,
    };
