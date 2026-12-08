import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import '../data/database/app_database.dart' as db show BookSource;
import '../data/database/app_database.dart' hide BookSource;
import '../data/dao/book_source_dao.dart';
import '../data/dao/cache_dao.dart';
import '../data/dao/cookie_dao.dart';
import '../utils/logger.dart';
import '../utils/source_url_utils.dart';
import '../utils/source_import_link_resolver.dart';
import '../utils/text_sanitizer.dart';
import '../utils/source_args_store.dart';
import '../utils/source_cookie_store.dart';
import '../utils/source_info_map_store.dart';
import '../utils/source_login_header_store.dart';
import '../utils/source_variable_store.dart';
import '../data/entities/book_source.dart';

enum BookSourceSort { name, url, group, updateTime, custom }

class BookSourceProvider extends ChangeNotifier {
  final AppDatabase _database;
  late final BookSourceDao _dao;
  late final CookieAccess _cookieAccess;

  List<BookSource> _sources = [];
  List<BookSource> _filteredSources = [];
  String _searchQuery = '';
  String? _filterGroup;
  bool? _filterEnabled;
  BookSourceSort _sortBy = BookSourceSort.custom;
  bool _isLoading = false;

  BookSourceProvider(this._database) {
    _dao = BookSourceDao(_database);
    final cookieDao = CookieDao(_database);
    _cookieAccess = SourceCookieStore.activate(
      owner: _database,
      save: cookieDao.saveCookie,
      delete: (host) async {
        await cookieDao.deleteCookie(host);
      },
    );
    _syncSavedCookies(cookieDao);
    loadSources();
  }

  @override
  void dispose() {
    _cookieAccess.revoke();
    super.dispose();
  }

  Future<void> _syncSavedCookies(CookieDao cookieDao) async {
    try {
      final cookies = await cookieDao.getAllCookies();
      _cookieAccess.replaceAll({
        for (final cookie in cookies) cookie.host: cookie.cookie,
      });
    } catch (e) {
      LogHelper.warning('同步已保存 Cookie 失败', error: e);
    }
  }

  List<BookSource> get sources => _filteredSources;
  List<BookSource> get allSources => List.unmodifiable(_sources);
  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;
  String? get filterGroup => _filterGroup;
  bool? get filterEnabled => _filterEnabled;
  BookSourceSort get sortBy => _sortBy;

