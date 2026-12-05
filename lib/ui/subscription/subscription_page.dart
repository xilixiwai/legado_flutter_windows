import 'package:flutter/material.dart';
import '../theme/business_visual.dart';
import 'package:provider/provider.dart';
import '../../providers/subscription_provider.dart';
import '../../data/database/app_database.dart';
import '../theme/app_icons.dart';
import '../theme/moon_theme.dart';
import 'subscription_manager_moon.dart';
import 'subscription_moon_dialog.dart';
import 'article_list_page.dart';
import 'add_subscription_dialog.dart';
import 'subscription_source_form.dart';

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({
    this.onOpenMainMenu,
    this.showMainMenuButton = true,
    super.key,
  });

  final VoidCallback? onOpenMainMenu;
  final bool showMainMenuButton;

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  Rect? _dialogBounds;
  @override
  void initState() {
    super.initState();
    // 延迟加载，避免在 build 期间调用
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SubscriptionProvider>().loadSources();
    });
  }

  @override
  Widget build(BuildContext context) {
    final showMainMenuButton =
        widget.showMainMenuButton && widget.onOpenMainMenu != null;
    return Consumer<SubscriptionProvider>(
      builder: (context, provider, child) {
        if (MoonThemeTokens.maybeOf(context) != null) {
          return MoonSubscriptionManager(
            sources: provider.sources,
            loading: provider.isLoading,
            refreshing: provider.isRefreshing,
            error: provider.errorMessage,
            dialogBounds: _dialogBounds,
            onOpenMainMenu: showMainMenuButton ? widget.onOpenMainMenu : null,
            onAdd: () => _showAddDialog(provider),
            onImport: () => _showImportJsonDialog(provider),
            onRefreshAll: () => _refreshAll(provider),
            onClear: () => _confirmDeleteAll(provider),
            onRetry: () => provider.loadSources(),
            onOpen: _openSource,
            onSourceAction: (action, source) =>
                _handleSourceAction(action, source, provider),
          );
        }
        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leading: !showMainMenuButton
                ? null
                : IconButton(
                    icon: const Icon(AppIcons.menu),
                    tooltip: '主菜单',
                    onPressed: widget.onOpenMainMenu,
                  ),
            title: const Text('订阅源'),
            actions: [
              PopupMenuButton<String>(
                tooltip: '更多操作',
                onSelected: (action) => _handleMenuAction(action, provider),
                itemBuilder: (context) => appPopupMenuEntries([
                  const PopupMenuItem(
                    value: 'refresh_all',
                    child: Text('刷新全部'),
                  ),
                  const PopupMenuItem(value: 'delete_all', child: Text('清空所有')),
                ]),
              ),
            ],
          ),
          body: _buildBody(provider),
          floatingActionButton: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FloatingActionButton.small(
                heroTag: 'subscription_import_fab',
                onPressed: () => _showImportJsonDialog(provider),
                tooltip: 'JSON 导入',
                child: const Icon(Icons.code),
              ),
              const SizedBox(height: 8),
              FloatingActionButton(
                heroTag: 'subscription_add_fab',
                onPressed: () => _showAddDialog(provider),
                tooltip: '添加订阅源',
                child: const Icon(Icons.add),
              ),
            ],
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
            Icon(
              Icons.error_outline,
              size: 64,
              color: BusinessVisual.danger(context, Colors.red),
            ),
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
            Icon(
              Icons.rss_feed,
              size: 80,
              color: BusinessVisual.muted(context, Colors.grey[300]!),
            ),
            const SizedBox(height: 16),
            Text(
              '暂无订阅源',
              style: TextStyle(
                fontSize: 18,
                color: BusinessVisual.muted(context, Colors.grey),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '点击右下角 + 按钮添加订阅源',
              style: TextStyle(
                color: BusinessVisual.muted(context, Colors.grey),
              ),
            ),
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

  Widget _buildSourceCard(
    SubscriptionSource source,
    SubscriptionProvider provider,
  ) {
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
                  color: source.enabled
                      ? BusinessVisual.wash(context, Colors.blue[50]!)
                      : BusinessVisual.wash(context, Colors.grey[100]!),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.rss_feed,
                  color: source.enabled
                      ? BusinessVisual.accent(context, Colors.blue)
                      : BusinessVisual.muted(context, Colors.grey),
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
                        color: source.enabled
                            ? null
                            : BusinessVisual.muted(context, Colors.grey),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      source.sourceUrl,
                      style: TextStyle(
                        fontSize: 12,
                        color: BusinessVisual.muted(context, Colors.grey[500]!),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (source.lastUpdateTime > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '更新于 ${_formatTime(source.lastUpdateTime)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: BusinessVisual.muted(
                              context,
                              Colors.grey[400]!,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              // 操作
              PopupMenuButton<String>(
                tooltip: '更多操作',
                onSelected: (action) =>
                    _handleSourceAction(action, source, provider),
                itemBuilder: (context) => appPopupMenuEntries([
                  const PopupMenuItem(value: 'edit', child: Text('编辑')),
                  const PopupMenuItem(value: 'refresh', child: Text('刷新')),
                  PopupMenuItem(
                    value: 'toggle',
                    child: Text(source.enabled ? '禁用' : '启用'),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      '删除',
                      style: TextStyle(
                        color: BusinessVisual.danger(context, Colors.red),
                      ),
                    ),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSource(SubscriptionSource source) {
    if (!source.enabled) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('该订阅源已禁用')));
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ArticleListPage(
          sourceUrl: source.sourceUrl,
          sourceName: source.sourceName,
        ),
      ),
    );
  }

  void _showAddDialog(SubscriptionProvider provider) {
    _showManagementDialog(
      builder: (_) => SubscriptionSourceForm(
        onSave: (companion) async {
          // 检查是否已存在
          final existing = provider.sources
              .where((s) => s.sourceUrl == companion.sourceUrl.value)
              .isNotEmpty;
          if (existing) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('该订阅源已存在'),
                  backgroundColor: BusinessVisual.warning(
                    context,
                    Colors.orange,
                  ),
                ),
              );
            }
            return;
          }

          await provider.addSourceFromCompanion(companion);
          if (mounted) {
            Navigator.pop(context);
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('订阅源添加成功')));
          }
        },
      ),
    );
  }

  void _showImportJsonDialog(SubscriptionProvider provider) {
    _showManagementDialog(
      builder: (_) => AddSubscriptionDialog(
        onImportJson: (configs) async {
          final count = await provider.importFromJson(configs);
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('成功导入 $count 个订阅源')));
          }
        },
      ),
    );
  }

  void _showSourceActions(
    SubscriptionSource source,
    SubscriptionProvider provider,
  ) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: const Icon(Icons.refresh),
                title: const Text('刷新'),
                onTap: () {
                  Navigator.pop(ctx);
                  provider.refreshSource(source.sourceUrl);
                },
              ),
            ),
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: Icon(
                  source.enabled ? Icons.block : Icons.check_circle,
                ),
                title: Text(source.enabled ? '禁用' : '启用'),
                onTap: () {
                  Navigator.pop(ctx);
                  provider.toggleSource(source.sourceUrl, !source.enabled);
                },
              ),
            ),
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: Icon(
                  Icons.delete,
                  color: BusinessVisual.danger(context, Colors.red),
                ),
                title: Text(
                  '删除',
                  style: TextStyle(
                    color: BusinessVisual.danger(context, Colors.red),
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmDelete(source, provider);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleSourceAction(
    String action,
    SubscriptionSource source,
    SubscriptionProvider provider,
  ) {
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

  void _showEditDialog(
    SubscriptionSource source,
    SubscriptionProvider provider,
  ) {
    _showManagementDialog(
      builder: (_) => SubscriptionSourceForm(
        source: source,
        onSave: (companion) async {
          await provider.updateSource(companion);
          if (mounted) {
            Navigator.pop(context);
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('订阅源已更新')));
          }
        },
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('没有启用的订阅源')));
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('正在刷新 ${sources.length} 个订阅源...')));

    for (final source in sources) {
      await provider.refreshSource(source.sourceUrl);
    }

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('全部刷新完成')));
    }
  }

  void _confirmDelete(
    SubscriptionSource source,
    SubscriptionProvider provider,
  ) {
    _showManagementDialog(
      builder: (ctx) => SubscriptionConfirmationDialog(
        title: const Text('删除订阅源'),
        content: Text('确定删除「${source.sourceName}」？\n\n关联的文章也会被删除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              provider.deleteSource(source.sourceUrl);
            },
            child: Text(
              '删除',
              style: TextStyle(
                color: BusinessVisual.danger(context, Colors.red),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteAll(SubscriptionProvider provider) {
    final count = provider.sources.length;
    _showManagementDialog(
      builder: (ctx) => SubscriptionConfirmationDialog(
        title: const Text('清空所有订阅源'),
        content: Text('确定删除全部 $count 个订阅源？\n\n关联的文章也会被删除，此操作不可撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await provider.deleteAllSources();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(ok ? '已清空所有订阅源' : '清空订阅源失败')),
              );
            },
            child: Text(
              '删除',
              style: TextStyle(
                color: BusinessVisual.danger(context, Colors.red),
              ),
            ),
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

  Future<void> _showManagementDialog({required WidgetBuilder builder}) async {
    final moon = MoonThemeTokens.maybeOf(context) != null;
    await showDialog<void>(
      context: context,
      barrierColor: moon ? Colors.transparent : null,
      animationStyle: moon ? AnimationStyle.noAnimation : null,
      builder: (dialogContext) {
        if (!moon) return builder(dialogContext);
        // Center within this page, avoiding the existing main navigation/chrome.
        final viewport = MediaQuery.sizeOf(dialogContext);
        final box = context.findRenderObject()! as RenderBox;
        final origin = box.localToGlobal(Offset.zero);
        return Padding(
          padding: EdgeInsets.fromLTRB(
            origin.dx.clamp(0, viewport.width).toDouble(),
            origin.dy.clamp(0, viewport.height).toDouble(),
            (viewport.width - origin.dx - box.size.width)
                .clamp(0, viewport.width)
                .toDouble(),
            (viewport.height - origin.dy - box.size.height)
                .clamp(0, viewport.height)
                .toDouble(),
          ),
          child: MoonSubscriptionDialogScope(
            onBoundsChanged: (bounds) {
              if (mounted && _dialogBounds != bounds) {
                setState(() => _dialogBounds = bounds);
              }
            },
            child: builder(dialogContext),
          ),
        );
      },
    );
    if (mounted) setState(() => _dialogBounds = null);
  }
}
