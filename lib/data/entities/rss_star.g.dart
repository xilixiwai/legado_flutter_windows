// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_star.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RssStar _$RssStarFromJson(Map<String, dynamic> json) => RssStar(
  id: (json['id'] as num?)?.toInt() ?? 0,
  origin: json['origin'] as String,
  sort: json['sort'] as String?,
  title: json['title'] as String,
  link: json['link'] as String,
  description: json['description'] as String?,
  image: json['image'] as String?,
  content: json['content'] as String?,
  variable: json['variable'] as String?,
  pubDate: (json['pubDate'] as num?)?.toInt() ?? 0,
  starDate: (json['starDate'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$RssStarToJson(RssStar instance) => <String, dynamic>{
  'id': instance.id,
  'origin': instance.origin,
  'sort': instance.sort,
  'title': instance.title,
  'link': instance.link,
  'description': instance.description,
  'image': instance.image,
  'content': instance.content,
  'variable': instance.variable,
  'pubDate': instance.pubDate,
  'starDate': instance.starDate,
};