  Future<void> loadSources() async {
    _isLoading = true;
    notifyListeners();

    try {
      final dbSources = await _dao.getAllBookSources();
      _sources = dbSources.map((db) => _fromDbModel(db)).toList();
      await _syncSavedSourceState(_sources);
      _applyFilters();
    } catch (e) {
      LogHelper.error('加载书源列表失败', error: e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _syncSavedSourceState(List<BookSource> sources) async {
    try {
      if (!_cookieAccess.isActive) return;
      final cacheDao = CacheDao(_database);
      SourceVariableStore.attachDao(_dao);
      for (final source in sources) {
        await SourceLoginHeaderStore.load(
          cacheDao,
          source.bookSourceUrl,
          cookieAccess: _cookieAccess,
        );
        if (!_cookieAccess.isActive) return;
        await SourceArgsStore.load(cacheDao, source.bookSourceUrl);
        await SourceInfoMapStore.load(cacheDao, source.bookSourceUrl);
        SourceVariableStore.saveInMemory(
          source.bookSourceUrl,
          source.variable,
          persist: false,
        );
      }
    } catch (e) {
      LogHelper.warning('同步已保存书源状态失败', error: e);
    }
  }

  BookSource _fromDbModel(db.BookSource dbSource) {
    return _sanitizeSource(
      BookSource(
        bookSourceUrl: dbSource.bookSourceUrl,
        bookSourceName: dbSource.bookSourceName,
        bookSourceGroup: dbSource.bookSourceGroup,
        bookSourceType: dbSource.bookSourceType,
        bookUrlPattern: dbSource.bookUrlPattern,
        customOrder: dbSource.customOrder,
        enabled: dbSource.enabled,
        enabledExplore: dbSource.enabledExplore,
        jsLib: dbSource.jsLib,
        enabledCookieJar: dbSource.enabledCookieJar,
        concurrentRate: dbSource.concurrentRate,
        header: dbSource.header,
        loginUrl: dbSource.loginUrl,
        loginUi: dbSource.loginUi,
        loginCheckJs: dbSource.loginCheckJs,
        coverDecodeJs: dbSource.coverDecodeJs,
        bookSourceComment: dbSource.bookSourceComment,
        variableComment: dbSource.variableComment,
        variable: dbSource.variable,
        lastUpdateTime: dbSource.lastUpdateTime,
        respondTime: dbSource.respondTime,
        weight: dbSource.weight,
        exploreUrl: dbSource.exploreUrl,
        exploreScreen: dbSource.exploreScreen,
        searchUrl: dbSource.searchUrl,
        ruleExplore: dbSource.ruleExplore,
        ruleSearch: dbSource.ruleSearch,
        ruleBookInfo: dbSource.ruleBookInfo,
        ruleToc: dbSource.ruleToc,
        ruleContent: dbSource.ruleContent,
        ruleReview: dbSource.ruleReview,
        charset: dbSource.charset,
      ),
    );
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    _applyFilters();
    notifyListeners();
  }

  void setFilterGroup(String? group) {
    _filterGroup = group;
    _applyFilters();
    notifyListeners();
  }

  void setFilterEnabled(bool? enabled) {
    _filterEnabled = enabled;
    _applyFilters();
    notifyListeners();
  }

  void setSortBy(BookSourceSort sort) {
    _sortBy = sort;
    _applyFilters();
    notifyListeners();
  }

  void _applyFilters() {
    _filteredSources = _sources.where((source) {
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        if (!source.bookSourceName.toLowerCase().contains(query) &&
            !source.bookSourceUrl.toLowerCase().contains(query) &&
            !(source.bookSourceGroup?.toLowerCase().contains(query) ?? false)) {
          return false;
        }
      }
      if (_filterGroup != null && source.bookSourceGroup != _filterGroup) {
        return false;
      }
      if (_filterEnabled != null && source.enabled != _filterEnabled) {
        return false;
      }
      return true;
    }).toList();

    _filteredSources.sort((a, b) {
      switch (_sortBy) {
        case BookSourceSort.name:
          return a.bookSourceName.compareTo(b.bookSourceName);
        case BookSourceSort.url:
          return a.bookSourceUrl.compareTo(b.bookSourceUrl);
        case BookSourceSort.group:
          return (a.bookSourceGroup ?? '').compareTo(b.bookSourceGroup ?? '');
        case BookSourceSort.updateTime:
          return b.lastUpdateTime.compareTo(a.lastUpdateTime);
        case BookSourceSort.custom:
          return a.customOrder.compareTo(b.customOrder);
      }
    });
  }

  Future<void> addSource(BookSource source) async {
    try {
      final cleanSource = _sanitizeSource(source);
      await _dao.insertOrReplaceBookSource(_toCompanion(cleanSource));
      final index = _sources.indexWhere(
        (s) => s.bookSourceUrl == cleanSource.bookSourceUrl,
      );
      if (index >= 0) {
        _sources[index] = cleanSource;
      } else {
        _sources.add(cleanSource);
      }
      _applyFilters();
      notifyListeners();
    } catch (e) {
      LogHelper.error('添加书源失败', error: e);
      rethrow;
    }
  }

  Future<void> updateSource(BookSource source, {String? oldUrl}) async {
    try {
      final cleanSource = _sanitizeSource(source);
      final urlToMatch = oldUrl ?? cleanSource.bookSourceUrl;
      await _dao.updateBookSource(_toUpdateCompanion(cleanSource), urlToMatch);
      final index = _sources.indexWhere((s) => s.bookSourceUrl == urlToMatch);
      if (index >= 0) {
        _sources[index] = cleanSource;
        _applyFilters();
        notifyListeners();
      }
    } catch (e) {
      LogHelper.error('更新书源失败', error: e);
      rethrow;
    }
  }

  Future<void> deleteSource(String url) async {
    try {
      await _dao.deleteBookSource(url);
      _sources.removeWhere((s) => s.bookSourceUrl == url);
      _applyFilters();
      notifyListeners();
    } catch (e) {
      LogHelper.error('删除书源失败', error: e);
      rethrow;
    }
  }

  Future<void> toggleEnabled(String url, bool enabled) async {
    try {
      await _dao.enableBookSource(url, enabled);
      final index = _sources.indexWhere((s) => s.bookSourceUrl == url);
      if (index >= 0) {
        _sources[index] = _sources[index].copyWith(enabled: enabled);
        _applyFilters();
        notifyListeners();
      }
    } catch (e) {
      LogHelper.error('切换书源状态失败', error: e);
      rethrow;
    }
  }

  Future<void> enableAll(bool enabled) async {
    try {
      await _dao.enableAllBookSources(enabled);
      _sources = _sources.map((s) => s.copyWith(enabled: enabled)).toList();
      _applyFilters();
      notifyListeners();
    } catch (e) {
      LogHelper.error('批量启用书源失败', error: e);
      rethrow;
    }
  }

  Future<void> deleteSelected(List<String> urls) async {
    try {
      for (final url in urls) {
        await _dao.deleteBookSource(url);
      }
      _sources.removeWhere((s) => urls.contains(s.bookSourceUrl));
      _applyFilters();
      notifyListeners();
    } catch (e) {
      LogHelper.error('批量删除书源失败', error: e);
      rethrow;
    }
  }

  Future<int> importFromJson(String jsonStr) async {
    try {
      final decoded = json.decode(jsonStr);
      final List<dynamic> jsonList;
      if (decoded is List) {
        jsonList = decoded;
      } else if (decoded is Map<String, dynamic>) {
        jsonList = [decoded];
      } else {
        throw const FormatException('书源 JSON 必须是对象或数组');
      }

      final sources = <BookSource>[];
      for (var index = 0; index < jsonList.length; index++) {
        final normalizedJson = _normalizeImportedSourceJson(
          jsonList[index],
          index: index,
        );
        sources.add(_sanitizeSource(BookSource.fromJson(normalizedJson)));
      }

      await _dao.importBookSources(
        sources.map((s) => _toCompanion(s)).toList(),
      );
      await loadSources();
      return sources.length;
    } catch (e) {
      LogHelper.error('导入书源失败', error: e);
      rethrow;
    }
  }

  Map<String, dynamic> _normalizeImportedSourceJson(
    Object? sourceJson, {
    required int index,
  }) {
    if (sourceJson is! Map) {
      throw FormatException('第 ${index + 1} 条书源不是 JSON 对象');
    }

    final normalized = Map<String, dynamic>.from(sourceJson);
    const stringFields = <String>{
      'bookSourceUrl',
      'bookSourceName',
      'bookSourceGroup',
      'bookUrlPattern',
      'jsLib',
      'concurrentRate',
      'header',
      'loginUrl',
      'loginUi',
      'loginCheckJs',
      'coverDecodeJs',
      'bookSourceComment',
      'variableComment',
      'exploreUrl',
      'exploreScreen',
      'searchUrl',
      'ruleExplore',
      'ruleSearch',
      'ruleBookInfo',
      'ruleToc',
      'ruleContent',
      'ruleReview',
      'charset',
      'variable',
    };
    for (final key in stringFields) {
      normalized[key] = _normalizeImportedString(normalized[key]);
    }

    final url = normalized['bookSourceUrl'] as String?;
    if (url == null || url.trim().isEmpty) {
      throw FormatException('第 ${index + 1} 条书源缺少 bookSourceUrl');
    }
    normalized['bookSourceName'] ??= '';
    normalized['bookSourceType'] = _normalizeImportedInt(
      normalized['bookSourceType'],
    );
    normalized['customOrder'] = _normalizeImportedInt(
      normalized['customOrder'],
    );
    normalized['lastUpdateTime'] = _normalizeImportedInt(
      normalized['lastUpdateTime'],
    );
    normalized['respondTime'] = _normalizeImportedInt(
      normalized['respondTime'],
      fallback: 180000,
    );
    normalized['weight'] = _normalizeImportedInt(normalized['weight']);
    normalized['enabled'] = _normalizeImportedBool(
      normalized['enabled'],
      fallback: true,
    );
    normalized['enabledExplore'] = _normalizeImportedBool(
      normalized['enabledExplore'],
      fallback: true,
    );
    normalized['enabledCookieJar'] = _normalizeImportedBool(
      normalized['enabledCookieJar'],
    );
    return normalized;
  }

  String? _normalizeImportedString(Object? value) {
    if (value == null || value is String) return value as String?;
    if (value is Map || value is List) return jsonEncode(value);
    return value.toString();
  }

  int _normalizeImportedInt(Object? value, {int fallback = 0}) {
    if (value is num) return value.toInt();
    return num.tryParse(value?.toString() ?? '')?.toInt() ?? fallback;
  }

  bool? _normalizeImportedBool(Object? value, {bool? fallback}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    switch (value?.toString().trim().toLowerCase()) {
      case 'true':
      case '1':
        return true;
      case 'false':
      case '0':
        return false;
      default:
        return fallback;
    }
  }

  Future<int> importSources(List<BookSource> sources) async {
    if (sources.isEmpty) return 0;
    try {
      final existingByKey = <String, String>{
        for (final source in _sources)
          SourceUrlUtils.normalizeSourceLookupUrl(source.bookSourceUrl):
              source.bookSourceUrl,
      };
      final deduped = <String, BookSource>{};
      for (final source in sources.map(_sanitizeSource)) {
        final key = SourceUrlUtils.normalizeSourceLookupUrl(
          source.bookSourceUrl,
        );
        final existingUrl = existingByKey[key];
        deduped[key] = existingUrl == null
            ? source
            : source.copyWith(bookSourceUrl: existingUrl);
      }
      final cleanSources = deduped.values.toList();
      await _dao.importBookSources(cleanSources.map(_toCompanion).toList());
      await loadSources();
      return cleanSources.length;
    } catch (e) {
      LogHelper.error('导入书源失败', error: e);
      rethrow;
    }
  }

  Future<int> importFromOnlineLink(String link, {Dio? dio}) async {
    final importUrl = SourceImportLinkResolver.resolveBookSourceUrl(link);
    if (importUrl == null || importUrl.isEmpty) {
      throw ArgumentError('无法解析导入链接');
    }

    try {
      final client = dio ?? Dio();
      final response = await client.get(importUrl);
      final data = response.data;
      final jsonStr = data is String ? data : jsonEncode(data);
      return importFromJson(jsonStr);
    } catch (e) {
      LogHelper.error('网络导入书源失败', error: e);
      rethrow;
    }
  }

  String exportToJson({List<String>? urls}) {
    final sourcesToExport = urls != null
        ? _sources.where((s) => urls.contains(s.bookSourceUrl)).toList()
        : _sources;

    return json.encode(sourcesToExport.map((s) => s.toJson()).toList());
  }

  List<String> getGroups() {
    final groups = _sources
        .map((s) => s.bookSourceGroup)
        .where((g) => g != null && g.isNotEmpty)
        .cast<String>()
        .toSet()
        .toList();
    groups.sort();
    return groups;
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
      variable: Value(source.variable),
      lastUpdateTime: Value(source.lastUpdateTime),
      respondTime: Value(source.respondTime),
      weight: Value(source.weight),
      exploreUrl: Value(source.exploreUrl),
      exploreScreen: Value(source.exploreScreen),
      searchUrl: Value(source.searchUrl),
      ruleExplore: Value(source.ruleExplore),
      ruleSearch: Value(source.ruleSearch),
      ruleBookInfo: Value(source.ruleBookInfo),
      ruleToc: Value(source.ruleToc),
      ruleContent: Value(source.ruleContent),
      ruleReview: Value(source.ruleReview),
      charset: Value(source.charset),
    );
  }

  BookSourcesCompanion _toUpdateCompanion(BookSource source) {
    return BookSourcesCompanion(
      bookSourceUrl: Value(source.bookSourceUrl),
      bookSourceName: Value(source.bookSourceName),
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
      variable: Value(source.variable),
      lastUpdateTime: Value(source.lastUpdateTime),
      respondTime: Value(source.respondTime),
      weight: Value(source.weight),
      exploreUrl: Value(source.exploreUrl),
      exploreScreen: Value(source.exploreScreen),
      searchUrl: Value(source.searchUrl),
      ruleExplore: Value(source.ruleExplore),
      ruleSearch: Value(source.ruleSearch),
      ruleBookInfo: Value(source.ruleBookInfo),
      ruleToc: Value(source.ruleToc),
      ruleContent: Value(source.ruleContent),
      ruleReview: Value(source.ruleReview),
      charset: Value(source.charset),
    );
  }

  BookSource _sanitizeSource(BookSource source) {
    return source.copyWith(
      bookSourceUrl: TextSanitizer.wellFormedUtf16(source.bookSourceUrl),
      bookSourceName: TextSanitizer.wellFormedUtf16(source.bookSourceName),
      bookSourceGroup: TextSanitizer.wellFormedUtf16OrNull(
        source.bookSourceGroup,
      ),
      bookUrlPattern: TextSanitizer.wellFormedUtf16OrNull(
        source.bookUrlPattern,
      ),
      jsLib: TextSanitizer.wellFormedUtf16OrNull(source.jsLib),
      concurrentRate: TextSanitizer.wellFormedUtf16OrNull(
        source.concurrentRate,
      ),
      header: TextSanitizer.wellFormedUtf16OrNull(source.header),
      loginUrl: TextSanitizer.wellFormedUtf16OrNull(source.loginUrl),
      loginUi: TextSanitizer.wellFormedUtf16OrNull(source.loginUi),
      loginCheckJs: TextSanitizer.wellFormedUtf16OrNull(source.loginCheckJs),
      coverDecodeJs: TextSanitizer.wellFormedUtf16OrNull(source.coverDecodeJs),
      bookSourceComment: TextSanitizer.wellFormedUtf16OrNull(
        source.bookSourceComment,
      ),
      variableComment: TextSanitizer.wellFormedUtf16OrNull(
        source.variableComment,
      ),
      exploreUrl: TextSanitizer.wellFormedUtf16OrNull(source.exploreUrl),
      exploreScreen: TextSanitizer.wellFormedUtf16OrNull(source.exploreScreen),
      searchUrl: TextSanitizer.wellFormedUtf16OrNull(source.searchUrl),
      ruleExplore: TextSanitizer.wellFormedUtf16OrNull(source.ruleExplore),
      ruleSearch: TextSanitizer.wellFormedUtf16OrNull(source.ruleSearch),
      ruleBookInfo: TextSanitizer.wellFormedUtf16OrNull(source.ruleBookInfo),
      ruleToc: TextSanitizer.wellFormedUtf16OrNull(source.ruleToc),
      ruleContent: TextSanitizer.wellFormedUtf16OrNull(source.ruleContent),
      ruleReview: TextSanitizer.wellFormedUtf16OrNull(source.ruleReview),
      charset: TextSanitizer.wellFormedUtf16OrNull(source.charset),
      variable: TextSanitizer.wellFormedUtf16OrNull(source.variable),
    );
  }
}
