import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:webview_windows/webview_windows.dart';
import '../../providers/subscription_provider.dart';
import '../../data/database/app_database.dart';
import '../../data/dao/subscription_source_dao.dart';
import '../../utils/logger.dart';

/// 订阅源内容展示模式
enum SourceMode {
  articles,  // RSS/文章模式（有解析规则）
  webView,   // 网页浏览模式（只有 URL）
}

class ArticleListPage extends StatefulWidget {
  final String sourceUrl;
  final String sourceName;

  const ArticleListPage({
    super.key,
    required this.sourceUrl,
    required this.sourceName,
  });

  @override
  State<ArticleListPage> createState() => _ArticleListPageState();
}

class _ArticleListPageState extends State<ArticleListPage> {
  SourceMode _mode = SourceMode.articles;
  SubscriptionSource? _source;

  // WebView 相关
  final WebviewController _webController = WebviewController();
  StreamSubscription<String>? _urlSubscription;
  bool _isWebInitialized = false;
  bool _hasWebError = false;
  String _webErrorMessage = '';
  String _currentUrl = '';
  bool _isLoadingPage = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkSourceMode();
    });
  }

  /// 检查订阅源模式
  Future<void> _checkSourceMode() async {
    final provider = context.read<SubscriptionProvider>();

    // 从 Provider 获取订阅源信息
    try {
      final db = context.read<AppDatabase>();
      final dao = SubscriptionSourceDao(db);
      _source = await dao.getSourceByUrl(widget.sourceUrl);
    } catch (e) {
      LogHelper.error('[订阅源] 获取源信息失败', error: e);
    }

    if (_source == null) {
      // 源不存在，尝试加载文章
      setState(() => _mode = SourceMode.articles);
      provider.loadArticles(widget.sourceUrl);
      return;
    }

    // 判断是否有解析规则
    final hasRules = _source!.articleListRule != null &&
                     _source!.articleListRule!.isNotEmpty;

    if (hasRules) {
      // 模式一：RSS/文章阅读模式
      setState(() => _mode = SourceMode.articles);
      provider.loadArticles(widget.sourceUrl);
    } else {
      // 模式二：网页浏览模式
      setState(() => _mode = SourceMode.webView);
      _initWebView();
    }
  }

  /// 初始化 WebView
  Future<void> _initWebView() async {
    try {
      await _webController.initialize();
      _urlSubscription = _webController.url.listen((url) {
        if (mounted) setState(() => _currentUrl = url);
      });

      await _webController.loadUrl(widget.sourceUrl);
      if (mounted) {
        setState(() {
          _isWebInitialized = true;
          _isLoadingPage = false;
        });
      }
    } catch (e) {
      LogHelper.error('[订阅源] WebView 初始化失败', error: e);
      if (mounted) {
        setState(() {
          _hasWebError = true;
          _webErrorMessage = 'WebView 初始化失败: $e';
          _isLoadingPage = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _urlSubscription?.cancel();
    _webController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _buildAppBar(),
      body: _mode == SourceMode.articles ? _buildArticleView() : _buildWebView(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    if (_mode == SourceMode.webView) {
      return AppBar(
        title: Text(widget.sourceName),
        actions: [
          // 刷新按钮
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '刷新',
            onPressed: () {
              if (_isWebInitialized) {
                _webController.reload();
              }
            },
          ),
          // 在浏览器中打开
          IconButton(
            icon: const Icon(Icons.open_in_browser),
            tooltip: '在浏览器中打开',
            onPressed: () {
              // TODO: 使用 url_launcher 打开
            },
          ),
        ],
      );
    }

    // 文章模式的 AppBar
    return AppBar(
      title: Text(widget.sourceName),
      actions: [
        Consumer<SubscriptionProvider>(
          builder: (context, provider, child) {
            return IconButton(
              icon: provider.isRefreshing
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh),
              tooltip: '刷新',
              onPressed: provider.isRefreshing ? null : () => provider.refreshSource(widget.sourceUrl),
            );
          },
        ),
      ],
    );
  }

  // ========== 文章模式 ==========

  Widget _buildArticleView() {
    return Consumer<SubscriptionProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading && provider.articles.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (provider.errorMessage != null && provider.articles.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 64, color: Colors.red),
                const SizedBox(height: 16),
                Text(provider.errorMessage!),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => provider.loadArticles(widget.sourceUrl),
                  child: const Text('重试'),
                ),
              ],
            ),
          );
        }

        if (provider.articles.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.article_outlined, size: 80, color: Colors.grey[300]),
                const SizedBox(height: 16),
                const Text('暂无文章', style: TextStyle(fontSize: 18, color: Colors.grey)),
                const SizedBox(height: 8),
                const Text('点击右上角刷新按钮获取内容', style: TextStyle(color: Colors.grey)),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () => provider.refreshSource(widget.sourceUrl),
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 16),
            itemCount: provider.articles.length,
            itemBuilder: (context, index) {
              final article = provider.articles[index];
              return _buildArticleCard(article, provider);
            },
          ),
        );
      },
    );
  }

  Widget _buildArticleCard(SubscriptionArticle article, SubscriptionProvider provider) {
    final isRead = article.isRead;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: InkWell(
        onTap: () => _openArticle(article, provider),
        onLongPress: () => _showArticleActions(article, provider),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 未读标记
              if (!isRead)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 6, right: 8),
                  decoration: const BoxDecoration(
                    color: Colors.blue,
                    shape: BoxShape.circle,
                  ),
                ),
              // 内容
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      article.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                        color: isRead ? Colors.grey[600] : null,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (article.description != null && article.description!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          article.description!,
                          style: TextStyle(fontSize: 13, color: Colors.grey[500]),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          if (article.publishTime > 0)
                            Text(
                              _formatTime(article.publishTime),
                              style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                            ),
                          const Spacer(),
                          if (article.isStarred)
                            Icon(Icons.star, size: 16, color: Colors.amber[600]),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openArticle(SubscriptionArticle article, SubscriptionProvider provider) {
    // 标记已读
    if (!article.isRead) {
      provider.markAsRead(article.sourceUrl, article.articleUrl, true);
    }

    // 显示文章内容
    _showArticleContent(article);
  }

  void _showArticleContent(SubscriptionArticle article) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.3,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollController) => Column(
          children: [
            // 标题栏
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      article.title,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            // 内容
            Expanded(
              child: SingleChildScrollView(
                controller: scrollController,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (article.description != null && article.description!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          article.description!,
                          style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                        ),
                      ),
                    if (article.content != null && article.content!.isNotEmpty)
                      SelectableText(
                        article.content!,
                        style: const TextStyle(fontSize: 15, height: 1.6),
                      )
                    else
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            '暂无详细内容',
                            style: TextStyle(color: Colors.grey[400]),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showArticleActions(SubscriptionArticle article, SubscriptionProvider provider) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(article.isRead ? Icons.visibility_off : Icons.visibility),
              title: Text(article.isRead ? '标记未读' : '标记已读'),
              onTap: () {
                Navigator.pop(ctx);
                provider.markAsRead(article.sourceUrl, article.articleUrl, !article.isRead);
              },
            ),
            ListTile(
              leading: Icon(article.isStarred ? Icons.star_border : Icons.star),
              title: Text(article.isStarred ? '取消收藏' : '收藏'),
              onTap: () {
                Navigator.pop(ctx);
                provider.toggleStar(article.sourceUrl, article.articleUrl, !article.isStarred);
              },
            ),
          ],
        ),
      ),
    );
  }

  // ========== WebView 模式 ==========

  Widget _buildWebView() {
    if (_hasWebError) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(_webErrorMessage),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _hasWebError = false;
                  _isLoadingPage = true;
                });
                _initWebView();
              },
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }

    if (_isLoadingPage) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('加载中...'),
          ],
        ),
      );
    }

    return Column(
      children: [
        // URL 栏
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
          ),
          child: Row(
            children: [
              Icon(Icons.link, size: 16, color: Colors.grey[600]),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _currentUrl.isNotEmpty ? _currentUrl : widget.sourceUrl,
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        // WebView
        Expanded(
          child: Stack(
            children: [
              Webview(_webController),
              // 加载指示器
              if (_isLoadingPage)
                const Center(child: CircularProgressIndicator()),
            ],
          ),
        ),
      ],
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
