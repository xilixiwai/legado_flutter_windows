import 'package:json_annotation/json_annotation.dart';
import 'base_book.dart';

part 'book.g.dart';

@JsonSerializable()
class Book implements BaseBook {
  @override
  final String bookUrl;
  @override
  final String tocUrl;
  @override
  final String origin;
  @override
  final String originName;
  @override
  final String name;
  @override
  final String author;
  @override
  final String? kind;
  @override
  final String? customTag;
  @override
  final String? coverUrl;
  @override
  final String? customCoverUrl;
  @override
  final String? intro;
  @override
  final String? customIntro;
  @override
  final String? charset;
  @override
  final int type;
  @override
  final int group;
  @override
  final String? latestChapterTitle;
  @override
  final int latestChapterTime;
  @override
  final int lastCheckTime;
  @override
  final int lastCheckCount;
  @override
  final int totalChapterNum;
  @override
  final String? durChapterTitle;
  @override
  final int durChapterIndex;
  @override
  final int durChapterPos;
  @override
  final int durChapterTime;
  @override
  final String? wordCount;
  @override
  final bool canUpdate;
  @override
  final int order;
  @override
  final int originOrder;
  @override
  final String? variable;
  @override
  final String? readConfig;
  @override
  final int syncTime;

  /// Detail-session only file links for a web-file source; never stored in DB.
  @JsonKey(includeFromJson: false, includeToJson: false)
  final List<String>? downloadUrls;

  const Book({
    required this.bookUrl,
    this.tocUrl = '',
    this.origin = 'loc_book',
    this.originName = '',
    this.name = '',
    this.author = '',
    this.kind,
    this.customTag,
    this.coverUrl,
    this.customCoverUrl,
    this.intro,
    this.customIntro,
    this.charset,
    this.type = 0,
    this.group = 0,
    this.latestChapterTitle,
    this.latestChapterTime = 0,
    this.lastCheckTime = 0,
    this.lastCheckCount = 0,
    this.totalChapterNum = 0,
    this.durChapterTitle,
    this.durChapterIndex = 0,
    this.durChapterPos = 0,
    this.durChapterTime = 0,
    this.wordCount,
    this.canUpdate = true,
    this.order = 0,
    this.originOrder = 0,
    this.variable,
    this.readConfig,
    this.syncTime = 0,
    this.downloadUrls,
  });

  factory Book.fromJson(Map<String, dynamic> json) => _$BookFromJson(json);

  Map<String, dynamic> toJson() => _$BookToJson(this);

  Book copyWith({
    String? bookUrl,
    String? tocUrl,
    String? origin,
    String? originName,
    String? name,
    String? author,
    String? kind,
    String? customTag,
    String? coverUrl,
    String? customCoverUrl,
    String? intro,
    String? customIntro,
    String? charset,
    int? type,
    int? group,
    String? latestChapterTitle,
    int? latestChapterTime,
    int? lastCheckTime,
    int? lastCheckCount,
    int? totalChapterNum,
    String? durChapterTitle,
    int? durChapterIndex,
    int? durChapterPos,
    int? durChapterTime,
    String? wordCount,
    bool? canUpdate,
    int? order,
    int? originOrder,
    String? variable,
    String? readConfig,
    int? syncTime,
    List<String>? downloadUrls,
  }) {
    return Book(
      bookUrl: bookUrl ?? this.bookUrl,
      tocUrl: tocUrl ?? this.tocUrl,
      origin: origin ?? this.origin,
      originName: originName ?? this.originName,
      name: name ?? this.name,
      author: author ?? this.author,
      kind: kind ?? this.kind,
      customTag: customTag ?? this.customTag,
      coverUrl: coverUrl ?? this.coverUrl,
      customCoverUrl: customCoverUrl ?? this.customCoverUrl,
      intro: intro ?? this.intro,
      customIntro: customIntro ?? this.customIntro,
      charset: charset ?? this.charset,
      type: type ?? this.type,
      group: group ?? this.group,
      latestChapterTitle: latestChapterTitle ?? this.latestChapterTitle,
      latestChapterTime: latestChapterTime ?? this.latestChapterTime,
      lastCheckTime: lastCheckTime ?? this.lastCheckTime,
      lastCheckCount: lastCheckCount ?? this.lastCheckCount,
      totalChapterNum: totalChapterNum ?? this.totalChapterNum,
      durChapterTitle: durChapterTitle ?? this.durChapterTitle,
      durChapterIndex: durChapterIndex ?? this.durChapterIndex,
      durChapterPos: durChapterPos ?? this.durChapterPos,
      durChapterTime: durChapterTime ?? this.durChapterTime,
      wordCount: wordCount ?? this.wordCount,
      canUpdate: canUpdate ?? this.canUpdate,
      order: order ?? this.order,
      originOrder: originOrder ?? this.originOrder,
      variable: variable ?? this.variable,
      readConfig: readConfig ?? this.readConfig,
      syncTime: syncTime ?? this.syncTime,
      downloadUrls: downloadUrls ?? this.downloadUrls,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Book &&
          runtimeType == other.runtimeType &&
          bookUrl == other.bookUrl;

  @override
  int get hashCode => bookUrl.hashCode;

  @override
  String toString() => 'Book(bookUrl: $bookUrl, name: $name, author: $author)';
}
