import 'dart:convert';
import 'package:json_annotation/json_annotation.dart';

part 'toc_rule.g.dart';

@JsonSerializable()
class TocRule {
  final String? chapterList;
  final String? chapterName;
  final String? chapterUrl;
  final String? preUpdateJs;
  final String? formatJs;
  final String? isVolume;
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
    this.preUpdateJs,
    this.formatJs,
    this.isVolume,
    this.isVip,
    this.isPay,
    this.updateTime,
    this.tag,
    this.wordCount,
    this.nextTocUrl,
  });

  factory TocRule.fromJson(Map<String, dynamic> json) => TocRule(
    chapterList: json['chapterList'] as String?,
    chapterName: json['chapterName'] as String?,
    chapterUrl: json['chapterUrl'] as String?,
    preUpdateJs: json['preUpdateJs'] as String?,
    formatJs: json['formatJs'] as String?,
    isVolume: json['isVolume'] as String?,
    isVip: json['isVip'] as String?,
    isPay: json['isPay'] as String?,
    updateTime: json['updateTime'] as String?,
    tag: json['tag'] as String?,
    wordCount: json['wordCount'] as String?,
    nextTocUrl: json['nextTocUrl'] as String?,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'chapterList': chapterList,
    'chapterName': chapterName,
    'chapterUrl': chapterUrl,
    'preUpdateJs': preUpdateJs,
    'formatJs': formatJs,
    'isVolume': isVolume,
    'isVip': isVip,
    'isPay': isPay,
    'updateTime': updateTime,
    'tag': tag,
    'wordCount': wordCount,
    'nextTocUrl': nextTocUrl,
  };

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
    String? preUpdateJs,
    String? formatJs,
    String? isVolume,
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
      preUpdateJs: preUpdateJs ?? this.preUpdateJs,
      formatJs: formatJs ?? this.formatJs,
      isVolume: isVolume ?? this.isVolume,
      isVip: isVip ?? this.isVip,
      isPay: isPay ?? this.isPay,
      updateTime: updateTime ?? this.updateTime,
      tag: tag ?? this.tag,
      wordCount: wordCount ?? this.wordCount,
      nextTocUrl: nextTocUrl ?? this.nextTocUrl,
    );
  }

  @override
  String toString() =>
      'TocRule(chapterList: $chapterList, chapterName: $chapterName)';
}
