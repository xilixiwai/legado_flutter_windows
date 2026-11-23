import 'package:json_annotation/json_annotation.dart';
import 'base_source.dart';

part 'rss_source.g.dart';

@JsonSerializable()
class RssSource implements BaseSource {
  @override
  final String sourceUrl;
  @override
  final String sourceName;
  final String? sourceIcon;

  /// Whether the shared source cookie jar participates in RSS HTTP requests.
  /// Android defaults this field to true for legacy and newly imported sources.
  @JsonKey(defaultValue: true)
  final bool? enabledCookieJar;
  @override
  final String? sourceGroup;
  @override
  final int customOrder;
  @override
  final bool enabled;
  final String? singleUrl;
  @override
  final int lastUpdateTime;
  final int sort;
  @override
  final String? concurrentRate;
  @override
  final String? header;
  @override
  final String? loginUrl;
  @override
  final String? variable;
  final String? jsLib;

  const RssSource({
    required this.sourceUrl,
    this.sourceName = '',
    this.sourceIcon,
    this.enabledCookieJar = true,
    this.sourceGroup,
    this.customOrder = 0,
    this.enabled = true,
    this.singleUrl,
    this.lastUpdateTime = 0,
    this.sort = 0,
    this.concurrentRate,
    this.header,
    this.loginUrl,
    this.variable,
    this.jsLib,
  });

  factory RssSource.fromJson(Map<String, dynamic> json) =>
      _$RssSourceFromJson(json);

  Map<String, dynamic> toJson() => _$RssSourceToJson(this);

  RssSource copyWith({
    String? sourceUrl,
    String? sourceName,
    String? sourceIcon,
    bool? enabledCookieJar,
    String? sourceGroup,
    int? customOrder,
    bool? enabled,
    String? singleUrl,
    int? lastUpdateTime,
    int? sort,
    String? concurrentRate,
    String? header,
    String? loginUrl,
    String? variable,
    String? jsLib,
  }) {
    return RssSource(
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sourceName: sourceName ?? this.sourceName,
      sourceIcon: sourceIcon ?? this.sourceIcon,
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      sourceGroup: sourceGroup ?? this.sourceGroup,
      customOrder: customOrder ?? this.customOrder,
      enabled: enabled ?? this.enabled,
      singleUrl: singleUrl ?? this.singleUrl,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      sort: sort ?? this.sort,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      header: header ?? this.header,
      loginUrl: loginUrl ?? this.loginUrl,
      variable: variable ?? this.variable,
      jsLib: jsLib ?? this.jsLib,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RssSource &&
          runtimeType == other.runtimeType &&
          sourceUrl == other.sourceUrl;

  @override
  int get hashCode => sourceUrl.hashCode;

  @override
  String toString() =>
      'RssSource(sourceUrl: $sourceUrl, sourceName: $sourceName)';
}
