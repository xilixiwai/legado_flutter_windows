import 'package:json_annotation/json_annotation.dart';

part 'dict_rule.g.dart';

@JsonSerializable()
class DictRule {
  final int id;
  final String name;
  final String? rule;
  final bool enabled;
  final String? variable;

  const DictRule({
    this.id = 0,
    required this.name,
    this.rule,
    this.enabled = true,
    this.variable,
  });

  factory DictRule.fromJson(Map<String, dynamic> json) => _$DictRuleFromJson(json);

  Map<String, dynamic> toJson() => _$DictRuleToJson(this);

  DictRule copyWith({
    int? id,
    String? name,
    String? rule,
    bool? enabled,
    String? variable,
  }) {
    return DictRule(
      id: id ?? this.id,
      name: name ?? this.name,
      rule: rule ?? this.rule,
      enabled: enabled ?? this.enabled,
      variable: variable ?? this.variable,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DictRule &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'DictRule(id: $id, name: $name)';
}