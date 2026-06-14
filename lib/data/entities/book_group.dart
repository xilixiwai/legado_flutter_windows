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
  @JsonKey(includeFromJson: false, includeToJson: false)
  final bool isSystem;

  // 系统分组 ID 常量（与数据库默认值一致）
  static const int idAll = -1;
  static const int idLocal = -2;
  static const int idAudio = -3;
  static const int idOnlineUngrouped = -4;
  static const int idLocalUngrouped = -5;
  static const int idUpdateFailed = -11;

  /// 所有系统分组 ID
  static const Set<int> systemGroupIds = {
    idAll, idLocal, idAudio, idOnlineUngrouped, idLocalUngrouped, idUpdateFailed,
  };

  const BookGroup({
    required this.groupId,
    this.groupName = '',
    this.show = true,
    this.order = 0,
    this.cover,
    this.variable,
    this.bookSort,
    this.bookOrder,
    this.isSystem = false,
  });

  factory BookGroup.fromJson(Map<String, dynamic> json) {
    final group = _$BookGroupFromJson(json);
    // 系统分组通过 groupId 判断
    return BookGroup(
      groupId: group.groupId,
      groupName: group.groupName,
      show: group.show,
      order: group.order,
      cover: group.cover,
      variable: group.variable,
      bookSort: group.bookSort,
      bookOrder: group.bookOrder,
      isSystem: systemGroupIds.contains(group.groupId),
    );
  }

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
    bool? isSystem,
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
      isSystem: isSystem ?? this.isSystem,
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
  String toString() => 'BookGroup(groupId: $groupId, groupName: $groupName, isSystem: $isSystem)';
}