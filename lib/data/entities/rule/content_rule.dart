import 'dart:convert';
import 'package:json_annotation/json_annotation.dart';

part 'content_rule.g.dart';

@JsonSerializable()
class ContentRule {
  final String? content;
  final String? title;
  final String? nextContentUrl;
  final String? image;
  final String? replaceRegex;
  final String? imageStyle;
  final String? payAction;
  final String? sourceRegex;
  final String? webJs;

  const ContentRule({
    this.content,
    this.title,
    this.nextContentUrl,
    this.image,
    this.replaceRegex,
    this.imageStyle,
    this.payAction,
    this.sourceRegex,
    this.webJs,
  });

  factory ContentRule.fromJson(Map<String, dynamic> json) => _$ContentRuleFromJson(json);

  Map<String, dynamic> toJson() => _$ContentRuleToJson(this);

  factory ContentRule.fromJsonString(String jsonString) {
    if (jsonString.isEmpty) return const ContentRule();
    try {
      final json = jsonDecode(jsonString) as Map<String, dynamic>;
      return ContentRule.fromJson(json);
    } catch (e) {
      return const ContentRule();
    }
  }

  ContentRule copyWith({
    String? content,
    String? title,
    String? nextContentUrl,
    String? image,
    String? replaceRegex,
    String? imageStyle,
    String? payAction,
    String? sourceRegex,
    String? webJs,
  }) {
    return ContentRule(
      content: content ?? this.content,
      title: title ?? this.title,
      nextContentUrl: nextContentUrl ?? this.nextContentUrl,
      image: image ?? this.image,
      replaceRegex: replaceRegex ?? this.replaceRegex,
      imageStyle: imageStyle ?? this.imageStyle,
      payAction: payAction ?? this.payAction,
      sourceRegex: sourceRegex ?? this.sourceRegex,
      webJs: webJs ?? this.webJs,
    );
  }

  @override
  String toString() => 'ContentRule(content: $content, title: $title)';
}
