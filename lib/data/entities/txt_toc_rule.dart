import 'package:json_annotation/json_annotation.dart';

part 'txt_toc_rule.g.dart';

@JsonSerializable()
class TxtTocRule {
  final String name;
  final String? rule;
  final bool isEnabled;
  final String? scope;
  final int? sourceId;
  final String? example;
  final int serialNumber;

  const TxtTocRule({
    required this.name,
    this.rule,
    this.isEnabled = true,
    this.scope,
    this.sourceId,
    this.example,
    this.serialNumber = 0,
  });

  factory TxtTocRule.fromJson(Map<String, dynamic> json) {
    final normalized = Map<String, dynamic>.from(json);
    normalized['isEnabled'] = _readBool(
      normalized['isEnabled'] ?? normalized['enable'],
      defaultValue: true,
    );
    normalized['sourceId'] = _readInt(normalized['sourceId'] ?? normalized['id']);
    normalized['serialNumber'] = _readInt(
          normalized['serialNumber'],
        ) ??
        0;
    return _$TxtTocRuleFromJson(normalized);
  }

  Map<String, dynamic> toJson() => _$TxtTocRuleToJson(this);

  TxtTocRule copyWith({
    String? name,
    String? rule,
    bool? isEnabled,
    String? scope,
    int? sourceId,
    String? example,
    int? serialNumber,
  }) {
    return TxtTocRule(
      name: name ?? this.name,
      rule: rule ?? this.rule,
      isEnabled: isEnabled ?? this.isEnabled,
      scope: scope ?? this.scope,
      sourceId: sourceId ?? this.sourceId,
      example: example ?? this.example,
      serialNumber: serialNumber ?? this.serialNumber,
    );
  }

  static bool _readBool(Object? value, {required bool defaultValue}) {
    if (value == null) return defaultValue;
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final lower = value.toLowerCase();
      if (lower == 'true' || lower == '1') return true;
      if (lower == 'false' || lower == '0') return false;
    }
    return defaultValue;
  }

  static int? _readInt(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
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
