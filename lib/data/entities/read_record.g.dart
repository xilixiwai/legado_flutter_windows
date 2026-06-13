// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'read_record.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReadRecord _$ReadRecordFromJson(Map<String, dynamic> json) => ReadRecord(
  bookUrl: json['bookUrl'] as String,
  readTime: (json['readTime'] as num?)?.toInt() ?? 0,
  readChapter: (json['readChapter'] as num?)?.toInt() ?? 0,
  readPage: (json['readPage'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$ReadRecordToJson(ReadRecord instance) =>
    <String, dynamic>{
      'bookUrl': instance.bookUrl,
      'readTime': instance.readTime,
      'readChapter': instance.readChapter,
      'readPage': instance.readPage,
    };
