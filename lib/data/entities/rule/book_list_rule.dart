import 'dart:convert';
import 'package:json_annotation/json_annotation.dart';

part 'book_list_rule.g.dart';

@JsonSerializable()
class BookListRule {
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

  const BookListRule({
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

  factory BookListRule.fromJson(Map<String, dynamic> json) => _$BookListRuleFromJson(json);

  Map<String, dynamic> toJson() => _$BookListRuleToJson(this);

  factory BookListRule.fromJsonString(String jsonString) {
    if (jsonString.isEmpty) return const BookListRule();
    try {
      final json = jsonDecode(jsonString) as Map<String, dynamic>;
      return BookListRule.fromJson(json);
    } catch (e) {
      return const BookListRule();
    }
  }

  BookListRule copyWith({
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
    return BookListRule(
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

  @override
  String toString() => 'BookListRule(bookList: $bookList, name: $name)';
}