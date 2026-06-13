import 'package:json_annotation/json_annotation.dart';

part 'replace_rule.g.dart';

@JsonSerializable()
class ReplaceRule {
  final int id;
  final bool isEnabled;
  final String name;
  final String? group;
  final String pattern;
  final String replacement;
  final bool isRegex;
  final bool ignoreCase;
  final String bookSourceUrl;
  final String? scope;
  final int order;
  final int? scopeType;

  const ReplaceRule({
    this.id = 0,
    this.isEnabled = true,
    this.name = '',
    this.group,
    this.pattern = '',
    this.replacement = '',
    this.isRegex = false,
    this.ignoreCase = true,
    this.bookSourceUrl = '',
    this.scope,
    this.order = 0,
    this.scopeType,
  });

  factory ReplaceRule.fromJson(Map<String, dynamic> json) => _$ReplaceRuleFromJson(json);

  Map<String, dynamic> toJson() => _$ReplaceRuleToJson(this);

  ReplaceRule copyWith({
    int? id,
    bool? isEnabled,
    String? name,
    String? group,
    String? pattern,
    String? replacement,
    bool? isRegex,
    bool? ignoreCase,
    String? bookSourceUrl,
    String? scope,
    int? order,
    int? scopeType,
  }) {
    return ReplaceRule(
      id: id ?? this.id,
      isEnabled: isEnabled ?? this.isEnabled,
      name: name ?? this.name,
      group: group ?? this.group,
      pattern: pattern ?? this.pattern,
      replacement: replacement ?? this.replacement,
      isRegex: isRegex ?? this.isRegex,
      ignoreCase: ignoreCase ?? this.ignoreCase,
      bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
      scope: scope ?? this.scope,
      order: order ?? this.order,
      scopeType: scopeType ?? this.scopeType,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReplaceRule &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'ReplaceRule(id: $id, name: $name, pattern: $pattern)';
}