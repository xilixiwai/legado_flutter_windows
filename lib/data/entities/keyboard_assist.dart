import 'package:json_annotation/json_annotation.dart';

part 'keyboard_assist.g.dart';

@JsonSerializable()
class KeyboardAssist {
  final int id;
  final String keyEvent;
  final String action;
  final int order;

  const KeyboardAssist({
    this.id = 0,
    this.keyEvent = '',
    this.action = '',
    this.order = 0,
  });

  factory KeyboardAssist.fromJson(Map<String, dynamic> json) => _$KeyboardAssistFromJson(json);

  Map<String, dynamic> toJson() => _$KeyboardAssistToJson(this);

  KeyboardAssist copyWith({
    int? id,
    String? keyEvent,
    String? action,
    int? order,
  }) {
    return KeyboardAssist(
      id: id ?? this.id,
      keyEvent: keyEvent ?? this.keyEvent,
      action: action ?? this.action,
      order: order ?? this.order,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeyboardAssist &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'KeyboardAssist(id: $id, keyEvent: $keyEvent, action: $action)';
}
