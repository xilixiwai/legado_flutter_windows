import 'package:json_annotation/json_annotation.dart';

part 'search_book.g.dart';

@JsonSerializable()
class SearchBook {
  final String bookUrl;
  final String origin;
  final String originName;
  final String name;
  final String author;
  final String? kind;
  final String? coverUrl;
  final String? intro;
  final int type;
  final String? latestChapterTitle;
  final int tocUrl;
  final int time;
  final String? wordCount;
  final int originOrder;
  final String? variable;

  const SearchBook({
    required this.bookUrl,
    required this.origin,
    this.originName = '',
    this.name = '',
    this.author = '',
    this.kind,
    this.coverUrl,
    this.intro,
    this.type = 0,
    this.latestChapterTitle,
    this.tocUrl = 0,
    this.time = 0,
    this.wordCount,
    this.originOrder = 0,
    this.variable,
  });

  factory SearchBook.fromJson(Map<String, dynamic> json) => _$SearchBookFromJson(json);

  Map<String, dynamic> toJson() => _$SearchBookToJson(this);

  SearchBook copyWith({
    String? bookUrl,
    String? origin,
    String? originName,
    String? name,
    String? author,
    String? kind,
    String? coverUrl,
    String? intro,
    int? type,
    String? latestChapterTitle,
    int? tocUrl,
    int? time,
    String? wordCount,
    int? originOrder,
    String? variable,
  }) {
    return SearchBook(
      bookUrl: bookUrl ?? this.bookUrl,
      origin: origin ?? this.origin,
      originName: originName ?? this.originName,
      name: name ?? this.name,
      author: author ?? this.author,
      kind: kind ?? this.kind,
      coverUrl: coverUrl ?? this.coverUrl,
      intro: intro ?? this.intro,
      type: type ?? this.type,
      latestChapterTitle: latestChapterTitle ?? this.latestChapterTitle,
      tocUrl: tocUrl ?? this.tocUrl,
      time: time ?? this.time,
      wordCount: wordCount ?? this.wordCount,
      originOrder: originOrder ?? this.originOrder,
      variable: variable ?? this.variable,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SearchBook &&
          runtimeType == other.runtimeType &&
          bookUrl == other.bookUrl &&
          origin == other.origin;

  @override
  int get hashCode => bookUrl.hashCode ^ origin.hashCode;

  @override
  String toString() => 'SearchBook(bookUrl: $bookUrl, name: $name, origin: $origin)';
}
