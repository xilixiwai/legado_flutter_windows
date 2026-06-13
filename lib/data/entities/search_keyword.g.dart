// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'search_keyword.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SearchKeyword _$SearchKeywordFromJson(Map<String, dynamic> json) =>
    SearchKeyword(
      id: (json['id'] as num?)?.toInt() ?? 0,
      word: json['word'] as String? ?? '',
      usage: (json['usage'] as num?)?.toInt() ?? 0,
      lastUseTime: (json['lastUseTime'] as num?)?.toInt() ?? 0,
      isRegex: json['isRegex'] as bool? ?? false,
    );

Map<String, dynamic> _$SearchKeywordToJson(SearchKeyword instance) =>
    <String, dynamic>{
      'id': instance.id,
      'word': instance.word,
      'usage': instance.usage,
      'lastUseTime': instance.lastUseTime,
      'isRegex': instance.isRegex,
    };
