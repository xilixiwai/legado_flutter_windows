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

  /// `copyWith` 中用于区分「未传该参数」和「显式传 null 表示清空」的哨兵。
  ///
  /// 可空字段若直接写 `loginUrl ?? this.loginUrl`，传 null 会被当成「不修改」，
  /// 于是编辑书源时清空登录 URL、分组、各条规则等字段都存不进去。
  static const Object _unset = Object();

  static String? _pick(Object? passed, String? current) =>
      passed == _unset ? current : passed as String?;

  BookSource copyWith({
    String? bookSourceUrl,
    String? bookSourceName,
    Object? bookSourceGroup = _unset,
    int? bookSourceType,
    Object? bookUrlPattern = _unset,
    int? customOrder,
    bool? enabled,
    bool? enabledExplore,
    Object? jsLib = _unset,
    bool? enabledCookieJar,
    Object? concurrentRate = _unset,
    Object? header = _unset,
    Object? loginUrl = _unset,
    Object? loginUi = _unset,
    Object? loginCheckJs = _unset,
    Object? coverDecodeJs = _unset,
    Object? bookSourceComment = _unset,
    Object? variableComment = _unset,
    int? lastUpdateTime,
    int? respondTime,
    int? weight,
    Object? exploreUrl = _unset,
    Object? exploreScreen = _unset,
    Object? searchUrl = _unset,
    Object? ruleExplore = _unset,
    Object? ruleSearch = _unset,
    Object? ruleBookInfo = _unset,
    Object? ruleToc = _unset,
    Object? ruleContent = _unset,
    Object? ruleReview = _unset,
    Object? charset = _unset,
    Object? variable = _unset,
  }) {
    return BookSource(
      bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
      bookSourceName: bookSourceName ?? this.bookSourceName,
      bookSourceGroup: _pick(bookSourceGroup, this.bookSourceGroup),
      bookSourceType: bookSourceType ?? this.bookSourceType,
      bookUrlPattern: _pick(bookUrlPattern, this.bookUrlPattern),
      customOrder: customOrder ?? this.customOrder,
      enabled: enabled ?? this.enabled,
      enabledExplore: enabledExplore ?? this.enabledExplore,
      jsLib: _pick(jsLib, this.jsLib),
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      concurrentRate: _pick(concurrentRate, this.concurrentRate),
      header: _pick(header, this.header),
      loginUrl: _pick(loginUrl, this.loginUrl),
      loginUi: _pick(loginUi, this.loginUi),
      loginCheckJs: _pick(loginCheckJs, this.loginCheckJs),
      coverDecodeJs: _pick(coverDecodeJs, this.coverDecodeJs),
      bookSourceComment: _pick(bookSourceComment, this.bookSourceComment),
      variableComment: _pick(variableComment, this.variableComment),
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      respondTime: respondTime ?? this.respondTime,
      weight: weight ?? this.weight,
      exploreUrl: _pick(exploreUrl, this.exploreUrl),
      exploreScreen: _pick(exploreScreen, this.exploreScreen),
      searchUrl: _pick(searchUrl, this.searchUrl),
      ruleExplore: _pick(ruleExplore, this.ruleExplore),
      ruleSearch: _pick(ruleSearch, this.ruleSearch),
      ruleBookInfo: _pick(ruleBookInfo, this.ruleBookInfo),
      ruleToc: _pick(ruleToc, this.ruleToc),
      ruleContent: _pick(ruleContent, this.ruleContent),
      ruleReview: _pick(ruleReview, this.ruleReview),
      charset: _pick(charset, this.charset),
      variable: _pick(variable, this.variable),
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
