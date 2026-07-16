import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import '../data/database/app_database.dart' hide ReplaceRule;
import '../data/dao/replace_rule_dao.dart';
import '../data/entities/replace_rule.dart';
import '../utils/logger.dart';

class ReplaceRuleProvider extends ChangeNotifier {
  final AppDatabase _database;
  late final ReplaceRuleDao _dao;

  List<ReplaceRule> _rules = [];
  List<ReplaceRule> _filteredRules = [];
  String _searchQuery = '';
  String? _filterGroup;
  bool _isLoading = false;

  ReplaceRuleProvider(this._database) {
    _dao = ReplaceRuleDao(_database);
    loadRules();
  }

  List<ReplaceRule> get rules => _filteredRules;

  /// 所有已启用的替换规则（不受搜索/分组筛选影响，供阅读器使用）
  List<ReplaceRule> get allEnabledRules =>
      _rules.where((r) => r.isEnabled).toList();

  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;
  String? get filterGroup => _filterGroup;

  Future<void> loadRules() async {
    _isLoading = true;
    notifyListeners();

    try {
      final dbRules = await _dao.getAllReplaceRules();
      _rules = dbRules.map((db) => _fromDbModel(db)).toList();
      _applyFilters();
      LogHelper.info('加载替换规则: ${_rules.length} 条');
    } catch (e) {
      LogHelper.error('加载替换规则失败', error: e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  ReplaceRule _fromDbModel(dynamic dbRule) {
    return ReplaceRule(
      id: dbRule.id ?? 0,
      isEnabled: dbRule.isEnabled ?? true,
      name: dbRule.name ?? '',
      group: dbRule.group,
      pattern: dbRule.pattern ?? '',
      replacement: dbRule.replacement ?? '',
      isRegex: dbRule.isRegex ?? false,
      ignoreCase: dbRule.ignoreCase ?? true,
      bookSourceUrl: dbRule.bookSourceUrl ?? '',
      scope: dbRule.scope,
      scopeTitle: dbRule.scopeTitle ?? false,
      scopeContent: dbRule.scopeContent ?? true,
      excludeScope: dbRule.excludeScope,
      timeoutMillisecond: dbRule.timeoutMillisecond ?? 3000,
      order: dbRule.order ?? 0,
      scopeType: dbRule.scopeType,
    );
  }

  void _applyFilters() {
    _filteredRules = _rules.where((rule) {
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        if (!rule.name.toLowerCase().contains(query) &&
            !rule.pattern.toLowerCase().contains(query)) {
          return false;
        }
      }
      if (_filterGroup != null && rule.group != _filterGroup) {
        return false;
      }
      return true;
    }).toList();

    _filteredRules.sort((a, b) => a.order.compareTo(b.order));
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

  Future<void> addRule(ReplaceRule rule) async {
    try {
      final ruleToAdd = rule.copyWith(order: await _nextOrder(rule.order));
      await _dao.insertReplaceRule(_toCompanion(ruleToAdd, includeId: false));
      await loadRules();
      LogHelper.info('添加替换规则: ${ruleToAdd.name}');
    } catch (e) {
      LogHelper.error('添加替换规则失败', error: e);
      rethrow;
    }
  }

  Future<void> updateRule(ReplaceRule rule) async {
    try {
      await _dao.updateReplaceRule(_toCompanion(rule));
      await loadRules();
      LogHelper.info('更新替换规则: ${rule.name}');
    } catch (e) {
      LogHelper.error('更新替换规则失败', error: e);
      rethrow;
    }
  }

  Future<void> deleteRule(int id) async {
    try {
      await _dao.deleteReplaceRule(id);
      _rules.removeWhere((r) => r.id == id);
      _applyFilters();
      notifyListeners();
      LogHelper.info('删除替换规则: $id');
    } catch (e) {
      LogHelper.error('删除替换规则失败', error: e);
      rethrow;
    }
  }

  Future<void> toggleEnabled(int id, bool enabled) async {
    try {
      final index = _rules.indexWhere((r) => r.id == id);
      if (index >= 0) {
        final rule = _rules[index].copyWith(isEnabled: enabled);
        await _dao.updateReplaceRule(_toCompanion(rule));
        _rules[index] = rule;
        _applyFilters();
        notifyListeners();
      }
    } catch (e) {
      LogHelper.error('切换替换规则状态失败', error: e);
    }
  }

  Future<void> reorder(int oldIndex, int newIndex) async {
    if (_filteredRules.length < 2) return;
    if (oldIndex < 0 || oldIndex >= _filteredRules.length) return;
    if (newIndex < 0 || newIndex >= _filteredRules.length) return;

    // 重新排列 _filteredRules
    final item = _filteredRules.removeAt(oldIndex);
    _filteredRules.insert(newIndex, item);

    // 分配新 order 值
    for (int i = 0; i < _filteredRules.length; i++) {
      _filteredRules[i] = _filteredRules[i].copyWith(order: i);
    }

    // 同步 _rules
    final filteredIds = _filteredRules.map((r) => r.id).toSet();
    for (int i = 0; i < _rules.length; i++) {
      if (filteredIds.contains(_rules[i].id)) {
        final match = _filteredRules.firstWhere((fr) => fr.id == _rules[i].id);
        _rules[i] = _rules[i].copyWith(order: match.order);
      }
    }

    // 构造 batch companions
    final changes = <ReplaceRulesCompanion>[];
    for (final rule in _rules.where((r) => filteredIds.contains(r.id))) {
      changes.add(
        ReplaceRulesCompanion(
          id: Value(rule.id),
          order: Value(rule.order),
          isEnabled: const Value.absent(),
          name: const Value.absent(),
          group: const Value.absent(),
          pattern: const Value.absent(),
          replacement: const Value.absent(),
          isRegex: const Value.absent(),
          ignoreCase: const Value.absent(),
          bookSourceUrl: const Value.absent(),
          scope: const Value.absent(),
          scopeTitle: const Value.absent(),
          scopeContent: const Value.absent(),
          excludeScope: const Value.absent(),
          timeoutMillisecond: const Value.absent(),
          scopeType: const Value.absent(),
        ),
      );
    }

    try {
      await _dao.batchUpdateOrder(changes);
    } catch (e) {
      LogHelper.error('保存排序失败', error: e);
    }

    notifyListeners();
  }

  Future<int> importFromJson(String jsonStr) async {
    try {
      final List<dynamic> jsonList = json.decode(jsonStr);
      final rules = jsonList
          .map((json) => ReplaceRule.fromJson(json as Map<String, dynamic>))
          .toList();

      // 批量导入，使用 DAO 已有的 batch 方法
      await _dao.importReplaceRules(
        rules
            .map((rule) => _toCompanion(rule, includeId: rule.id > 0))
            .toList(),
      );

      await loadRules();
      LogHelper.info('导入替换规则: ${rules.length} 条');
      return rules.length;
    } catch (e) {
      LogHelper.error('导入替换规则失败', error: e);
      rethrow;
    }
  }

  String exportToJson({List<int>? ids}) {
    final rulesToExport = ids != null
        ? _rules.where((r) => ids.contains(r.id)).toList()
        : _rules;

    final jsonList = rulesToExport.map((r) => r.toJson()).toList();
    return json.encode(jsonList);
  }

  List<String> getGroups() {
    final groups = _rules
        .map((r) => r.group)
        .where((g) => g != null && g.isNotEmpty)
        .cast<String>()
        .toSet()
        .toList();
    groups.sort();
    return groups;
  }

  Future<int> _nextOrder(int currentOrder) async {
    if (currentOrder != 0) return currentOrder;
    final rules = _rules.isNotEmpty ? _rules : await _loadRulesSnapshot();
    if (rules.isEmpty) return 0;
    return rules.map((r) => r.order).reduce((a, b) => a > b ? a : b) + 1;
  }

  Future<List<ReplaceRule>> _loadRulesSnapshot() async {
    final dbRules = await _dao.getAllReplaceRules();
    return dbRules.map((db) => _fromDbModel(db)).toList();
  }

  ReplaceRulesCompanion _toCompanion(
    ReplaceRule rule, {
    bool includeId = true,
  }) {
    return ReplaceRulesCompanion(
      id: includeId ? Value(rule.id) : const Value.absent(),
      isEnabled: Value(rule.isEnabled),
      name: Value(rule.name),
      group: Value(rule.group),
      pattern: Value(rule.pattern),
      replacement: Value(rule.replacement),
      isRegex: Value(rule.isRegex),
      ignoreCase: Value(rule.ignoreCase),
      bookSourceUrl: Value(rule.bookSourceUrl),
      scope: Value(rule.scope),
      scopeTitle: Value(rule.scopeTitle),
      scopeContent: Value(rule.scopeContent),
      excludeScope: Value(rule.excludeScope),
      timeoutMillisecond: Value(rule.timeoutMillisecond),
      order: Value(rule.order),
      scopeType: Value(rule.scopeType),
    );
  }
}
