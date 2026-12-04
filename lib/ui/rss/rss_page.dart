import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/rss_provider.dart';
import '../../data/entities/rss_source.dart';
import '../../data/entities/rss_article.dart';
import '../../utils/text_sanitizer.dart';
import '../../utils/logger.dart';
import '../theme/moon_theme.dart';
import 'rss_article_list_moon.dart';
import 'rss_source_list_moon.dart';

class RssPage extends StatefulWidget {
  const RssPage({super.key});

  @override
  State<RssPage> createState() => _RssPageState();
}

class _RssPageState extends State<RssPage> {
  bool _loadingSources = true;
  bool _sourceOperation = false;
  String _sourceActivity = '正在刷新RSS源...';
  String? _sourceError;
  String? _sourceNotice;
  List<String> _retryUrls = [];
  Rect? _dialogBounds;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadSources(context.read<RssProvider>());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<RssProvider>(
      builder: (context, provider, _) {
        // 有选中的源 → 显示文章列表
        if (provider.currentSourceUrl != null) {
          return _buildArticleList(provider);
        }
        // 否则显示源列表
        return _buildSourceList(provider);
      },
    );
  }

  // === 源列表 ===

  Widget _buildSourceList(RssProvider provider) {
    if (MoonThemeTokens.maybeOf(context) != null) {
      return MoonRssSourceList(
        sources: provider.sources,
        loading: _loadingSources,
        refreshing: _sourceOperation || provider.isLoading,
        error: _sourceError,
        notice: _sourceNotice,
        dialogBounds: _dialogBounds,
        activity: _sourceActivity,
        onBack: () => Navigator.maybePop(context),
        onAdd: () => _showMoonAddDialog(provider),
        onRefreshAll: () => _refreshMoonSources(
          provider,
          provider.sources
              .where((source) => source.enabled)
              .map((source) => source.sourceUrl)
              .toList(),
        ),
        onRefresh: (source) =>
            _refreshMoonSources(provider, [source.sourceUrl]),
        onDelete: (source) => _confirmMoonDelete(provider, source),
        onOpen: (source) => provider.loadArticles(source.sourceUrl),
        onRetry: () => _retryUrls.isEmpty
            ? _loadSources(provider)
            : _refreshMoonSources(provider, List.of(_retryUrls)),
        onDismissNotice: () => setState(() => _sourceNotice = null),
      );
    }
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text('RSS 订阅'),
        actions: [
          IconButton(
            icon: provider.isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            tooltip: '刷新全部',
            onPressed: provider.isLoading ? null : () => _refreshAll(provider),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: '添加 RSS 源',
            onPressed: () => _showAddDialog(provider),
          ),
        ],
      ),
      body: provider.sources.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.rss_feed, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text(
                    '暂无 RSS 源',
                    style: TextStyle(color: Colors.grey, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '点击右上角 + 添加 RSS 订阅源',
                    style: TextStyle(color: Colors.grey[500], fontSize: 13),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: provider.sources.length,
              itemBuilder: (context, index) =>
                  _buildSourceItem(provider, provider.sources[index]),
            ),
    );
  }

  Future<void> _backToSourceList(RssProvider provider) async {
    await provider.backToSourceList();
  }

  PreferredSizeWidget _buildArticleAppBar(RssProvider provider) {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        tooltip: '返回',
        onPressed: () => _backToSourceList(provider),
      ),
      title: Text(TextSanitizer.displayText(_getSourceName(provider))),
      actions: [
        IconButton(
          icon: provider.isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh),
          tooltip: '刷新',
          onPressed: provider.isLoading
              ? null
              : () => _refreshSource(provider, provider.currentSourceUrl!),
        ),
        PopupMenuButton<String>(
          tooltip: '已读记录管理',
          icon: const Icon(Icons.more_vert),
          onSelected: (action) => _handleArticleListAction(provider, action),
          itemBuilder: (context) => appPopupMenuEntries(const [
            PopupMenuItem(
              value: 'clear_current_read',
              child: ListTile(
                leading: Icon(Icons.visibility_off_outlined),
                title: Text('清空本源已读记录'),
                dense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
            PopupMenuItem(
              value: 'clear_all_read',
              child: ListTile(
                leading: Icon(Icons.clear_all),
                title: Text('清空全部已读记录'),
                dense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ]),
        ),
      ],
    );
  }

  Widget _buildSourceItem(RssProvider provider, RssSource source) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: source.enabled ? Colors.blue[100] : Colors.grey[200],
          child: Icon(
            Icons.rss_feed,
            color: source.enabled ? Colors.blue[700] : Colors.grey,
            size: 20,
          ),
        ),
        title: Text(
          TextSanitizer.displayText(source.sourceName),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          TextSanitizer.displayText(source.sourceUrl),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: Colors.grey[500]),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.sync, size: 20),
              tooltip: '刷新',
              onPressed: () => _refreshSource(provider, source.sourceUrl),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20),
              tooltip: '删除',
              onPressed: () => _confirmDelete(provider, source),
            ),
          ],
        ),
        onTap: () {
          provider.loadArticles(source.sourceUrl);
        },
      ),
    );
  }

  // === 文章列表 ===

  Widget _buildArticleList(RssProvider provider) {
    final sourceUrl = provider.currentSourceUrl!;
    final moon = MoonThemeTokens.maybeOf(context) != null;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _backToSourceList(provider);
      },
      child: moon
          ? MoonRssArticleList(
              key: ValueKey((provider, sourceUrl)),
              provider: provider,
              sourceUrl: sourceUrl,
              sourceName: TextSanitizer.displayText(_getSourceName(provider)),
              onBack: () => _backToSourceList(provider),
              onRefresh: () => _refreshSource(provider, sourceUrl),
              onOpen: _openArticle,
            )
          : _buildLegacyArticleList(provider),
    );
  }

  Widget _buildLegacyArticleList(RssProvider provider) {
    return Scaffold(
      appBar: _buildArticleAppBar(provider),
      body: provider.isLoadingArticles
          ? const Center(child: CircularProgressIndicator())
          : provider.articles.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.article, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text('暂无文章', style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () =>
                        _refreshSource(provider, provider.currentSourceUrl!),
                    child: const Text('刷新'),
                  ),
                ],
              ),
            )
          : ListView.builder(
              itemCount: provider.articles.length,
              itemBuilder: (context, index) =>
                  _buildArticleItem(provider, provider.articles[index]),
            ),
    );
  }

  Widget _buildArticleItem(RssProvider provider, RssArticle article) {
    return FutureBuilder<bool>(
      future: provider.isRead(article.origin, article.link),
      builder: (context, snapshot) {
        final isRead = snapshot.data ?? false;
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: ListTile(
            leading: article.image != null && article.image!.isNotEmpty
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: CachedNetworkImage(
                      imageUrl: article.image!,
                      width: 55,
                      height: 55,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => _buildArticlePlaceholder(),
                    ),
                  )
                : _buildArticlePlaceholder(),
            title: Text(
              TextSanitizer.displayText(article.title),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                color: isRead ? Colors.grey[600] : null,
              ),
            ),
            subtitle: TextSanitizer.hasDisplayText(article.description)
                ? Text(
                    TextSanitizer.displayText(article.description),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                  )
                : null,
            trailing: PopupMenuButton<String>(
              tooltip: '文章操作',
              onSelected: (action) =>
                  _handleArticleAction(provider, article, action),
              itemBuilder: (context) => appPopupMenuEntries([
                PopupMenuItem(
                  value: isRead ? 'mark_unread' : 'mark_read',
                  child: ListTile(
                    leading: Icon(
                      isRead
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                    title: Text(isRead ? '标记未读' : '标记已读'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ]),
            ),
            onTap: () {
              provider.markAsRead(article.origin, article.link);
              _openArticle(article);
            },
          ),
        );
      },
    );
  }

  Widget _buildArticlePlaceholder() {
    return Container(
      width: 55,
      height: 55,
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(4),
      ),
      child: Icon(Icons.article, color: Colors.grey[400]),
    );
  }

  // === 操作 ===

  Future<void> _loadSources(RssProvider provider) async {
    setState(() {
      _loadingSources = true;
      _sourceError = null;
      _retryUrls = [];
    });
    try {
      await provider.loadSources();
    } catch (error, stackTrace) {
      LogHelper.error('[RSS] 加载源列表失败', error: error, stackTrace: stackTrace);
      if (mounted) setState(() => _sourceError = '加载RSS源失败，请重试');
    } finally {
      if (mounted) setState(() => _loadingSources = false);
    }
  }

  Future<void> _refreshMoonSources(
    RssProvider provider,
    List<String> urls,
  ) async {
    if (_sourceOperation || urls.isEmpty) return;
    setState(() {
      _sourceOperation = true;
      _sourceActivity = '正在刷新RSS源...';
      _sourceError = null;
      _sourceNotice = null;
      _retryUrls = [];
    });
    var count = 0;
    final failed = <String>[];
    try {
      // The provider's refresh-all intentionally continues after failures.
      // Keep that behavior while retaining every failed URL for truthful retry.
      for (final url in urls) {
        if (!mounted) return;
        try {
          count += await provider.refreshArticles(url);
        } catch (error) {
          failed.add(url);
          LogHelper.warning('[RSS] 刷新失败', error: error);
        }
      }
      if (mounted) {
        setState(() {
          _retryUrls = failed;
          _sourceError = failed.isEmpty
              ? null
              : failed.length == urls.length
              ? '刷新失败，请稍后重试'
              : '部分RSS源刷新失败，请稍后重试';
          _sourceNotice = failed.isEmpty ? '刷新完成，$count 篇文章' : null;
        });
      }
    } finally {
      if (mounted) setState(() => _sourceOperation = false);
    }
  }

  void _reportDialogBounds(Rect bounds) {
    if (mounted && _dialogBounds != bounds) {
      setState(() => _dialogBounds = bounds);
    }
  }

  Future<T?> _showMoonDialog<T>(WidgetBuilder builder) async {
    try {
      return await showDialog<T>(
        context: context,
        barrierColor: Colors.transparent,
        animationStyle: AnimationStyle.noAnimation,
        builder: builder,
      );
    } finally {
      if (mounted) setState(() => _dialogBounds = null);
    }
  }

  Future<void> _showMoonAddDialog(RssProvider provider) async {
    final input = await _showMoonDialog<MoonRssSourceInput>(
      (context) => MoonRssAddDialog(
        existingUrls: provider.sources
            .map((source) => source.sourceUrl)
            .toSet(),
        onBoundsChanged: _reportDialogBounds,
      ),
    );
    if (input == null || !mounted) return;
    setState(() {
      _sourceOperation = true;
      _sourceActivity = '正在添加RSS源...';
      _sourceError = null;
      _sourceNotice = null;
      _retryUrls = [];
    });
    try {
      await provider.addSource(
        input.url,
        name: input.name.isEmpty ? null : input.name,
      );
      if (!mounted) return;
      setState(() {
        _sourceNotice = '添加成功';
        _sourceActivity = '正在刷新RSS源...';
      });
      try {
        // Same automatic first fetch as the existing RSS add operation.
        await provider.refreshArticles(input.url);
      } catch (error) {
        LogHelper.warning('[RSS] 新源首次刷新失败', error: error);
        if (mounted) {
          setState(() {
            _sourceError = 'RSS源已添加，刷新失败，请稍后重试';
            _retryUrls = [input.url];
          });
        }
      }
    } catch (error) {
      LogHelper.warning('[RSS] 添加源失败', error: error);
      if (mounted) setState(() => _sourceError = '添加RSS源失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _sourceOperation = false);
    }
  }

  Future<void> _confirmMoonDelete(
    RssProvider provider,
    RssSource source,
  ) async {
    final confirmed = await _showMoonDialog<bool>(
      (context) => MoonRssDeleteDialog(
        source: source,
        onBoundsChanged: _reportDialogBounds,
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _sourceOperation = true;
      _sourceActivity = '正在删除RSS源...';
      _sourceError = null;
      _sourceNotice = null;
      _retryUrls = [];
    });
    try {
      await provider.deleteSource(source.sourceUrl);
      if (mounted) setState(() => _sourceNotice = '删除成功');
    } catch (error) {
      LogHelper.warning('[RSS] 删除源失败', error: error);
      if (mounted) setState(() => _sourceError = '删除RSS源失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _sourceOperation = false);
    }
  }

  String _getSourceName(RssProvider provider) {
    final url = provider.currentSourceUrl;
    if (url == null) return '';
    final source = provider.sources
        .where((s) => s.sourceUrl == url)
        .firstOrNull;
    return source?.sourceName ?? url;
  }

  void _showAddDialog(RssProvider provider) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('添加 RSS 源'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: '输入 RSS Feed URL',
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
                await provider.addSource(url);
                // 添加后自动刷新文章
                await provider.refreshArticles(url);
                if (mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('RSS 源已添加')));
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text('添加失败: $e')));
                }
              }
            },
            child: const Text('添加'),
          ),
        ],
      ),
    );
  }

  Future<void> _refreshSource(RssProvider provider, String url) async {
    try {
      final count = await provider.refreshArticles(url);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('刷新完成，$count 篇文章')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('刷新失败: $e')));
      }
    }
  }

  Future<void> _refreshAll(RssProvider provider) async {
    final count = await provider.refreshAllEnabled();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('全部刷新完成，$count 篇文章')));
    }
  }

  Future<void> _handleArticleListAction(
    RssProvider provider,
    String action,
  ) async {
    switch (action) {
      case 'clear_current_read':
        final sourceUrl = provider.currentSourceUrl;
        if (sourceUrl == null) return;
        final ok = await _confirmAction(
          title: '清空本源已读记录',
          message: '只会清除当前 RSS 源的已读状态，文章内容和源不会删除。',
          actionLabel: '清空',
        );
        if (!ok) return;
        await provider.clearReadRecordsByOrigin(sourceUrl);
        _showSnackBar('本源已读记录已清空');
        break;
      case 'clear_all_read':
        final ok = await _confirmAction(
          title: '清空全部已读记录',
          message: '只会清除所有 RSS 文章的已读状态，文章内容和源不会删除。',
          actionLabel: '全部清空',
        );
        if (!ok) return;
        await provider.clearAllReadRecords();
        _showSnackBar('全部已读记录已清空');
        break;
    }
  }

  Future<void> _handleArticleAction(
    RssProvider provider,
    RssArticle article,
    String action,
  ) async {
    switch (action) {
      case 'mark_read':
        await provider.markAsRead(article.origin, article.link);
        _showSnackBar('已标记为已读');
        break;
      case 'mark_unread':
        await provider.markAsUnread(article.origin, article.link);
        _showSnackBar('已标记为未读');
        break;
    }
  }

  Future<bool> _confirmAction({
    required String title,
    required String message,
    required String actionLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _confirmDelete(RssProvider provider, RssSource source) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除 RSS 源'),
        content: Text(
          '确定删除 "${TextSanitizer.displayText(source.sourceName)}"？\n已下载的文章也会被删除。',
        ),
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
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<bool> _openArticle(RssArticle article) {
    // 使用外部浏览器打开文章链接
    final url = Uri.parse(article.link);
    return launchUrl(url);
  }
}
