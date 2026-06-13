// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'server.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Server _$ServerFromJson(Map<String, dynamic> json) => Server(
  name: json['name'] as String,
  host: json['host'] as String? ?? '',
  port: (json['port'] as num?)?.toInt() ?? 1122,
  secretKey: json['secretKey'] as String? ?? '',
  enabled: json['enabled'] as bool? ?? false,
  variable: json['variable'] as String?,
);

Map<String, dynamic> _$ServerToJson(Server instance) => <String, dynamic>{
  'name': instance.name,
  'host': instance.host,
  'port': instance.port,
  'secretKey': instance.secretKey,
  'enabled': instance.enabled,
  'variable': instance.variable,
};
