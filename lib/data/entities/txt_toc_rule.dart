import 'package:json_annotation/json_annotation.dart';

part 'txt_toc_rule.g.dart';

@JsonSerializable()
class TxtTocRule {
  final String name;
  final String? rule;
  final bool isEnabled;
  final String? scope;

  const TxtTocRule({
    required this.name,
    this.rule,
    this.isEnabled = true,
    this.scope,
  });

  factory TxtTocRule.fromJson(Map<String, dynamic> json) => _$TxtTocRuleFromJson(json);

  Map<String, dynamic> toJson() => _$TxtTocRuleToJson(this);

  TxtTocRule copyWith({
    String? name,
    String? rule,
    bool? isEnabled,
    String? scope,
  }) {
    return TxtTocRule(
      name: name ?? this.name,
      rule: rule ?? this.rule,
      isEnabled: isEnabled ?? this.isEnabled,
      scope: scope ?? this.scope,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TxtTocRule &&
          runtimeType == other.runtimeType &&
          name == other.name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'TxtTocRule(name: $name, isEnabled: $isEnabled)';
}