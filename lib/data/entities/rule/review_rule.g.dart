// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'review_rule.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ReviewRule _$ReviewRuleFromJson(Map<String, dynamic> json) => ReviewRule(
  reviewList: json['reviewList'] as String?,
  reviewSummary: json['reviewSummary'] as String?,
  reviewUrl: json['reviewUrl'] as String?,
  nextReviewUrl: json['nextReviewUrl'] as String?,
  findUri: json['findUri'] as String?,
);

Map<String, dynamic> _$ReviewRuleToJson(ReviewRule instance) =>
    <String, dynamic>{
      'reviewList': instance.reviewList,
      'reviewSummary': instance.reviewSummary,
      'reviewUrl': instance.reviewUrl,
      'nextReviewUrl': instance.nextReviewUrl,
      'findUri': instance.findUri,
    };
