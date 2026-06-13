// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'keyboard_assist.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

KeyboardAssist _$KeyboardAssistFromJson(Map<String, dynamic> json) =>
    KeyboardAssist(
      id: (json['id'] as num?)?.toInt() ?? 0,
      keyEvent: json['keyEvent'] as String? ?? '',
      action: json['action'] as String? ?? '',
      order: (json['order'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$KeyboardAssistToJson(KeyboardAssist instance) =>
    <String, dynamic>{
      'id': instance.id,
      'keyEvent': instance.keyEvent,
      'action': instance.action,
      'order': instance.order,
    };
