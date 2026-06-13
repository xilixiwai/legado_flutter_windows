import 'package:json_annotation/json_annotation.dart';

part 'cache.g.dart';

@JsonSerializable()
class Cache {
  final String key;
  final String? value;
  final int deadline;

  const Cache({
    required this.key,
    this.value,
    this.deadline = 0,
  });

  factory Cache.fromJson(Map<String, dynamic> json) => _$CacheFromJson(json);

  Map<String, dynamic> toJson() => _$CacheToJson(this);

  Cache copyWith({
    String? key,
    String? value,
    int? deadline,
  }) {
    return Cache(
      key: key ?? this.key,
      value: value ?? this.value,
      deadline: deadline ?? this.deadline,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Cache &&
          runtimeType == other.runtimeType &&
          key == other.key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => 'Cache(key: $key, deadline: $deadline)';
}