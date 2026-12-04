import 'package:flutter/material.dart';
import '../theme/moon_theme.dart';
import 'package:provider/provider.dart';
import '../../data/database/app_database.dart' hide Book;
import '../../data/dao/book_toc_rule_dao.dart';
import '../../data/dao/txt_toc_rule_dao.dart';
import '../../utils/logger.dart';
import '../settings/txt_toc_rule_settings_page.dart';

class BookTocRuleSettingsPage extends StatefulWidget {
  final String bookUrl;
  final String bookName;
  const BookTocRuleSettingsPage({
    super.key,
    required this.bookUrl,
    required this.bookName,
  });
  @override
  State<BookTocRuleSettingsPage> createState() => _BookTocRuleSettingsPageState();
}

class _BookTocRuleSettingsPageState extends State<BookTocRuleSettingsPage> {
  List<TxtTocRule> _globalRules = [];
  String? _activeRuleName;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadData();
    });
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final db = context.read<AppDatabase>();
      _globalRules = await TxtTocRuleDao(db).getAllTxtTocRules();
      final enabled = await BookTocRuleDao(db).getEnabledRulesForBook(widget.bookUrl);
      if (enabled.isNotEmpty) {
        // 检查已启用的规则名是否仍在全局规则列表中（可能已被删除）
        final activeName = enabled.first.name;
        if (_globalRules.any((r) => r.name == activeName)) {
          _activeRuleName = activeName;
        } else {
          // 规则已被删除，重置
          _activeRuleName = null;
        }
      } else if (_globalRules.isNotEmpty) {
        _activeRuleName = _globalRules.first.name;
        await BookTocRuleDao(db).setActiveRule(widget.bookUrl, _globalRules.first.name);
      }
    } catch (e) {
      LogHelper.error('加载章节规则失败', error: e);
    }
    if (!mounted) return; // 异步完成后检查 widget 是否存活
    setState(() => _isLoading = false);
  }

  Future<void> _selectRule(TxtTocRule rule) async {
    final db = context.read<AppDatabase>();
    await BookTocRuleDao(db).setActiveRule(widget.bookUrl, rule.name, rule: rule.rule);
    if (mounted) {
      setState(() => _activeRuleName = rule.name);
      Navigator.pop(context, true); // 返回 true 通知阅读器刷新
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('章节规则 - ${widget.bookName}'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: '管理全局规则',
            onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const TxtTocRuleSettingsPage()),
            ).then((_) => _loadData()),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_globalRules.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.rule,
              size: 64,
              color: MoonThemeTokens.maybeOf(context)?.muted ?? Colors.grey,
            ),
            const SizedBox(height: 16),
            const Text('暂无全局规则', style: TextStyle(fontSize: 16)),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const TxtTocRuleSettingsPage()),
              ).then((_) => _loadData()),
              child: const Text('去添加规则'),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            '选择一条规则用于本章节识别',
            style: TextStyle(
              fontSize: 13,
              color:
                  MoonThemeTokens.maybeOf(context)?.muted ?? Colors.grey[600],
            ),
          ),
        ),
        Expanded(
          child: RadioGroup<String>(
            groupValue: _activeRuleName,
            onChanged: (name) {
              if (name == null) return;
              _selectRule(_globalRules.firstWhere((rule) => rule.name == name));
            },
            child: ListView(
              children: [
              ..._globalRules.map((rule) => RadioListTile<String>(
                title: Text(rule.name),
                subtitle: rule.rule != null && rule.rule!.isNotEmpty
                    ? Text(rule.rule!, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, fontFamily: 'monospace'))
                    : null,
                value: rule.name,
                secondary: Icon(
                  _activeRuleName == rule.name ? Icons.check_circle : Icons.circle_outlined,
                  color: _activeRuleName == rule.name ? Colors.green : (MoonThemeTokens.maybeOf(context)?.muted ?? Colors.grey),
                ),
              )),
              const SizedBox(height: 16),
              Center(
                child: TextButton.icon(
                  icon: const Icon(Icons.clear, size: 18),
                  label: const Text('不启用任何规则'),
                  onPressed: _activeRuleName == null ? null : () async {
                    final db = context.read<AppDatabase>();
                    await BookTocRuleDao(db).enableRule(widget.bookUrl, _activeRuleName!, false);
                    if (mounted) {
                      setState(() => _activeRuleName = null);
                      Navigator.pop(context, true); // 返回 true 通知阅读器刷新
                    }
                  },
                ),
              ),
              const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
