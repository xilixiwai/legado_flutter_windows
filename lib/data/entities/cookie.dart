import 'package:json_annotation/json_annotation.dart';

part 'cookie.g.dart';

@JsonSerializable()
class Cookie {
  final String host;
  final String cookie;

  const Cookie({
    required this.host,
    this.cookie = '',
  });

  factory Cookie.fromJson(Map<String, dynamic> json) => _$CookieFromJson(json);

  Map<String, dynamic> toJson() => _$CookieToJson(this);

  Cookie copyWith({
    String? host,
    String? cookie,
  }) {
    return Cookie(
      host: host ?? this.host,
      cookie: cookie ?? this.cookie,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Cookie &&
          runtimeType == other.runtimeType &&
          host == other.host;

  @override
  int get hashCode => host.hashCode;

  @override
  String toString() => 'Cookie(host: $host)';
}
