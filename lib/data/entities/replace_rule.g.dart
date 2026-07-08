// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'replace_rule.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReplaceRule _$ReplaceRuleFromJson(Map<String, dynamic> json) => ReplaceRule(
  id: (json['id'] as num?)?.toInt() ?? 0,
  isEnabled: json['isEnabled'] as bool? ?? true,
  name: json['name'] as String? ?? '',
  group: json['group'] as String?,
  pattern: json['pattern'] as String? ?? '',
  replacement: json['replacement'] as String? ?? '',
  isRegex: json['isRegex'] as bool? ?? false,
  ignoreCase: json['ignoreCase'] as bool? ?? true,
  bookSourceUrl: json['bookSourceUrl'] as String? ?? '',
  scope: json['scope'] as String?,
  scopeTitle: json['scopeTitle'] as bool? ?? false,
  scopeContent: json['scopeContent'] as bool? ?? true,
  excludeScope: json['excludeScope'] as String?,
  timeoutMillisecond: (json['timeoutMillisecond'] as num?)?.toInt() ?? 3000,
  order: (json['order'] as num?)?.toInt() ?? 0,
  scopeType: (json['scopeType'] as num?)?.toInt(),
);

Map<String, dynamic> _$ReplaceRuleToJson(ReplaceRule instance) =>
    <String, dynamic>{
      'id': instance.id,
      'isEnabled': instance.isEnabled,
      'name': instance.name,
      'group': instance.group,
      'pattern': instance.pattern,
      'replacement': instance.replacement,
      'isRegex': instance.isRegex,
      'ignoreCase': instance.ignoreCase,
      'bookSourceUrl': instance.bookSourceUrl,
      'scope': instance.scope,
      'scopeTitle': instance.scopeTitle,
      'scopeContent': instance.scopeContent,
      'excludeScope': instance.excludeScope,
      'timeoutMillisecond': instance.timeoutMillisecond,
      'order': instance.order,
      'scopeType': instance.scopeType,
    };
