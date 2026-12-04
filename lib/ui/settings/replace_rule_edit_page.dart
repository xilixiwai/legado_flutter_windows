import 'package:flutter/material.dart';
import '../theme/moon_theme.dart';
import 'package:provider/provider.dart';
import '../../config/app_constants.dart';
import '../../providers/replace_rule_provider.dart';
import '../../data/entities/replace_rule.dart';

class ReplaceRuleEditPage extends StatefulWidget {
  final ReplaceRule? rule;
  final String? initialPattern;

  const ReplaceRuleEditPage({super.key, this.rule, this.initialPattern});

  @visibleForTesting
  static String defaultRuleNameFromPattern(String pattern) {
    final compact = pattern
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((line) => line.isNotEmpty)
        .join(' ');
    if (compact.isEmpty) return '';
    const maxLength = 40;
    if (compact.length <= maxLength) return compact;
    return '${compact.substring(0, maxLength)}...';
  }

  static String patternFromSelectedText(String selectedText) {
    return selectedText
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        .map((line) => line.trim())
        .join('\n');
  }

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
  late TextEditingController _scopeController;
  late TextEditingController _excludeScopeController;
  late TextEditingController _timeoutController;
  late bool _isEnabled;
  late bool _isRegex;
  late bool _ignoreCase;
  late bool _scopeTitle;
  late bool _scopeContent;
  late int _scopeType;

  @override
  void initState() {
    super.initState();
    final rule = widget.rule;
    final initialPattern = widget.initialPattern ?? '';
    _nameController = TextEditingController(
      text:
          rule?.name ??
          ReplaceRuleEditPage.defaultRuleNameFromPattern(initialPattern),
    );
    _patternController = TextEditingController(
      text: rule?.pattern ?? initialPattern,
    );
    _replacementController = TextEditingController(
      text: rule?.replacement ?? '',
    );
    _groupController = TextEditingController(text: rule?.group ?? '');
    _bookSourceUrlController = TextEditingController(
      text: rule?.bookSourceUrl ?? '',
    );
    _scopeController = TextEditingController(text: rule?.scope ?? '');
    _excludeScopeController = TextEditingController(
      text: rule?.excludeScope ?? '',
    );
    _timeoutController = TextEditingController(
      text: '${rule?.timeoutMillisecond ?? 3000}',
    );
    _isEnabled = rule?.isEnabled ?? true;
    _isRegex = rule?.isRegex ?? false;
    _ignoreCase = rule?.ignoreCase ?? true;
    _scopeTitle = rule?.scopeTitle ?? false;
    _scopeContent = rule?.scopeContent ?? true;
    _scopeType = rule?.scopeType ?? 0;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _patternController.dispose();
    _replacementController.dispose();
    _groupController.dispose();
    _bookSourceUrlController.dispose();
    _scopeController.dispose();
    _excludeScopeController.dispose();
    _timeoutController.dispose();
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
                icon: Icon(
                  Icons.save,
                  color:
                      (MoonThemeTokens.maybeOf(context)?.onAccent ??
                      Colors.white),
                  size: 18,
                ),
                label: Text(
                  '保存',
                  style: TextStyle(
                    color:
                        (MoonThemeTokens.maybeOf(context)?.onAccent ??
                        Colors.white),
                    fontWeight: FontWeight.bold,
                  ),
                ),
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
                    onChanged: (value) =>
                        setState(() => _isRegex = value ?? false),
                  ),
                ),
                Expanded(
                  child: CheckboxListTile(
                    title: const Text('忽略大小写'),
                    value: _ignoreCase,
                    onChanged: (value) =>
                        setState(() => _ignoreCase = value ?? true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: CheckboxListTile(
                    title: const Text('作用于正文'),
                    value: _scopeContent,
                    onChanged: (value) =>
                        setState(() => _scopeContent = value ?? true),
                  ),
                ),
                Expanded(
                  child: CheckboxListTile(
                    title: const Text('作用于标题'),
                    value: _scopeTitle,
                    onChanged: (value) =>
                        setState(() => _scopeTitle = value ?? false),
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
              initialValue: _scopeType,
              decoration: const InputDecoration(
                labelText: '应用位置',
                helperText: '选择规则用于正文、标题或目录；通常保持“全部”即可',
                border: OutlineInputBorder(),
              ),
              items: [
                AppDropdownMenuItem(value: 0, child: Text('全部')),
                AppDropdownMenuItem(value: 1, child: Text('正文')),
                AppDropdownMenuItem(value: 2, child: Text('标题')),
                AppDropdownMenuItem(value: 3, child: Text('目录')),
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
            TextFormField(
              controller: _scopeController,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '限定范围',
                hintText: '留空表示全部；可填写书名、作者或书源地址',
                helperText: '多项可用换行、逗号或分号分隔',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _excludeScopeController,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '排除范围',
                hintText: '填写书名、作者或书源地址，匹配时不应用此规则',
                helperText: '多项可用换行、逗号或分号分隔',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _timeoutController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: '正则超时毫秒',
                hintText: '默认 3000，仅用于兼容源项目规则配置',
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
            const Text('规则预览', style: TextStyle(fontWeight: FontWeight.bold)),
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final pattern = _patternController.text;
    final name = _nameController.text.trim().isNotEmpty
        ? _nameController.text.trim()
        : ReplaceRuleEditPage.defaultRuleNameFromPattern(pattern);
    final rule = ReplaceRule(
      id: widget.rule?.id ?? 0,
      isEnabled: _isEnabled,
      name: name,
      group: _groupController.text.trim().isNotEmpty
          ? _groupController.text.trim()
          : null,
      pattern: pattern,
      replacement: _replacementController.text,
      isRegex: _isRegex,
      ignoreCase: _ignoreCase,
      bookSourceUrl: _bookSourceUrlController.text.trim(),
      scope: _scopeController.text.trim().isNotEmpty
          ? _scopeController.text.trim()
          : null,
      scopeTitle: _scopeTitle,
      scopeContent: _scopeContent,
      excludeScope: _excludeScopeController.text.trim().isNotEmpty
          ? _excludeScopeController.text.trim()
          : null,
      timeoutMillisecond: int.tryParse(_timeoutController.text.trim()) ?? 3000,
      scopeType: _scopeType,
      order: widget.rule?.order ?? 0,
    );

    final provider = context.read<ReplaceRuleProvider>();

    try {
      if (widget.rule != null) {
        await provider.updateRule(rule);
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('规则已更新')));
      } else {
        await provider.addRule(rule);
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('规则已添加')));
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${widget.rule != null ? '更新' : '添加'}失败: $e')),
      );
    }
  }
}
