import 'package:json_annotation/json_annotation.dart';

part 'server.g.dart';

@JsonSerializable()
class Server {
  final String name;
  final String host;
  final int port;
  final String secretKey;
  final bool enabled;
  final String? variable;

  const Server({
    required this.name,
    this.host = '',
    this.port = 1122,
    this.secretKey = '',
    this.enabled = false,
    this.variable,
  });

  factory Server.fromJson(Map<String, dynamic> json) => _$ServerFromJson(json);

  Map<String, dynamic> toJson() => _$ServerToJson(this);

  Server copyWith({
    String? name,
    String? host,
    int? port,
    String? secretKey,
    bool? enabled,
    String? variable,
  }) {
    return Server(
      name: name ?? this.name,
      host: host ?? this.host,
      port: port ?? this.port,
      secretKey: secretKey ?? this.secretKey,
      enabled: enabled ?? this.enabled,
      variable: variable ?? this.variable,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Server &&
          runtimeType == other.runtimeType &&
          name == other.name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'Server(name: $name, host: $host, port: $port)';
}
