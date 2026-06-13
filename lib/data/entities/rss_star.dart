import 'package:json_annotation/json_annotation.dart';

part 'rss_star.g.dart';

@JsonSerializable()
class RssStar {
  final int id;
  final String origin;
  final String? sort;
  final String title;
  final String link;
  final String? description;
  final String? image;
  final String? content;
  final String? variable;
  final int pubDate;
  final int starDate;

  const RssStar({
    this.id = 0,
    required this.origin,
    this.sort,
    required this.title,
    required this.link,
    this.description,
    this.image,
    this.content,
    this.variable,
    this.pubDate = 0,
    this.starDate = 0,
  });

  factory RssStar.fromJson(Map<String, dynamic> json) => _$RssStarFromJson(json);

  Map<String, dynamic> toJson() => _$RssStarToJson(this);

  RssStar copyWith({
    int? id,
    String? origin,
    String? sort,
    String? title,
    String? link,
    String? description,
    String? image,
    String? content,
    String? variable,
    int? pubDate,
    int? starDate,
  }) {
    return RssStar(
      id: id ?? this.id,
      origin: origin ?? this.origin,
      sort: sort ?? this.sort,
      title: title ?? this.title,
      link: link ?? this.link,
      description: description ?? this.description,
      image: image ?? this.image,
      content: content ?? this.content,
      variable: variable ?? this.variable,
      pubDate: pubDate ?? this.pubDate,
      starDate: starDate ?? this.starDate,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RssStar &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'RssStar(id: $id, title: $title)';
}