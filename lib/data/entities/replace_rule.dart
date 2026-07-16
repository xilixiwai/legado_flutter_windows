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
  final bool scopeTitle;
  final bool scopeContent;
  final String? excludeScope;
  final int timeoutMillisecond;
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
    this.scopeTitle = false,
    this.scopeContent = true,
    this.excludeScope,
    this.timeoutMillisecond = 3000,
    this.order = 0,
    this.scopeType,
  });

  factory ReplaceRule.fromJson(Map<String, dynamic> json) {
    final normalized = Map<String, dynamic>.from(json);
    normalized['isEnabled'] = _readBool(
      normalized['isEnabled'] ?? normalized['is_enabled'],
      defaultValue: true,
    );
    normalized['isRegex'] = _readBool(
      normalized['isRegex'] ?? normalized['is_regex'],
      defaultValue: false,
    );
    normalized['ignoreCase'] = _readBool(
      normalized['ignoreCase'] ?? normalized['ignore_case'],
      defaultValue: true,
    );
    normalized['bookSourceUrl'] =
        normalized['bookSourceUrl'] ?? normalized['book_source_url'];
    normalized['scopeTitle'] = _readBool(
      normalized['scopeTitle'] ?? normalized['scope_title'],
      defaultValue: false,
    );
    normalized['scopeContent'] = _readBool(
      normalized['scopeContent'] ?? normalized['scope_content'],
      defaultValue: true,
    );
    normalized['excludeScope'] =
        normalized['excludeScope'] ?? normalized['exclude_scope'];
    normalized['order'] = _readInt(
      normalized['order'] ??
          normalized['sortOrder'] ??
          normalized['sort_order'],
      defaultValue: 0,
    );
    normalized['timeoutMillisecond'] = _readInt(
      normalized['timeoutMillisecond'] ?? normalized['timeout_millisecond'],
      defaultValue: 3000,
    );
    normalized['scopeType'] = _readNullableInt(
      normalized['scopeType'] ?? normalized['scope_type'],
    );
    return _$ReplaceRuleFromJson(normalized);
  }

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
    bool? scopeTitle,
    bool? scopeContent,
    String? excludeScope,
    int? timeoutMillisecond,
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
      scopeTitle: scopeTitle ?? this.scopeTitle,
      scopeContent: scopeContent ?? this.scopeContent,
      excludeScope: excludeScope ?? this.excludeScope,
      timeoutMillisecond: timeoutMillisecond ?? this.timeoutMillisecond,
      order: order ?? this.order,
      scopeType: scopeType ?? this.scopeType,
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

  static int _readInt(Object? value, {required int defaultValue}) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? defaultValue;
    return defaultValue;
  }

  static int? _readNullableInt(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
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
