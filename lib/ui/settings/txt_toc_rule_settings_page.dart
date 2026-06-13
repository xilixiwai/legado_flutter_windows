import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' hide Column;
import '../../data/database/app_database.dart';
import '../../data/dao/txt_toc_rule_dao.dart';
import '../../utils/logger.dart';

/// 章节正则规则管理页面
/// 用户可添加/编辑/启用/禁用自定义章节检测正则规则
class TxtTocRuleSettingsPage extends StatefulWidget {
  const TxtTocRuleSettingsPage({super.key});

  @override
  State<TxtTocRuleSettingsPage> createState() => _TxtTocRuleSettingsPageState();
}

class _TxtTocRuleSettingsPageState extends State<TxtTocRuleSettingsPage> {
  List<TxtTocRule> _rules = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadRules();
    });
  }

  Future<void> _loadRules() async {
    setState(() => _loading = true);
    try {
      final db = context.read<AppDatabase>();
      final dao = TxtTocRuleDao(db);
      final rules = await dao.getAllTxtTocRules();
      if (!mounted) return;
      rules.sort((a, b) => a.name.compareTo(b.name));
      setState(() {
        _rules = rules;
        _loading = false;
      });
    } catch (e) {
      LogHelper.error('加载章节规则失败', error: e);
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleRule(String name, bool enabled) async {
    try {
      final db = context.read<AppDatabase>();
      final dao = TxtTocRuleDao(db);
      await dao.enableTxtTocRule(name, enabled);
      await _loadRules();
    } catch (e) {
      LogHelper.error('切换规则状态失败', error: e);
    }
  }

  Future<void> _deleteRule(String name) async {
    try {
      final db = context.read<AppDatabase>();
      final dao = TxtTocRuleDao(db);
      await dao.deleteTxtTocRule(name);
      await _loadRules();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已删除规则: $name')),
        );
      }
    } catch (e) {
      LogHelper.error('删除规则失败', error: e);
    }
  }

  Future<void> _saveRule({
    required String name,
    String? rule,
    bool isEnabled = true,
    String? scope,
    String? originalName,
  }) async {
    try {
      final db = context.read<AppDatabase>();
      final dao = TxtTocRuleDao(db);

      // 如果名称已变更，删除旧记录
      if (originalName != null && originalName != name) {
        await dao.deleteTxtTocRule(originalName);
      }

      await dao.insertTxtTocRule(TxtTocRulesCompanion(
        name: Value(name),
        rule: Value(rule),
        isEnabled: Value(isEnabled),
        scope: Value(scope),
      ));

      await _loadRules();
    } catch (e) {
      LogHelper.error('保存规则失败', error: e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('保存失败，规则名可能已存在')),
        );
      }
    }
  }

  void _showRuleEditor({TxtTocRule? existing}) {
    showDialog(
      context: context,
      builder: (ctx) => _TxtTocRuleEditorDialog(
        existing: existing,
        onSave: (name, rule, enabled, scope, originalName) {
          _saveRule(
            name: name,
            rule: rule,
            isEnabled: enabled,
            scope: scope,
            originalName: originalName,
          );
        },
      ),
    );
  }

  void _confirmDelete(String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除规则'),
        content: Text('确定要删除规则「$name」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _deleteRule(name);
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('章节识别规则'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: '添加规则',
            onPressed: () => _showRuleEditor(),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_rules.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.rule, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              '暂无自定义规则',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Text(
              '添加规则来增强章节识别能力',
              style: TextStyle(fontSize: 13, color: Colors.grey[500]),
            ),
            const SizedBox(height: 8),
            Text(
              '内置规则会自动生效，自定义规则可补充内置规则',
              style: TextStyle(fontSize: 12, color: Colors.grey[400]),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('添加规则'),
              onPressed: () => _showRuleEditor(),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Text(
            '自定义规则 (${_rules.length})',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            itemCount: _rules.length,
            onReorder: (oldIndex, newIndex) {
              setState(() {
                if (newIndex > oldIndex) newIndex--;
                final item = _rules.removeAt(oldIndex);
                _rules.insert(newIndex, item);
              });
            },
            itemBuilder: (context, index) {
              final rule = _rules[index];
              return _RuleListTile(
                key: ValueKey(rule.name),
                rule: rule,
                onToggle: (enabled) => _toggleRule(rule.name, enabled),
                onEdit: () => _showRuleEditor(existing: rule),
                onDelete: () => _confirmDelete(rule.name),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _RuleListTile extends StatelessWidget {
  final TxtTocRule rule;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _RuleListTile({
    super.key,
    required this.rule,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: Icon(
          rule.isEnabled ? Icons.check_circle : Icons.circle_outlined,
          color: rule.isEnabled ? Colors.green : Colors.grey,
          size: 20,
        ),
        title: Text(
          rule.name,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            color: rule.isEnabled ? null : Colors.grey,
          ),
        ),
        subtitle: rule.rule != null && rule.rule!.isNotEmpty
            ? Text(
                rule.rule!,
                style: TextStyle(
                  fontSize: 12,
                  fontFamily: 'monospace',
                  color: theme.colorScheme.primary.withOpacity(0.7),
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              )
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Switch(
              value: rule.isEnabled,
              onChanged: onToggle,
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                switch (value) {
                  case 'edit':
                    onEdit();
                  case 'delete':
                    onDelete();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit, size: 18),
                      SizedBox(width: 8),
                      Text('编辑'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete, size: 18, color: Colors.red),
                      SizedBox(width: 8),
                      Text('删除', style: TextStyle(color: Colors.red)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        onTap: onEdit,
      ),
    );
  }
}

/// 规则编辑对话框
class _TxtTocRuleEditorDialog extends StatefulWidget {
  final TxtTocRule? existing;
  final void Function(String name, String rule, bool enabled, String? scope, String? originalName) onSave;

  const _TxtTocRuleEditorDialog({
    this.existing,
    required this.onSave,
  });

  @override
  State<_TxtTocRuleEditorDialog> createState() => _TxtTocRuleEditorDialogState();
}

class _TxtTocRuleEditorDialogState extends State<_TxtTocRuleEditorDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _ruleController;
  late final TextEditingController _testController;
  bool _isEnabled = true;
  String? _validationError;
  String? _testResult;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _ruleController = TextEditingController(text: widget.existing?.rule ?? '');
    _testController = TextEditingController();
    _isEnabled = widget.existing?.isEnabled ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ruleController.dispose();
    _testController.dispose();
    super.dispose();
  }

  void _validateAndSave() {
    final name = _nameController.text.trim();
    final rule = _ruleController.text.trim();

    if (name.isEmpty) {
      setState(() => _validationError = '规则名称不能为空');
      return;
    }

    // 验证正则合法性
    if (rule.isNotEmpty) {
      try {
        RegExp(rule, multiLine: true);
      } catch (e) {
        setState(() => _validationError = '正则表达式无效: $e');
        return;
      }
    }

    widget.onSave(
      name,
      rule,
      _isEnabled,
      null,
      widget.existing?.name,
    );
    Navigator.pop(context);
  }

  void _testRegex() {
    final rule = _ruleController.text.trim();
    final testText = _testController.text;

    if (rule.isEmpty) {
      setState(() => _testResult = '请先输入正则表达式');
      return;
    }

    if (testText.isEmpty) {
      setState(() => _testResult = '请先输入测试文本');
      return;
    }

    try {
      final regex = RegExp(rule, multiLine: true);
      final matches = regex.allMatches(testText).toList();
      if (matches.isEmpty) {
        setState(() => _testResult = '没有匹配到任何内容');
      } else {
        setState(() => _testResult = '匹配到 ${matches.length} 处:\n${matches.map((m) => '  "${m.group(0)}" (位置 ${m.start})').join('\n')}');
      }
    } catch (e) {
      setState(() => _testResult = '正则错误: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    return AlertDialog(
      title: Text(isEditing ? '编辑规则' : '添加规则'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 规则名称
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: '规则名称',
                hintText: '例如：作者自定义章节',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            // 正则表达式
            TextField(
              controller: _ruleController,
              decoration: const InputDecoration(
                labelText: '正则表达式',
                hintText: '例如：^第.+[章节回]',
                border: OutlineInputBorder(),
                helperText: '匹配到该正则的行将被识别为章节标题',
                helperMaxLines: 2,
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 16),

            // 启用开关
            SwitchListTile(
              title: const Text('启用'),
              value: _isEnabled,
              onChanged: (v) => setState(() => _isEnabled = v),
              contentPadding: EdgeInsets.zero,
            ),

            // 验证错误
            if (_validationError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _validationError!,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
              ),

            const Divider(height: 24),

            // 测试区
            const Text(
              '测试规则',
              style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _testController,
              decoration: const InputDecoration(
                hintText: '输入测试文本，点击测试按钮查看匹配结果',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              icon: const Icon(Icons.play_arrow, size: 18),
              label: const Text('测试'),
              onPressed: _testRegex,
            ),

            // 测试结果
            if (_testResult != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    _testResult!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: _validateAndSave,
          child: Text(isEditing ? '保存' : '添加'),
        ),
      ],
    );
  }
}
