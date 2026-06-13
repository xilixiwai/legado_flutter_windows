// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'search_book.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SearchBook _$SearchBookFromJson(Map<String, dynamic> json) => SearchBook(
  bookUrl: json['bookUrl'] as String,
  origin: json['origin'] as String,
  originName: json['originName'] as String? ?? '',
  name: json['name'] as String? ?? '',
  author: json['author'] as String? ?? '',
  kind: json['kind'] as String?,
  coverUrl: json['coverUrl'] as String?,
  intro: json['intro'] as String?,
  type: (json['type'] as num?)?.toInt() ?? 0,
  latestChapterTitle: json['latestChapterTitle'] as String?,
  tocUrl: (json['tocUrl'] as num?)?.toInt() ?? 0,
  time: (json['time'] as num?)?.toInt() ?? 0,
  wordCount: json['wordCount'] as String?,
  originOrder: (json['originOrder'] as num?)?.toInt() ?? 0,
  variable: json['variable'] as String?,
);

Map<String, dynamic> _$SearchBookToJson(SearchBook instance) =>
    <String, dynamic>{
      'bookUrl': instance.bookUrl,
      'origin': instance.origin,
      'originName': instance.originName,
      'name': instance.name,
      'author': instance.author,
      'kind': instance.kind,
      'coverUrl': instance.coverUrl,
      'intro': instance.intro,
      'type': instance.type,
      'latestChapterTitle': instance.latestChapterTitle,
      'tocUrl': instance.tocUrl,
      'time': instance.time,
      'wordCount': instance.wordCount,
      'originOrder': instance.originOrder,
      'variable': instance.variable,
    };
