import 'package:json_annotation/json_annotation.dart';

part 'search_keyword.g.dart';

@JsonSerializable()
class SearchKeyword {
  final int id;
  final String word;
  final int usage;
  final int lastUseTime;
  final bool isRegex;

  const SearchKeyword({
    this.id = 0,
    this.word = '',
    this.usage = 0,
    this.lastUseTime = 0,
    this.isRegex = false,
  });

  factory SearchKeyword.fromJson(Map<String, dynamic> json) => _$SearchKeywordFromJson(json);

  Map<String, dynamic> toJson() => _$SearchKeywordToJson(this);

  SearchKeyword copyWith({
    int? id,
    String? word,
    int? usage,
    int? lastUseTime,
    bool? isRegex,
  }) {
    return SearchKeyword(
      id: id ?? this.id,
      word: word ?? this.word,
      usage: usage ?? this.usage,
      lastUseTime: lastUseTime ?? this.lastUseTime,
      isRegex: isRegex ?? this.isRegex,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SearchKeyword &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'SearchKeyword(id: $id, word: $word, usage: $usage)';
}