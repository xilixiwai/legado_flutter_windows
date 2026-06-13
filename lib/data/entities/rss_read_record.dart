import 'package:json_annotation/json_annotation.dart';

part 'rss_read_record.g.dart';

@JsonSerializable()
class RssReadRecord {
  final String origin;
  final String link;

  const RssReadRecord({
    required this.origin,
    required this.link,
  });

  factory RssReadRecord.fromJson(Map<String, dynamic> json) => _$RssReadRecordFromJson(json);

  Map<String, dynamic> toJson() => _$RssReadRecordToJson(this);

  RssReadRecord copyWith({
    String? origin,
    String? link,
  }) {
    return RssReadRecord(
      origin: origin ?? this.origin,
      link: link ?? this.link,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RssReadRecord &&
          runtimeType == other.runtimeType &&
          origin == other.origin &&
          link == other.link;

  @override
  int get hashCode => origin.hashCode ^ link.hashCode;

  @override
  String toString() => 'RssReadRecord(origin: $origin, link: $link)';
}