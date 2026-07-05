import 'package:json_annotation/json_annotation.dart';
import 'base_source.dart';
import 'rule/search_rule.dart';
import 'rule/explore_rule.dart';
import 'rule/book_info_rule.dart';
import 'rule/toc_rule.dart';
import 'rule/content_rule.dart';
import 'rule/review_rule.dart';

part 'book_source.g.dart';

@JsonSerializable(explicitToJson: true)
class BookSource implements BaseSource {
  final String bookSourceUrl;
  final String bookSourceName;
  final String? bookSourceGroup;
  final int bookSourceType;
  final String? bookUrlPattern;
  @override
  final int customOrder;
  @override
  final bool enabled;
  final bool enabledExplore;
  final String? jsLib;
  final bool? enabledCookieJar;
  @override
  final String? concurrentRate;
  @override
  final String? header;
  @override
  final String? loginUrl;
  final String? loginUi;
  final String? loginCheckJs;
  final String? coverDecodeJs;
  final String? bookSourceComment;
  final String? variableComment;
  @override
  final int lastUpdateTime;
  final int respondTime;
  final int weight;
  final String? exploreUrl;
  final String? exploreScreen;
  final String? searchUrl;
  final String? ruleExplore;
  final String? ruleSearch;
  final String? ruleBookInfo;
  final String? ruleToc;
  final String? ruleContent;
  final String? ruleReview;
  final String? charset;
  @override
  final String? variable;

  const BookSource({
    required this.bookSourceUrl,
    this.bookSourceName = '',
    this.bookSourceGroup,
    this.bookSourceType = 0,
    this.bookUrlPattern,
    this.customOrder = 0,
    this.enabled = true,
    this.enabledExplore = true,
    this.jsLib,
    this.enabledCookieJar,
    this.concurrentRate,
    this.header,
    this.loginUrl,
    this.loginUi,
    this.loginCheckJs,
    this.coverDecodeJs,
    this.bookSourceComment,
    this.variableComment,
    this.lastUpdateTime = 0,
    this.respondTime = 180000,
    this.weight = 0,
    this.exploreUrl,
    this.exploreScreen,
    this.searchUrl,
    this.ruleExplore,
    this.ruleSearch,
    this.ruleBookInfo,
    this.ruleToc,
    this.ruleContent,
    this.ruleReview,
    this.charset,
    this.variable,
  });

  @override
  String get sourceUrl => bookSourceUrl;

  @override
  String get sourceName => bookSourceName;

  @override
  String? get sourceGroup => bookSourceGroup;

  SearchRule? get searchRule =>
      ruleSearch != null ? SearchRule.fromJsonString(ruleSearch!) : null;

  ExploreRule? get exploreRule =>
      ruleExplore != null ? ExploreRule.fromJsonString(ruleExplore!) : null;

  /// 合并后的发现规则：explore 字段为空时自动从 searchRule 取值
  ExploreRule? get effectiveExploreRule {
    try {
      final explore = exploreRule;
      if (explore == null || explore.isEmpty) {
        final search = searchRule;
        if (search == null) return null;
        return ExploreRule(
          bookList: search.bookList,
          name: search.name,
          author: search.author,
          bookUrl: search.bookUrl,
          coverUrl: search.coverUrl,
          intro: search.intro,
          kind: search.kind,
          wordCount: search.wordCount,
          lastChapter: search.lastChapter,
          tag: search.tag,
        );
      }
      return explore.mergeWithSearch(searchRule);
    } catch (_) {
      return null;
    }
  }

  BookInfoRule? get bookInfoRule =>
      ruleBookInfo != null ? BookInfoRule.fromJsonString(ruleBookInfo!) : null;

  TocRule? get tocRule =>
      ruleToc != null ? TocRule.fromJsonString(ruleToc!) : null;

  ContentRule? get contentRule =>
      ruleContent != null ? ContentRule.fromJsonString(ruleContent!) : null;

  ReviewRule? get reviewRule =>
      ruleReview != null ? ReviewRule.fromJsonString(ruleReview!) : null;

  factory BookSource.fromJson(Map<String, dynamic> json) =>
      _$BookSourceFromJson(json);

  Map<String, dynamic> toJson() => _$BookSourceToJson(this);

  BookSource copyWith({
    String? bookSourceUrl,
    String? bookSourceName,
    String? bookSourceGroup,
    int? bookSourceType,
    String? bookUrlPattern,
    int? customOrder,
    bool? enabled,
    bool? enabledExplore,
    String? jsLib,
    bool? enabledCookieJar,
    String? concurrentRate,
    String? header,
    String? loginUrl,
    String? loginUi,
    String? loginCheckJs,
    String? coverDecodeJs,
    String? bookSourceComment,
    String? variableComment,
    int? lastUpdateTime,
    int? respondTime,
    int? weight,
    String? exploreUrl,
    String? exploreScreen,
    String? searchUrl,
    String? ruleExplore,
    String? ruleSearch,
    String? ruleBookInfo,
    String? ruleToc,
    String? ruleContent,
    String? ruleReview,
    String? charset,
    String? variable,
  }) {
    return BookSource(
      bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
      bookSourceName: bookSourceName ?? this.bookSourceName,
      bookSourceGroup: bookSourceGroup ?? this.bookSourceGroup,
      bookSourceType: bookSourceType ?? this.bookSourceType,
      bookUrlPattern: bookUrlPattern ?? this.bookUrlPattern,
      customOrder: customOrder ?? this.customOrder,
      enabled: enabled ?? this.enabled,
      enabledExplore: enabledExplore ?? this.enabledExplore,
      jsLib: jsLib ?? this.jsLib,
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      header: header ?? this.header,
      loginUrl: loginUrl ?? this.loginUrl,
      loginUi: loginUi ?? this.loginUi,
      loginCheckJs: loginCheckJs ?? this.loginCheckJs,
      coverDecodeJs: coverDecodeJs ?? this.coverDecodeJs,
      bookSourceComment: bookSourceComment ?? this.bookSourceComment,
      variableComment: variableComment ?? this.variableComment,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      respondTime: respondTime ?? this.respondTime,
      weight: weight ?? this.weight,
      exploreUrl: exploreUrl ?? this.exploreUrl,
      exploreScreen: exploreScreen ?? this.exploreScreen,
      searchUrl: searchUrl ?? this.searchUrl,
      ruleExplore: ruleExplore ?? this.ruleExplore,
      ruleSearch: ruleSearch ?? this.ruleSearch,
      ruleBookInfo: ruleBookInfo ?? this.ruleBookInfo,
      ruleToc: ruleToc ?? this.ruleToc,
      ruleContent: ruleContent ?? this.ruleContent,
      ruleReview: ruleReview ?? this.ruleReview,
      charset: charset ?? this.charset,
      variable: variable ?? this.variable,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BookSource &&
          runtimeType == other.runtimeType &&
          bookSourceUrl == other.bookSourceUrl;

  @override
  int get hashCode => bookSourceUrl.hashCode;

  @override
  String toString() =>
      'BookSource(bookSourceUrl: $bookSourceUrl, bookSourceName: $bookSourceName)';
}
