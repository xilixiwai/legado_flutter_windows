import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/rule_sub_provider.dart';
import '../theme/moon_theme.dart';
import 'rule_sub_manager_moon.dart';

class RuleSubPage extends StatefulWidget {
  const RuleSubPage({super.key});

  @override
  State<RuleSubPage> createState() => _RuleSubPageState();
}

class _RuleSubPageState extends State<RuleSubPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<RuleSubProvider>().loadSubs();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (MoonThemeTokens.maybeOf(context) != null) {
      return const MoonRuleSubManagerPage();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('书源订阅'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          Consumer<RuleSubProvider>(
            builder: (context, provider, _) {
              return IconButton(
                icon: provider.isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
                tooltip: '更新全部订阅',
                onPressed: provider.isLoading ? null : () => _updateAll(provider),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: '添加订阅',
            onPressed: _showAddDialog,
          ),
        ],
      ),
      body: Consumer<RuleSubProvider>(
        builder: (context, provider, child) {
          if (provider.subs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.rss_feed, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text('暂无订阅源', style: TextStyle(color: Colors.grey, fontSize: 16)),
                  const SizedBox(height: 8),
                  Text(
                    '点击右上角 + 添加书源订阅 URL',
                    style: TextStyle(color: Colors.grey[500], fontSize: 13),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: provider.subs.length,
            itemBuilder: (context, index) {
              final sub = provider.subs[index];
              final lastUpdate = sub.lastUpdateTime > 0
                  ? DateTime.fromMillisecondsSinceEpoch(sub.lastUpdateTime)
                  : null;
              final timeStr = lastUpdate != null
                  ? '${lastUpdate.month}/${lastUpdate.day} ${lastUpdate.hour}:${lastUpdate.minute.toString().padLeft(2, '0')}'
                  : '从未更新';

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: sub.enabled ? Colors.green[100] : Colors.grey[200],
                    child: Icon(
                      Icons.rss_feed,
                      color: sub.enabled ? Colors.green[700] : Colors.grey,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    sub.sourceName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sub.sourceUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                      ),
                      Text('更新: $timeStr', style: TextStyle(fontSize: 11, color: Colors.grey[400])),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: sub.enabled,
                        onChanged: (v) => provider.toggleEnabled(sub.sourceUrl, v),
                      ),
                      IconButton(
                        icon: const Icon(Icons.sync, size: 20),
                        tooltip: '更新此订阅',
                        onPressed: () => _updateSingle(provider, sub.sourceUrl),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 20),
                        tooltip: '删除',
                        onPressed: () => _confirmDelete(provider, sub.sourceUrl, sub.sourceName),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showAddDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('添加书源订阅'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: '输入订阅 URL',
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              final url = controller.text.trim();
              if (url.isEmpty) return;
              Navigator.pop(ctx);
              try {
                await context.read<RuleSubProvider>().addSub(url);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('订阅已添加')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('添加失败: $e')),
                  );
                }
              }
            },
            child: const Text('添加'),
          ),
        ],
      ),
    );
  }

  Future<void> _updateSingle(RuleSubProvider provider, String url) async {
    try {
      final count = await provider.updateFromSub(url);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('更新完成，导入 $count 个书源')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('更新失败: $e')),
        );
      }
    }
  }

  Future<void> _updateAll(RuleSubProvider provider) async {
    final count = await provider.updateAllEnabled();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('全部更新完成，共导入 $count 个书源')),
      );
    }
  }

  void _confirmDelete(RuleSubProvider provider, String url, String name) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除订阅'),
        content: Text('确定删除订阅 "$name"？\n（不会删除已导入的书源）'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              provider.deleteSub(url);
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
