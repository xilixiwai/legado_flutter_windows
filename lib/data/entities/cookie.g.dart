// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cookie.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Cookie _$CookieFromJson(Map<String, dynamic> json) => Cookie(
  host: json['host'] as String,
  cookie: json['cookie'] as String? ?? '',
);

Map<String, dynamic> _$CookieToJson(Cookie instance) => <String, dynamic>{
  'host': instance.host,
  'cookie': instance.cookie,
};
