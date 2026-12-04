import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import '../data/database/app_database.dart' hide BookSource, RuleSub;
import '../data/dao/rule_sub_dao.dart';
import '../data/dao/book_source_dao.dart';
import '../data/entities/rule_sub.dart';
import '../data/entities/book_source.dart';

class RuleSubProvider extends ChangeNotifier {
  final RuleSubDao _subDao;
  final BookSourceDao _sourceDao;
  final Dio _dio;

  List<RuleSub> _subs = [];
  final Set<String> _updatingSourceUrls = <String>{};
  String? _errorMessage;

  RuleSubProvider(AppDatabase db, {Dio? dio})
      : _subDao = RuleSubDao(db),
        _sourceDao = BookSourceDao(db),
        _dio = dio ?? Dio();

  List<RuleSub> get subs => _subs;
  bool get isLoading => _updatingSourceUrls.isNotEmpty;
  String? get errorMessage => _errorMessage;
  bool isSourceUpdating(String url) => _updatingSourceUrls.contains(url);

  Future<void> loadSubs() async {
    final dbSubs = await _subDao.getAllRuleSubs();
    _subs = dbSubs.map((db) => RuleSub(
      sourceUrl: db.sourceUrl,
      sourceName: db.sourceName,
      sourceIcon: db.sourceIcon,
      sourceGroup: db.sourceGroup,
      customOrder: db.customOrder,
      enabled: db.enabled,
      lastUpdateTime: db.lastUpdateTime,
      concurrentRate: db.concurrentRate,
      header: db.header,
      loginUrl: db.loginUrl,
      variable: db.variable,
    )).toList();
    notifyListeners();
  }

  /// 添加订阅源
  Future<void> addSub(String url, {String? name}) async {
    final existing = await _subDao.getRuleSubByUrl(url);
    if (existing != null) return;

    final sub = RuleSubsCompanion.insert(
      sourceUrl: url,
      sourceName: Value(name ?? _extractNameFromUrl(url)),
    );
    await _subDao.insertRuleSub(sub);
    await loadSubs();
  }

  /// 删除订阅源
  Future<void> deleteSub(String url) async {
    await _subDao.deleteRuleSub(url);
    await loadSubs();
  }

  /// 切换启用状态
  Future<void> toggleEnabled(String url, bool enabled) async {
    await _subDao.enableRuleSub(url, enabled);
    await loadSubs();
  }

  /// 从订阅 URL 拉取并更新书源
  Future<int> updateFromSub(String url) async {
    if (!_updatingSourceUrls.add(url)) return 0;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _dio.get(
        url,
        options: Options(receiveTimeout: const Duration(seconds: 30)),
      );

      final data = response.data?.toString();
      if (data == null || data.isEmpty) {
        throw Exception('响应内容为空');
      }

      final List<dynamic> jsonList = json.decode(data);
      final sources = jsonList
          .map((j) => BookSource.fromJson(j as Map<String, dynamic>))
          .toList();

      // 导入书源（insertOrReplace 去重）
      await _sourceDao.importBookSources(
        sources.map((s) => _toCompanion(s)).toList(),
      );

      await _subDao.updateLastUpdateTime(
        url,
        DateTime.now().millisecondsSinceEpoch,
      );

      await loadSubs();
      return sources.length;
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _updatingSourceUrls.remove(url);
      notifyListeners();
    }
  }

  /// 更新所有启用的订阅源
  Future<int> updateAllEnabled() async {
    final enabledSubs = _subs.where((s) => s.enabled).toList();
    var totalCount = 0;

    for (final sub in enabledSubs) {
      try {
        final count = await updateFromSub(sub.sourceUrl);
        totalCount += count;
      } catch (_) {
        // 单个订阅失败不影响其他
      }
    }

    return totalCount;
  }

  String _extractNameFromUrl(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.host;
    } catch (_) {
      return url.length > 20 ? '${url.substring(0, 20)}...' : url;
    }
  }

  BookSourcesCompanion _toCompanion(BookSource source) {
    return BookSourcesCompanion.insert(
      bookSourceUrl: source.bookSourceUrl,
      bookSourceName: source.bookSourceName,
      bookSourceGroup: Value(source.bookSourceGroup),
      bookSourceType: Value(source.bookSourceType),
      bookUrlPattern: Value(source.bookUrlPattern),
      customOrder: Value(source.customOrder),
      enabled: Value(source.enabled),
      enabledExplore: Value(source.enabledExplore),
      jsLib: Value(source.jsLib),
      enabledCookieJar: Value(source.enabledCookieJar),
      concurrentRate: Value(source.concurrentRate),
      header: Value(source.header),
      loginUrl: Value(source.loginUrl),
      loginUi: Value(source.loginUi),
      loginCheckJs: Value(source.loginCheckJs),
      coverDecodeJs: Value(source.coverDecodeJs),
      bookSourceComment: Value(source.bookSourceComment),
      variableComment: Value(source.variableComment),
      lastUpdateTime: Value(source.lastUpdateTime),
      searchUrl: Value(source.searchUrl),
      exploreUrl: Value(source.exploreUrl),
      ruleSearch: Value(source.ruleSearch),
      ruleExplore: Value(source.ruleExplore),
      ruleBookInfo: Value(source.ruleBookInfo),
      ruleToc: Value(source.ruleToc),
      ruleContent: Value(source.ruleContent),
      ruleReview: Value(source.ruleReview),
    );
  }
}
