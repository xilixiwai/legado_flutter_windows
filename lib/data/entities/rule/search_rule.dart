import 'dart:convert';
import 'package:json_annotation/json_annotation.dart';

part 'search_rule.g.dart';

@JsonSerializable()
class SearchRule {
  final String? bookList;
  final String? name;
  final String? author;
  final String? bookUrl;
  final String? coverUrl;
  final String? intro;
  final String? kind;
  final String? wordCount;
  final String? lastChapter;
  final String? tocUrl;
  final String? tag;
  final String? bookSourceUrl;

  const SearchRule({
    this.bookList,
    this.name,
    this.author,
    this.bookUrl,
    this.coverUrl,
    this.intro,
    this.kind,
    this.wordCount,
    this.lastChapter,
    this.tocUrl,
    this.tag,
    this.bookSourceUrl,
  });

  factory SearchRule.fromJson(Map<String, dynamic> json) => _$SearchRuleFromJson(json);

  Map<String, dynamic> toJson() => _$SearchRuleToJson(this);

  factory SearchRule.fromJsonString(String jsonString) {
    if (jsonString.isEmpty) return const SearchRule();
    try {
      final json = jsonDecode(jsonString) as Map<String, dynamic>;
      return SearchRule.fromJson(json);
    } catch (e) {
      return const SearchRule();
    }
  }

  SearchRule copyWith({
    String? bookList,
    String? name,
    String? author,
    String? bookUrl,
    String? coverUrl,
    String? intro,
    String? kind,
    String? wordCount,
    String? lastChapter,
    String? tocUrl,
    String? tag,
    String? bookSourceUrl,
  }) {
    return SearchRule(
      bookList: bookList ?? this.bookList,
      name: name ?? this.name,
      author: author ?? this.author,
      bookUrl: bookUrl ?? this.bookUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      intro: intro ?? this.intro,
      kind: kind ?? this.kind,
      wordCount: wordCount ?? this.wordCount,
      lastChapter: lastChapter ?? this.lastChapter,
      tocUrl: tocUrl ?? this.tocUrl,
      tag: tag ?? this.tag,
      bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
    );
  }

  @override
  String toString() => 'SearchRule(bookList: $bookList, name: $name)';
}
