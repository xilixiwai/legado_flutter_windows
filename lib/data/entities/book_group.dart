import 'package:json_annotation/json_annotation.dart';

part 'book_group.g.dart';

@JsonSerializable()
class BookGroup {
  final int groupId;
  final String groupName;
  final bool show;
  final int order;
  final String? cover;
  final String? variable;
  final int? bookSort;
  final int? bookOrder;

  const BookGroup({
    required this.groupId,
    this.groupName = '',
    this.show = true,
    this.order = 0,
    this.cover,
    this.variable,
    this.bookSort,
    this.bookOrder,
  });

  factory BookGroup.fromJson(Map<String, dynamic> json) => _$BookGroupFromJson(json);

  Map<String, dynamic> toJson() => _$BookGroupToJson(this);

  BookGroup copyWith({
    int? groupId,
    String? groupName,
    bool? show,
    int? order,
    String? cover,
    String? variable,
    int? bookSort,
    int? bookOrder,
  }) {
    return BookGroup(
      groupId: groupId ?? this.groupId,
      groupName: groupName ?? this.groupName,
      show: show ?? this.show,
      order: order ?? this.order,
      cover: cover ?? this.cover,
      variable: variable ?? this.variable,
      bookSort: bookSort ?? this.bookSort,
      bookOrder: bookOrder ?? this.bookOrder,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BookGroup &&
          runtimeType == other.runtimeType &&
          groupId == other.groupId;

  @override
  int get hashCode => groupId.hashCode;

  @override
  String toString() => 'BookGroup(groupId: $groupId, groupName: $groupName)';
}