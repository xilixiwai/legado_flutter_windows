// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_article.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RssArticle _$RssArticleFromJson(Map<String, dynamic> json) => RssArticle(
  origin: json['origin'] as String,
  sort: json['sort'] as String?,
  title: json['title'] as String,
  link: json['link'] as String,
  description: json['description'] as String?,
  image: json['image'] as String?,
  content: json['content'] as String?,
  variable: json['variable'] as String?,
  pubDate: (json['pubDate'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$RssArticleToJson(RssArticle instance) =>
    <String, dynamic>{
      'origin': instance.origin,
      'sort': instance.sort,
      'title': instance.title,
      'link': instance.link,
      'description': instance.description,
      'image': instance.image,
      'content': instance.content,
      'variable': instance.variable,
      'pubDate': instance.pubDate,
    };
