import 'package:json_annotation/json_annotation.dart';
import 'base_source.dart';

part 'rule_sub.g.dart';

@JsonSerializable()
class RuleSub implements BaseSource {
  @override
  final String sourceUrl;
  @override
  final String sourceName;
  final String? sourceIcon;
  @override
  final String? sourceGroup;
  @override
  final int customOrder;
  @override
  final bool enabled;
  @override
  final String? concurrentRate;
  @override
  final String? header;
  @override
  final String? loginUrl;
  @override
  final String? variable;
  @override
  final int lastUpdateTime;

  const RuleSub({
    required this.sourceUrl,
    this.sourceName = '',
    this.sourceIcon,
    this.sourceGroup,
    this.customOrder = 0,
    this.enabled = true,
    this.concurrentRate,
    this.header,
    this.loginUrl,
    this.variable,
    this.lastUpdateTime = 0,
  });

  factory RuleSub.fromJson(Map<String, dynamic> json) => _$RuleSubFromJson(json);

  Map<String, dynamic> toJson() => _$RuleSubToJson(this);

  RuleSub copyWith({
    String? sourceUrl,
    String? sourceName,
    String? sourceIcon,
    String? sourceGroup,
    int? customOrder,
    bool? enabled,
    String? concurrentRate,
    String? header,
    String? loginUrl,
    String? variable,
    int? lastUpdateTime,
  }) {
    return RuleSub(
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sourceName: sourceName ?? this.sourceName,
      sourceIcon: sourceIcon ?? this.sourceIcon,
      sourceGroup: sourceGroup ?? this.sourceGroup,
      customOrder: customOrder ?? this.customOrder,
      enabled: enabled ?? this.enabled,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      header: header ?? this.header,
      loginUrl: loginUrl ?? this.loginUrl,
      variable: variable ?? this.variable,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RuleSub &&
          runtimeType == other.runtimeType &&
          sourceUrl == other.sourceUrl;

  @override
  int get hashCode => sourceUrl.hashCode;

  @override
  String toString() => 'RuleSub(sourceUrl: $sourceUrl, sourceName: $sourceName)';
}