import 'dart:convert';
import 'package:json_annotation/json_annotation.dart';

part 'review_rule.g.dart';

@JsonSerializable()
class ReviewRule {
  final String? reviewList;
  final String? reviewSummary;
  final String? reviewUrl;
  final String? nextReviewUrl;
  final String? findUri;

  const ReviewRule({
    this.reviewList,
    this.reviewSummary,
    this.reviewUrl,
    this.nextReviewUrl,
    this.findUri,
  });

  factory ReviewRule.fromJson(Map<String, dynamic> json) => _$ReviewRuleFromJson(json);

  Map<String, dynamic> toJson() => _$ReviewRuleToJson(this);

  factory ReviewRule.fromJsonString(String jsonString) {
    if (jsonString.isEmpty) return const ReviewRule();
    try {
      final json = jsonDecode(jsonString) as Map<String, dynamic>;
      return ReviewRule.fromJson(json);
    } catch (e) {
      return const ReviewRule();
    }
  }

  ReviewRule copyWith({
    String? reviewList,
    String? reviewSummary,
    String? reviewUrl,
    String? nextReviewUrl,
    String? findUri,
  }) {
    return ReviewRule(
      reviewList: reviewList ?? this.reviewList,
      reviewSummary: reviewSummary ?? this.reviewSummary,
      reviewUrl: reviewUrl ?? this.reviewUrl,
      nextReviewUrl: nextReviewUrl ?? this.nextReviewUrl,
      findUri: findUri ?? this.findUri,
    );
  }

  @override
  String toString() => 'ReviewRule(reviewList: $reviewList, reviewSummary: $reviewSummary)';
}