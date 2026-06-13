// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_group.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

BookGroup _$BookGroupFromJson(Map<String, dynamic> json) => BookGroup(
  groupId: (json['groupId'] as num).toInt(),
  groupName: json['groupName'] as String? ?? '',
  show: json['show'] as bool? ?? true,
  order: (json['order'] as num?)?.toInt() ?? 0,
  cover: json['cover'] as String?,
  variable: json['variable'] as String?,
  bookSort: (json['bookSort'] as num?)?.toInt(),
  bookOrder: (json['bookOrder'] as num?)?.toInt(),
);

Map<String, dynamic> _$BookGroupToJson(BookGroup instance) => <String, dynamic>{
  'groupId': instance.groupId,
  'groupName': instance.groupName,
  'show': instance.show,
  'order': instance.order,
  'cover': instance.cover,
  'variable': instance.variable,
  'bookSort': instance.bookSort,
  'bookOrder': instance.bookOrder,
};
