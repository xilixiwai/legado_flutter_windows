import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' hide Column;
import '../../providers/subscription_provider.dart';
import '../../data/database/app_database.dart';
import 'article_list_page.dart';
import 'add_subscription_dialog.dart';

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key});

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  @override
  void initState() {
    super.initState();
    // 延迟加载，避免在 build 期间调用
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SubscriptionProvider>().loadSources();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SubscriptionProvider>(
      builder: (context, provider, child) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('订阅源'),
            actions: [
              PopupMenuButton<String>(
                tooltip: '更多操作',
                onSelected: (action) => _handleMenuAction(action, provider),
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'refresh_all', child: Text('刷新全部')),
                  const PopupMenuItem(value: 'delete_all', child: Text('清空所有')),
                ],
              ),
            ],
          ),
          body: _buildBody(provider),
          floatingActionButton: FloatingActionButton(
            onPressed: () => _showAddDialog(provider),
            tooltip: '添加订阅源',
            child: const Icon(Icons.add),
          ),
        );
      },
    );
  }

  Widget _buildBody(SubscriptionProvider provider) {
    if (provider.isLoading && provider.sources.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.errorMessage != null && provider.sources.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(provider.errorMessage!),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => provider.loadSources(),
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }

    if (provider.sources.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.rss_feed, size: 80, color: Colors.grey[300]),
            const SizedBox(height: 16),
            const Text('暂无订阅源', style: TextStyle(fontSize: 18, color: Colors.grey)),
            const SizedBox(height: 8),
            const Text('点击右下角 + 按钮添加订阅源', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => provider.loadSources(),
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 80),
        itemCount: provider.sources.length,
        itemBuilder: (context, index) {
          final source = provider.sources[index];
          return _buildSourceCard(source, provider);
        },
      ),
    );
  }

  Widget _buildSourceCard(SubscriptionSource source, SubscriptionProvider provider) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: InkWell(
        onTap: () => _openSource(source),
        onLongPress: () => _showSourceActions(source, provider),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // 图标
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: source.enabled ? Colors.blue[50] : Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.rss_feed,
                  color: source.enabled ? Colors.blue : Colors.grey,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              // 信息
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      source.sourceName,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: source.enabled ? null : Colors.grey,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      source.sourceUrl,
                      style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (source.lastUpdateTime > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '更新于 ${_formatTime(source.lastUpdateTime)}',
                          style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                        ),
                      ),
                  ],
                ),
              ),
              // 操作
              PopupMenuButton<String>(
                tooltip: '更多操作',
                onSelected: (action) => _handleSourceAction(action, source, provider),
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'edit', child: Text('编辑')),
                  const PopupMenuItem(value: 'refresh', child: Text('刷新')),
                  PopupMenuItem(
                    value: 'toggle',
                    child: Text(source.enabled ? '禁用' : '启用'),
                  ),
                  const PopupMenuItem(value: 'delete', child: Text('删除', style: TextStyle(color: Colors.red))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSource(SubscriptionSource source) {
    if (!source.enabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('该订阅源已禁用')),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ArticleListPage(sourceUrl: source.sourceUrl, sourceName: source.sourceName),
      ),
    );
  }

  void _showAddDialog(SubscriptionProvider provider) {
    showDialog(
      context: context,
      builder: (_) => AddSubscriptionDialog(
        onAdd: (name, url, group, header) async {
          final success = await provider.addSource(
            name: name,
            url: url,
            group: group,
            header: header,
          );
          if (success && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('订阅源添加成功')),
            );
          }
        },
        onImportJson: (configs) async {
          final count = await provider.importFromJson(configs);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('成功导入 $count 个订阅源')),
            );
          }
        },
      ),
    );
  }

  void _showSourceActions(SubscriptionSource source, SubscriptionProvider provider) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.refresh),
              title: const Text('刷新'),
              onTap: () {
                Navigator.pop(ctx);
                provider.refreshSource(source.sourceUrl);
              },
            ),
            ListTile(
              leading: Icon(source.enabled ? Icons.block : Icons.check_circle),
              title: Text(source.enabled ? '禁用' : '启用'),
              onTap: () {
                Navigator.pop(ctx);
                provider.toggleSource(source.sourceUrl, !source.enabled);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('删除', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(ctx);
                _confirmDelete(source, provider);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _handleSourceAction(String action, SubscriptionSource source, SubscriptionProvider provider) {
    switch (action) {
      case 'edit':
        _showEditDialog(source, provider);
        break;
      case 'refresh':
        provider.refreshSource(source.sourceUrl);
        break;
      case 'toggle':
        provider.toggleSource(source.sourceUrl, !source.enabled);
        break;
      case 'delete':
        _confirmDelete(source, provider);
        break;
    }
  }

  void _showEditDialog(SubscriptionSource source, SubscriptionProvider provider) {
    final nameController = TextEditingController(text: source.sourceName);
    final groupController = TextEditingController(text: source.sourceGroup ?? '');
    final headerController = TextEditingController(text: source.header ?? '');
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('编辑订阅源'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: '名称',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return '请输入名称';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  initialValue: source.sourceUrl,
                  decoration: const InputDecoration(
                    labelText: 'URL',
                    border: OutlineInputBorder(),
                    filled: true,
                  ),
                  readOnly: true, // URL 不可修改
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: groupController,
                  decoration: const InputDecoration(
                    labelText: '分组（可选）',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: headerController,
                  decoration: const InputDecoration(
                    labelText: '自定义请求头（可选）',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;

              // 更新订阅源
              final updated = SubscriptionSourcesCompanion(
                sourceUrl: Value(source.sourceUrl),
                sourceName: Value(nameController.text.trim()),
                sourceGroup: Value(groupController.text.trim().isEmpty ? null : groupController.text.trim()),
                header: Value(headerController.text.trim().isEmpty ? null : headerController.text.trim()),
              );

              await provider.updateSource(updated);
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('订阅源已更新')),
                );
              }
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  void _handleMenuAction(String action, SubscriptionProvider provider) {
    switch (action) {
      case 'refresh_all':
        _refreshAll(provider);
        break;
      case 'delete_all':
        _confirmDeleteAll(provider);
        break;
    }
  }

  Future<void> _refreshAll(SubscriptionProvider provider) async {
    final sources = provider.sources.where((s) => s.enabled).toList();
    if (sources.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('没有启用的订阅源')),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('正在刷新 ${sources.length} 个订阅源...')),
    );

    for (final source in sources) {
      await provider.refreshSource(source.sourceUrl);
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('全部刷新完成')),
      );
    }
  }

  void _confirmDelete(SubscriptionSource source, SubscriptionProvider provider) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除订阅源'),
        content: Text('确定删除「${source.sourceName}」？\n\n关联的文章也会被删除。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              provider.deleteSource(source.sourceUrl);
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteAll(SubscriptionProvider provider) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空所有订阅源'),
        content: const Text('确定删除所有订阅源？\n\n此操作不可撤销。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              // TODO: 实现批量删除
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  String _formatTime(int timestamp) {
    if (timestamp <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inHours < 1) return '${diff.inMinutes} 分钟前';
    if (diff.inDays < 1) return '${diff.inHours} 小时前';
    if (diff.inDays < 30) return '${diff.inDays} 天前';
    return '${dt.month}-${dt.day}';
  }
}
