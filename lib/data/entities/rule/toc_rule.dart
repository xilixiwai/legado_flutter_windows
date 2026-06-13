import 'dart:convert';
import 'package:json_annotation/json_annotation.dart';

part 'toc_rule.g.dart';

@JsonSerializable()
class TocRule {
  final String? chapterList;
  final String? chapterName;
  final String? chapterUrl;
  final String? isVip;
  final String? isPay;
  final String? updateTime;
  final String? tag;
  final String? wordCount;
  final String? nextTocUrl;

  const TocRule({
    this.chapterList,
    this.chapterName,
    this.chapterUrl,
    this.isVip,
    this.isPay,
    this.updateTime,
    this.tag,
    this.wordCount,
    this.nextTocUrl,
  });

  factory TocRule.fromJson(Map<String, dynamic> json) => _$TocRuleFromJson(json);

  Map<String, dynamic> toJson() => _$TocRuleToJson(this);

  factory TocRule.fromJsonString(String jsonString) {
    if (jsonString.isEmpty) return const TocRule();
    try {
      final json = jsonDecode(jsonString) as Map<String, dynamic>;
      return TocRule.fromJson(json);
    } catch (e) {
      return const TocRule();
    }
  }

  TocRule copyWith({
    String? chapterList,
    String? chapterName,
    String? chapterUrl,
    String? isVip,
    String? isPay,
    String? updateTime,
    String? tag,
    String? wordCount,
    String? nextTocUrl,
  }) {
    return TocRule(
      chapterList: chapterList ?? this.chapterList,
      chapterName: chapterName ?? this.chapterName,
      chapterUrl: chapterUrl ?? this.chapterUrl,
      isVip: isVip ?? this.isVip,
      isPay: isPay ?? this.isPay,
      updateTime: updateTime ?? this.updateTime,
      tag: tag ?? this.tag,
      wordCount: wordCount ?? this.wordCount,
      nextTocUrl: nextTocUrl ?? this.nextTocUrl,
    );
  }

  @override
  String toString() => 'TocRule(chapterList: $chapterList, chapterName: $chapterName)';
}
