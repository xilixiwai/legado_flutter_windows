import 'dart:convert';
import 'package:json_annotation/json_annotation.dart';
import 'search_rule.dart';

part 'explore_rule.g.dart';

@JsonSerializable()
class ExploreRule {
  final String? bookList;
  final String? name;
  final String? author;
  final String? bookUrl;
  final String? coverUrl;
  final String? intro;
  final String? kind;
  final String? wordCount;
  final String? lastChapter;
  final String? tag;

  const ExploreRule({
    this.bookList,
    this.name,
    this.author,
    this.bookUrl,
    this.coverUrl,
    this.intro,
    this.kind,
    this.wordCount,
    this.lastChapter,
    this.tag,
  });

  factory ExploreRule.fromJson(Map<String, dynamic> json) => _$ExploreRuleFromJson(json);

  Map<String, dynamic> toJson() => _$ExploreRuleToJson(this);

  factory ExploreRule.fromJsonString(String jsonString) {
    if (jsonString.isEmpty) return const ExploreRule();
    try {
      final json = jsonDecode(jsonString) as Map<String, dynamic>;
      return ExploreRule.fromJson(json);
    } catch (e) {
      return const ExploreRule();
    }
  }

  ExploreRule copyWith({
    String? bookList,
    String? name,
    String? author,
    String? bookUrl,
    String? coverUrl,
    String? intro,
    String? kind,
    String? wordCount,
    String? lastChapter,
    String? tag,
  }) {
    return ExploreRule(
      bookList: bookList ?? this.bookList,
      name: name ?? this.name,
      author: author ?? this.author,
      bookUrl: bookUrl ?? this.bookUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      intro: intro ?? this.intro,
      kind: kind ?? this.kind,
      wordCount: wordCount ?? this.wordCount,
      lastChapter: lastChapter ?? this.lastChapter,
      tag: tag ?? this.tag,
    );
  }

  /// 合并搜索规则：explore 字段为空时从 searchRule 取值
  ExploreRule mergeWithSearch(SearchRule? searchRule) {
    if (searchRule == null) return this;
    return ExploreRule(
      bookList: _fallback(bookList, searchRule.bookList),
      name: _fallback(name, searchRule.name),
      author: _fallback(author, searchRule.author),
      bookUrl: _fallback(bookUrl, searchRule.bookUrl),
      coverUrl: _fallback(coverUrl, searchRule.coverUrl),
      intro: _fallback(intro, searchRule.intro),
      kind: _fallback(kind, searchRule.kind),
      wordCount: _fallback(wordCount, searchRule.wordCount),
      lastChapter: _fallback(lastChapter, searchRule.lastChapter),
      tag: _fallback(tag, searchRule.tag),
    );
  }

  static String? _fallback(String? primary, String? secondary) {
    if (primary != null && primary.isNotEmpty) return primary;
    return secondary;
  }

  bool get isEmpty => bookList == null || bookList!.isEmpty;

  @override
  String toString() => 'ExploreRule(bookList: $bookList, name: $name)';
}
