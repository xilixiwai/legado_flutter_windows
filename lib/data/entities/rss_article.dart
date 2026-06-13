import 'package:json_annotation/json_annotation.dart';

part 'rss_article.g.dart';

@JsonSerializable()
class RssArticle {
  final String origin;
  final String? sort;
  final String title;
  final String link;
  final String? description;
  final String? image;
  final String? content;
  final String? variable;
  final int pubDate;

  const RssArticle({
    required this.origin,
    this.sort,
    required this.title,
    required this.link,
    this.description,
    this.image,
    this.content,
    this.variable,
    this.pubDate = 0,
  });

  factory RssArticle.fromJson(Map<String, dynamic> json) => _$RssArticleFromJson(json);

  Map<String, dynamic> toJson() => _$RssArticleToJson(this);

  RssArticle copyWith({
    String? origin,
    String? sort,
    String? title,
    String? link,
    String? description,
    String? image,
    String? content,
    String? variable,
    int? pubDate,
  }) {
    return RssArticle(
      origin: origin ?? this.origin,
      sort: sort ?? this.sort,
      title: title ?? this.title,
      link: link ?? this.link,
      description: description ?? this.description,
      image: image ?? this.image,
      content: content ?? this.content,
      variable: variable ?? this.variable,
      pubDate: pubDate ?? this.pubDate,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RssArticle &&
          runtimeType == other.runtimeType &&
          origin == other.origin &&
          link == other.link;

  @override
  int get hashCode => origin.hashCode ^ link.hashCode;

  @override
  String toString() => 'RssArticle(origin: $origin, title: $title, link: $link)';
}