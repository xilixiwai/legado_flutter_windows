import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import '../theme/moon_theme.dart';
import '../theme/business_visual.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:file_picker/file_picker.dart';
import '../../data/database/app_database.dart';
import '../../data/dao/txt_toc_rule_dao.dart';
import '../../utils/logger.dart';
import '../theme/app_icons.dart';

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
  bool _savingOrder = false;
  bool _changingRules = false;

  bool get _busy => _savingOrder || _changingRules;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadRules();
    });
  }

  Future<void> _loadRules() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final db = context.read<AppDatabase>();
      final dao = TxtTocRuleDao(db);
      final rules = await dao.getAllTxtTocRules();
      if (!mounted) return;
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
    if (_busy) return;
    setState(() => _changingRules = true);
    try {
      final db = context.read<AppDatabase>();
      final dao = TxtTocRuleDao(db);
      await dao.enableTxtTocRule(name, enabled);
      await _loadRules();
    } catch (e) {
      LogHelper.error('切换规则状态失败', error: e);
    } finally {
      if (mounted) setState(() => _changingRules = false);
    }
  }

  Future<void> _deleteRule(String name) async {
    if (_busy) return;
    setState(() => _changingRules = true);
    try {
      final db = context.read<AppDatabase>();
      final dao = TxtTocRuleDao(db);
      await dao.deleteTxtTocRule(name);
      await _loadRules();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('已删除规则: $name')));
      }
    } catch (e) {
      LogHelper.error('删除规则失败', error: e);
    } finally {
      if (mounted) setState(() => _changingRules = false);
    }
  }

  Future<void> _saveRule({
    required String name,
    String? rule,
    bool isEnabled = true,
    String? scope,
    int? sourceId,
    String? example,
    int serialNumber = 0,
    String? originalName,
  }) async {
    if (_busy) return;
    setState(() => _changingRules = true);
    try {
      final db = context.read<AppDatabase>();
      final dao = TxtTocRuleDao(db);

      // 编辑器也是排序入口。仅调整排序号时复用完整列表保存，
      // 避免原有 insert 路径因同名主键冲突而丢掉排序操作。
      if (originalName == name) {
        final current = await dao.getTxtTocRuleByName(name);
        if (current != null &&
            current.rule == rule &&
            current.isEnabled == isEnabled &&
            current.sourceId == sourceId &&
            (current.example ?? '') == (example ?? '') &&
            (scope == null || current.scope == scope)) {
          final ordered =
              (await dao.getAllTxtTocRules())
                  .map(
                    (item) => item.name == name
                        ? item.copyWith(serialNumber: serialNumber)
                        : item,
                  )
                  .toList()
                ..sort((a, b) {
                  final order = a.serialNumber.compareTo(b.serialNumber);
                  return order != 0 ? order : a.name.compareTo(b.name);
                });
          await dao.saveOrder(ordered.map((item) => item.name).toList());
          await _loadRules();
          return;
        }
      }

      final savedRule = TxtTocRulesCompanion(
        name: Value(name),
        rule: Value(rule),
        isEnabled: Value(isEnabled),
        scope: Value(scope),
        sourceId: Value(sourceId),
        example: Value(example),
        serialNumber: Value(serialNumber),
      );
      if (originalName == null) {
        await dao.insertTxtTocRule(savedRule);
      } else {
        await dao.updateTxtTocRule(originalName, savedRule);
      }

      await _loadRules();
    } catch (e) {
      LogHelper.error('保存规则失败', error: e);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('保存失败，规则名可能已存在')));
      }
    } finally {
      if (mounted) setState(() => _changingRules = false);
    }
  }

  void _moveRule(int oldIndex, int newIndex) {
    // onReorderItem 已由 Flutter 调整目标索引，不能再减一。
    if (_busy || _loading || oldIndex == newIndex) return;
    final ordered = List<TxtTocRule>.of(_rules);
    ordered.insert(newIndex, ordered.removeAt(oldIndex));
    _saveOrder(ordered);
  }

  Future<void> _saveOrder(List<TxtTocRule> ordered) async {
    final dao = TxtTocRuleDao(context.read<AppDatabase>());
    final previous = _rules;
    setState(() {
      _rules = ordered;
      _savingOrder = true;
    });
    try {
      final saved = await dao.saveOrder(
        ordered.map((rule) => rule.name).toList(),
      );
      if (mounted) setState(() => _rules = saved);
    } catch (error, stackTrace) {
      LogHelper.error('保存章节规则顺序失败', error: error, stackTrace: stackTrace);
      if (!mounted) return;
      setState(() => _rules = previous);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('排序保存失败，已恢复原顺序，请重试')));
    } finally {
      if (mounted) setState(() => _savingOrder = false);
    }
  }

  void _showRuleEditor({TxtTocRule? existing}) {
    showDialog(
      context: context,
      builder: (ctx) => _TxtTocRuleEditorDialog(
        existing: existing,
        onSave:
            (
              name,
              rule,
              enabled,
              scope,
              sourceId,
              example,
              serialNumber,
              originalName,
            ) {
              _saveRule(
                name: name,
                rule: rule,
                isEnabled: enabled,
                scope: scope,
                sourceId: sourceId,
                example: example,
                serialNumber: serialNumber,
                originalName: originalName,
              );
            },
      ),
    );
  }

  /// 批量导入章节规则（支持原项目 JSON 格式）
  Future<void> _batchImportRules() async {
    final controller = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('批量导入章节规则'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('粘贴 JSON 数组格式的规则数据，或从文件导入：'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.file_open, size: 18),
                    label: const Text('从文件导入'),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _importRulesFromFile();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '或直接粘贴 JSON：',
              style: TextStyle(
                color: BusinessVisual.muted(context, Colors.grey),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: 500,
              height: 300,
              child: TextField(
                controller: controller,
                maxLines: null,
                expands: true,
                decoration: const InputDecoration(
                  hintText:
                      '[\n  {\n    "name": "目录(去空白)",\n    "rule": "(?<=[　\\\\s])(?:序章|楔子|正文...",\n    "enable": true\n  }\n]',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.all(12),
                ),
                style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () async {
              final jsonText = controller.text.trim();
              if (jsonText.isEmpty) return;
              Navigator.pop(ctx);
              await _processImportJson(jsonText);
            },
            child: const Text('导入'),
          ),
        ],
      ),
    );
  }

  /// 从文件导入规则
  Future<void> _importRulesFromFile() async {
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
        dialogTitle: '选择规则 JSON 文件',
      );
      if (picked == null || picked.path == null) return;

      final file = File(picked.path!);
      final jsonText = await file.readAsString();
      await _processImportJson(jsonText);
    } catch (e) {
      LogHelper.error('读取规则文件失败', error: e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('读取文件失败: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  /// 解析并导入 JSON 规则数据
  Future<void> _processImportJson(String jsonText) async {
    if (_busy || !mounted) return;
    setState(() => _changingRules = true);
    try {
      final List<dynamic> jsonList = jsonDecode(jsonText);
      final db = context.read<AppDatabase>();
      final dao = TxtTocRuleDao(db);

      int successCount = 0;
      int skipCount = 0;

      final List<TxtTocRulesCompanion> rulesToImport = [];
      for (final json in jsonList) {
        try {
          final map = json as Map<String, dynamic>;
          final name = map['name'] as String? ?? '';
          final rule = map['rule'] as String? ?? '';
          if (name.isEmpty) {
            skipCount++;
            continue;
          }
          // 兼容原项目格式：字段名 enable -> isEnabled
          final enable =
              (map['enable'] as bool?) ?? (map['isEnabled'] as bool?) ?? true;
          final serialNumber =
              (map['serialNumber'] as num?)?.toInt() ?? successCount;
          final sourceId =
              (map['sourceId'] as num?)?.toInt() ??
              (map['id'] as num?)?.toInt();
          final example = map['example'] as String?;

          rulesToImport.add(
            TxtTocRulesCompanion(
              name: Value(name),
              rule: Value(rule),
              isEnabled: Value(enable),
              sourceId: Value(sourceId),
              example: Value(example),
              serialNumber: Value(serialNumber),
            ),
          );
          successCount++;
        } catch (e) {
          skipCount++;
          LogHelper.error('解析规则条目失败', error: e);
        }
      }

      if (rulesToImport.isNotEmpty) {
        await dao.importTxtTocRules(rulesToImport);
      }

      await _loadRules();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导入完成: 成功 $successCount 条, 跳过 $skipCount 条')),
        );
      }
    } catch (e) {
      LogHelper.error('导入规则失败', error: e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('JSON 格式错误: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _changingRules = false);
    }
  }

  /// 导出规则为 JSON 文件
  Future<void> _exportRules() async {
    try {
      final db = context.read<AppDatabase>();
      final dao = TxtTocRuleDao(db);
      final rules = await dao.getAllTxtTocRules();

      // 兼容原项目格式
      final jsonList = rules
          .map(
            (rule) => {
              'name': rule.name,
              'rule': rule.rule ?? '',
              'enable': rule.isEnabled,
              'example': rule.example ?? '',
              'serialNumber': rule.serialNumber,
              'id': rule.sourceId ?? -1,
            },
          )
          .toList();

      final jsonString = const JsonEncoder.withIndent('  ').convert(jsonList);

      // 选择保存位置。file_picker 12 起 saveFile 的 bytes 必填、且由它负责落盘。
      final savedUri = await FilePicker.saveFile(
        dialogTitle: '导出章节规则',
        fileName: 'chapter_rules_${DateTime.now().millisecondsSinceEpoch}.json',
        bytes: utf8.encode(jsonString),
        mimeType: 'application/json',
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (savedUri == null) return;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('已导出 ${rules.length} 条规则到: ${savedUri.toFilePath()}'),
          ),
        );
      }
    } catch (e) {
      LogHelper.error('导出规则失败', error: e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导出失败: $e'), backgroundColor: Colors.red),
        );
      }
    }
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
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('章节识别规则'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: '返回',
            onPressed: _busy ? null : () => Navigator.pop(context),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.upload_file),
              tooltip: '批量导入',
              onPressed: _busy || _loading ? null : _batchImportRules,
            ),
            IconButton(
              icon: const Icon(Icons.download),
              tooltip: '导出规则',
              onPressed: _busy || _loading ? null : _exportRules,
            ),
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: '添加规则',
              onPressed: _busy || _loading ? null : () => _showRuleEditor(),
            ),
          ],
        ),
        body: AbsorbPointer(absorbing: _busy, child: _buildBody()),
      ),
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
            Icon(
              Icons.rule,
              size: 64,
              color: BusinessVisual.muted(context, Colors.grey),
            ),
            const SizedBox(height: 16),
            Text(
              '暂无自定义规则',
              style: TextStyle(
                fontSize: 16,
                color: BusinessVisual.muted(context, Colors.grey),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '添加规则来增强章节识别能力',
              style: TextStyle(
                fontSize: 13,
                color: BusinessVisual.muted(context, Colors.grey[500]!),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '内置规则会自动生效，自定义规则可补充内置规则',
              style: TextStyle(
                fontSize: 12,
                color: BusinessVisual.muted(context, Colors.grey[400]!),
              ),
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
            '自定义规则 (${_rules.length})${_savingOrder ? ' · 正在保存顺序…' : ''}',
            style: TextStyle(
              fontSize: 13,
              color: BusinessVisual.muted(context, Colors.grey[600]!),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            itemCount: _rules.length,
            onReorderItem: _moveRule,
            itemBuilder: (context, index) {
              final rule = _rules[index];
              return _RuleListTile(
                key: ValueKey(rule.name),
                rule: rule,
                onMoveToTop: index == 0 || _busy
                    ? null
                    : () => _moveRule(index, 0),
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
  final VoidCallback? onMoveToTop;

  const _RuleListTile({
    super.key,
    required this.rule,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    required this.onMoveToTop,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: Icon(
          rule.isEnabled ? Icons.check_circle : Icons.circle_outlined,
          color: rule.isEnabled
              ? Colors.green
              : BusinessVisual.muted(context, Colors.grey),
          size: 20,
        ),
        title: Text(
          rule.name,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            color: rule.isEnabled
                ? null
                : BusinessVisual.muted(context, Colors.grey),
          ),
        ),
        subtitle: rule.rule != null && rule.rule!.isNotEmpty
            ? Text(
                rule.rule!,
                style: TextStyle(
                  fontSize: 12,
                  fontFamily: 'monospace',
                  color: theme.colorScheme.primary.withValues(alpha: 0.7),
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              )
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              // 禁用时也消费点击，避免穿透到整行的编辑操作。
              onTap: onMoveToTop == null ? () {} : null,
              child: IconButton(
                key: ValueKey('move-to-top-${rule.name}'),
                icon: const Icon(AppIcons.moveToTop, size: 20),
                tooltip: '调整到顶部',
                onPressed: onMoveToTop,
              ),
            ),
            Switch(value: rule.isEnabled, onChanged: onToggle),
            PopupMenuButton<String>(
              tooltip: '更多操作',
              onSelected: (value) {
                switch (value) {
                  case 'edit':
                    onEdit();
                  case 'delete':
                    onDelete();
                }
              },
              itemBuilder: (context) => appPopupMenuEntries([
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
              ]),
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
  final void Function(
    String name,
    String rule,
    bool enabled,
    String? scope,
    int? sourceId,
    String? example,
    int serialNumber,
    String? originalName,
  )
  onSave;

  const _TxtTocRuleEditorDialog({this.existing, required this.onSave});

  @override
  State<_TxtTocRuleEditorDialog> createState() =>
      _TxtTocRuleEditorDialogState();
}

class _TxtTocRuleEditorDialogState extends State<_TxtTocRuleEditorDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _ruleController;
  late final TextEditingController _testController;
  late final TextEditingController _serialController;
  bool _isEnabled = true;
  String? _validationError;
  String? _testResult;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _ruleController = TextEditingController(text: widget.existing?.rule ?? '');
    _testController = TextEditingController(
      text: widget.existing?.example ?? '',
    );
    _serialController = TextEditingController(
      text: '${widget.existing?.serialNumber ?? 0}',
    );
    _isEnabled = widget.existing?.isEnabled ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ruleController.dispose();
    _testController.dispose();
    _serialController.dispose();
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
      widget.existing?.scope,
      widget.existing?.sourceId,
      _testController.text.trim().isNotEmpty
          ? _testController.text.trim()
          : null,
      int.tryParse(_serialController.text.trim()) ??
          widget.existing?.serialNumber ??
          0,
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
        setState(
          () => _testResult =
              '匹配到 ${matches.length} 处:\n${matches.map((m) => '  "${m.group(0)}" (位置 ${m.start})').join('\n')}',
        );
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

            TextField(
              controller: _serialController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: '排序号',
                hintText: '数值越小越靠前',
                border: OutlineInputBorder(),
              ),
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
                    color: BusinessVisual.wash(context, Colors.grey[100]!),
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
