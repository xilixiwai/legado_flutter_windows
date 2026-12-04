import 'package:flutter/material.dart';
import '../theme/moon_theme.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../providers/replace_rule_provider.dart';
import '../../data/entities/replace_rule.dart';
import 'replace_rule_edit_page.dart';

class ReplaceRulePage extends StatefulWidget {
  const ReplaceRulePage({super.key});

  @override
  State<ReplaceRulePage> createState() => _ReplaceRulePageState();
}

class _ReplaceRulePageState extends State<ReplaceRulePage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('替换规则'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: '更多操作',
            onSelected: _handleMenuAction,
            itemBuilder: (context) => appPopupMenuEntries([
              const PopupMenuItem(value: 'import', child: Text('导入')),
              const PopupMenuItem(value: 'export_all', child: Text('导出全部')),
            ]),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildSearchBar(),
          _buildGroupFilter(),
          Expanded(child: _buildRuleList()),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'replace_rule_fab',
        onPressed: () => _addRule(),
        tooltip: '添加规则',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: '搜索规则...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    context.read<ReplaceRuleProvider>().setSearchQuery('');
                  },
                )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        onChanged: (value) {
          context.read<ReplaceRuleProvider>().setSearchQuery(value);
          setState(() {});
        },
      ),
    );
  }

  Widget _buildGroupFilter() {
    return Consumer<ReplaceRuleProvider>(
      builder: (context, provider, child) {
        final groups = provider.getGroups();
        if (groups.isEmpty) return const SizedBox.shrink();

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              FilterChip(
                label: const Text('全部'),
                selected: provider.filterGroup == null,
                onSelected: (_) => provider.setFilterGroup(null),
              ),
              const SizedBox(width: 8),
              ...groups.map((group) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(group),
                      selected: provider.filterGroup == group,
                      onSelected: (_) => provider.setFilterGroup(
                        provider.filterGroup == group ? null : group,
                      ),
                    ),
                  )),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRuleList() {
    return Consumer<ReplaceRuleProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (provider.rules.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.find_replace, size: 64, color: Colors.grey),
                const SizedBox(height: 16),
                const Text('暂无替换规则', style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () => _addRule(),
                  child: const Text('添加规则'),
                ),
              ],
            ),
          );
        }

        return ReorderableListView.builder(
          itemCount: provider.rules.length,
          onReorderItem: (oldIndex, newIndex) {
            context.read<ReplaceRuleProvider>().reorder(oldIndex, newIndex);
          },
          itemBuilder: (context, index) {
            final rule = provider.rules[index];
            return _buildRuleItem(rule, provider);
          },
        );
      },
    );
  }

  Widget _buildRuleItem(ReplaceRule rule, ReplaceRuleProvider provider) {
    return Card(
      key: ValueKey(rule.id),
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: ListTile(
        leading: Switch(
          value: rule.isEnabled,
          onChanged: (value) => provider.toggleEnabled(rule.id, value),
        ),
        title: Text(
          rule.name.isNotEmpty ? rule.name : '未命名规则',
          style: TextStyle(
            decoration: rule.isEnabled ? null : TextDecoration.lineThrough,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '匹配: ${rule.pattern}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
            Text(
              '替换: ${rule.replacement}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
            Row(
              children: [
                if (rule.isRegex)
                  _buildTag('正则', Colors.blue),
                if (rule.ignoreCase)
                  _buildTag('忽略大小写', Colors.green),
                if (rule.group != null && rule.group!.isNotEmpty)
                  _buildTag(rule.group!, Colors.orange),
              ],
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          tooltip: '更多操作',
          onSelected: (action) => _handleRuleAction(action, rule),
          itemBuilder: (context) => appPopupMenuEntries([
            const PopupMenuItem(value: 'edit', child: Text('编辑')),
            const PopupMenuItem(value: 'export', child: Text('导出')),
            const PopupMenuItem(value: 'delete', child: Text('删除')),
          ]),
        ),
        onTap: () => _editRule(rule),
      ),
    );
  }

  Widget _buildTag(String label, Color color) {
    return Container(
      margin: const EdgeInsets.only(right: 4, top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, color: color),
      ),
    );
  }

  void _handleMenuAction(String action) {
    switch (action) {
      case 'import':
        _importRules();
        break;
      case 'export_all':
        _exportAllRules();
        break;
    }
  }

  void _handleRuleAction(String action, ReplaceRule rule) {
    switch (action) {
      case 'edit':
        _editRule(rule);
        break;
      case 'export':
        _exportSingleRule(rule);
        break;
      case 'delete':
        _deleteRule(rule);
        break;
    }
  }

  void _addRule() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ReplaceRuleEditPage(),
      ),
    ).then((_) {
      if (!mounted) return;
      context.read<ReplaceRuleProvider>().loadRules();
    });
  }

  void _editRule(ReplaceRule rule) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReplaceRuleEditPage(rule: rule),
      ),
    ).then((_) {
      if (!mounted) return;
      context.read<ReplaceRuleProvider>().loadRules();
    });
  }

  void _deleteRule(ReplaceRule rule) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除规则'),
        content: Text('确定删除规则"${rule.name}"？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              context.read<ReplaceRuleProvider>().deleteRule(rule.id);
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _importRules() {
    showDialog(
      context: context,
      builder: (context) => _ImportDialog(),
    );
  }

  Future<void> _exportAllRules() async {
    final json = context.read<ReplaceRuleProvider>().exportToJson();
    await Clipboard.setData(ClipboardData(text: json));
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('导出规则'),
        content: const Text('JSON 已复制到剪贴板'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportSingleRule(ReplaceRule rule) async {
    final json = context.read<ReplaceRuleProvider>().exportToJson(ids: [rule.id]);
    await Clipboard.setData(ClipboardData(text: json));
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('导出规则'),
        content: Text('已导出规则"${rule.name}"'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }
}

class _ImportDialog extends StatefulWidget {
  @override
  State<_ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<_ImportDialog> {
  final _controller = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('导入替换规则'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('请粘贴规则 JSON：'),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            maxLines: 10,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: '[\n  {"name": "规则1", "pattern": "...", ...},\n  ...\n]',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _import,
          child: _isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('导入'),
        ),
      ],
    );
  }

  Future<void> _import() async {
    if (_controller.text.isEmpty) return;

    setState(() => _isLoading = true);

    try {
      final count = await context.read<ReplaceRuleProvider>().importFromJson(
            _controller.text,
          );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('成功导入 $count 条规则')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导入失败: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
}
