import 'dart:convert';
import 'package:json_annotation/json_annotation.dart';

part 'book_info_rule.g.dart';

@JsonSerializable()
class BookInfoRule {
  final String? init;
  final String? name;
  final String? author;
  final String? coverUrl;
  final String? intro;
  final String? kind;
  final String? wordCount;
  final String? lastChapter;
  final String? tocUrl;
  final String? canReName;
  final String? downloadUrls;
  final String? tag;
  final String? canUpdate;

  const BookInfoRule({
    this.init,
    this.name,
    this.author,
    this.coverUrl,
    this.intro,
    this.kind,
    this.wordCount,
    this.lastChapter,
    this.tocUrl,
    this.canReName,
    this.downloadUrls,
    this.tag,
    this.canUpdate,
  });

  factory BookInfoRule.fromJson(Map<String, dynamic> json) =>
      _$BookInfoRuleFromJson(json);

  Map<String, dynamic> toJson() => _$BookInfoRuleToJson(this);

  factory BookInfoRule.fromJsonString(String jsonString) {
    if (jsonString.isEmpty) return const BookInfoRule();
    try {
      final json = jsonDecode(jsonString) as Map<String, dynamic>;
      return BookInfoRule.fromJson(json);
    } catch (e) {
      return const BookInfoRule();
    }
  }

  BookInfoRule copyWith({
    String? init,
    String? name,
    String? author,
    String? coverUrl,
    String? intro,
    String? kind,
    String? wordCount,
    String? lastChapter,
    String? tocUrl,
    String? canReName,
    String? downloadUrls,
    String? tag,
    String? canUpdate,
  }) {
    return BookInfoRule(
      init: init ?? this.init,
      name: name ?? this.name,
      author: author ?? this.author,
      coverUrl: coverUrl ?? this.coverUrl,
      intro: intro ?? this.intro,
      kind: kind ?? this.kind,
      wordCount: wordCount ?? this.wordCount,
      lastChapter: lastChapter ?? this.lastChapter,
      tocUrl: tocUrl ?? this.tocUrl,
      canReName: canReName ?? this.canReName,
      downloadUrls: downloadUrls ?? this.downloadUrls,
      tag: tag ?? this.tag,
      canUpdate: canUpdate ?? this.canUpdate,
    );
  }

  @override
  String toString() => 'BookInfoRule(name: $name, author: $author)';
}
