import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../providers/replace_rule_provider.dart';
import '../../data/entities/replace_rule.dart';

class ReplaceRuleEditPage extends StatefulWidget {
  final ReplaceRule? rule;
  final String? initialPattern;

  const ReplaceRuleEditPage({super.key, this.rule, this.initialPattern});

  @override
  State<ReplaceRuleEditPage> createState() => _ReplaceRuleEditPageState();
}

class _ReplaceRuleEditPageState extends State<ReplaceRuleEditPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _patternController;
  late TextEditingController _replacementController;
  late TextEditingController _groupController;
  late TextEditingController _bookSourceUrlController;
  late bool _isEnabled;
  late bool _isRegex;
  late bool _ignoreCase;
  late int _scopeType;

  @override
  void initState() {
    super.initState();
    final rule = widget.rule;
    _nameController = TextEditingController(text: rule?.name ?? '');
    _patternController = TextEditingController(
        text: rule?.pattern ?? widget.initialPattern ?? '');
    _replacementController = TextEditingController(text: rule?.replacement ?? '');
    _groupController = TextEditingController(text: rule?.group ?? '');
    _bookSourceUrlController = TextEditingController(text: rule?.bookSourceUrl ?? '');
    _isEnabled = rule?.isEnabled ?? true;
    _isRegex = rule?.isRegex ?? false;
    _ignoreCase = rule?.ignoreCase ?? true;
    _scopeType = rule?.scopeType ?? 0;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _patternController.dispose();
    _replacementController.dispose();
    _groupController.dispose();
    _bookSourceUrlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.rule != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? '编辑规则' : '添加规则'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save, color: Colors.white, size: 18),
                label: const Text('保存',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            SwitchListTile(
              title: const Text('启用规则'),
              value: _isEnabled,
              onChanged: (value) => setState(() => _isEnabled = value),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: '规则名称',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _patternController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '匹配内容 *',
                hintText: '要替换的文本或正则表达式',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return '请输入匹配内容';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _replacementController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '替换为',
                hintText: '替换后的文本，支持 \$1 \$2 等分组引用',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: CheckboxListTile(
                    title: const Text('正则表达式'),
                    value: _isRegex,
                    onChanged: (value) => setState(() => _isRegex = value ?? false),
                  ),
                ),
                Expanded(
                  child: CheckboxListTile(
                    title: const Text('忽略大小写'),
                    value: _ignoreCase,
                    onChanged: (value) => setState(() => _ignoreCase = value ?? true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _groupController,
              decoration: const InputDecoration(
                labelText: '分组',
                hintText: '用于分类筛选',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              value: _scopeType,
              decoration: const InputDecoration(
                labelText: '作用范围',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 0, child: Text('全部')),
                DropdownMenuItem(value: 1, child: Text('正文')),
                DropdownMenuItem(value: 2, child: Text('标题')),
                DropdownMenuItem(value: 3, child: Text('目录')),
              ],
              onChanged: (value) => setState(() => _scopeType = value ?? 0),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _bookSourceUrlController,
              decoration: const InputDecoration(
                labelText: '限定书源',
                hintText: '留空表示应用到所有书源',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            _buildPreview(),
          ],
        ),
      ),
    );
  }

  Widget _buildPreview() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '规则预览',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text('匹配: ${_patternController.text}'),
            Text('替换: ${_replacementController.text}'),
            Text('模式: ${_isRegex ? "正则表达式" : "普通文本"}'),
            Text('大小写: ${_ignoreCase ? "忽略" : "区分"}'),
          ],
        ),
      ),
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final rule = ReplaceRule(
      id: widget.rule?.id ?? 0,
      isEnabled: _isEnabled,
      name: _nameController.text.trim(),
      group: _groupController.text.trim().isNotEmpty ? _groupController.text.trim() : null,
      pattern: _patternController.text,
      replacement: _replacementController.text,
      isRegex: _isRegex,
      ignoreCase: _ignoreCase,
      bookSourceUrl: _bookSourceUrlController.text.trim(),
      scopeType: _scopeType,
      order: widget.rule?.order ?? 0,
    );

    final provider = context.read<ReplaceRuleProvider>();

    if (widget.rule != null) {
      provider.updateRule(rule).then((_) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('规则已更新')),
        );
      }).catchError((e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('更新失败: $e')),
        );
      });
    } else {
      provider.addRule(rule).then((_) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('规则已添加')),
        );
      }).catchError((e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('添加失败: $e')),
        );
      });
    }
  }
}
