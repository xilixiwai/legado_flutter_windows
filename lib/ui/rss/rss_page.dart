import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/rss_provider.dart';
import '../../data/entities/rss_source.dart';
import '../../data/entities/rss_article.dart';
import '../../utils/text_sanitizer.dart';

class RssPage extends StatefulWidget {
  const RssPage({super.key});

  @override
  State<RssPage> createState() => _RssPageState();
}

class _RssPageState extends State<RssPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<RssProvider>().loadSources();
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
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              const Icon(Icons.rss_feed, size: 20),
              const SizedBox(width: 8),
              const Text(
                'RSS 订阅',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              IconButton(
                icon: provider.isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh, size: 20),
                tooltip: '刷新全部',
                onPressed: provider.isLoading
                    ? null
                    : () => _refreshAll(provider),
              ),
              IconButton(
                icon: const Icon(Icons.add, size: 20),
                tooltip: '添加 RSS 源',
                onPressed: () => _showAddDialog(provider),
              ),
            ],
          ),
        ),
        Expanded(
          child: provider.sources.isEmpty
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
    return Column(
      children: [
        AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: '返回',
            onPressed: () {
              provider.loadSources(); // 返回时刷新源列表
              setState(() {}); // 触发 rebuild 回到源列表
            },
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
          ],
        ),
        Expanded(
          child: provider.isLoadingArticles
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
                        onPressed: () => _refreshSource(
                          provider,
                          provider.currentSourceUrl!,
                        ),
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
        ),
      ],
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
                      errorWidget: (_, __, ___) => _buildArticlePlaceholder(),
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

  void _openArticle(RssArticle article) {
    // 使用外部浏览器打开文章链接
    final url = Uri.parse(article.link);
    launchUrl(url);
  }
}
