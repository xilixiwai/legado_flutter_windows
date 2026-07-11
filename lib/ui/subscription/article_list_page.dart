import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_windows/webview_windows.dart';
import '../../providers/book_source_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../data/database/app_database.dart';
import '../../data/dao/subscription_source_dao.dart';
import '../../data/dao/cache_dao.dart';
import '../../data/dao/cookie_dao.dart';
import '../../model/subscription/subscription_login_support.dart';
import '../../model/subscription/subscription_parser.dart';
import '../../model/subscription/subscription_article_layout.dart';
import '../../model/subscription/subscription_content_document.dart';
import '../../model/subscription/subscription_webview_rules.dart';
import '../widgets/source_decoded_image.dart';
import '../../utils/logger.dart';
import '../../utils/source_cookie_store.dart';
import '../../utils/source_header_resolver.dart';
import '../../utils/source_import_link_resolver.dart';
import '../../utils/source_request_headers.dart';
import '../source/book_source_login_page.dart';

/// 订阅源内容展示模式
enum SourceMode {
  articles, // RSS/文章模式（有解析规则）
  webView, // 网页浏览模式（只有 URL）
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

  // sortUrl 多源支持
  List<SourceEntry> _entries = [];
  int _currentIndex = 0;
  SourceEntry get _currentEntry => _entries.isNotEmpty
      ? _entries[_currentIndex]
      : SourceEntry(name: widget.sourceName, url: widget.sourceUrl);

  // WebView 相关（使用延迟初始化，避免 Stream 重复监听）
  WebviewController? _webController;
  StreamSubscription<String>? _urlSubscription;
  StreamSubscription<dynamic>? _webMessageSubscription;
  StreamSubscription<HistoryChanged>? _webHistorySubscription;
  StreamSubscription<LoadingState>? _webLoadingSubscription;
  bool _isWebInitialized = false;
  bool _hasWebError = false;
  String _webErrorMessage = '';
  String _currentUrl = '';
  bool _isLoadingPage = true;
  bool _canWebGoBack = false;
  bool _canWebGoForward = false;
  String? _lastHandledBookSourceImportLink;
  bool _isImportingBookSource = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initSource();
    });
  }

  /// 初始化订阅源
  Future<void> _initSource() async {
    // 从数据库获取订阅源信息
    try {
      final db = context.read<AppDatabase>();
      final dao = SubscriptionSourceDao(db);
      _source = await dao.getSourceByUrl(widget.sourceUrl);
    } catch (e) {
      LogHelper.error('[订阅源] 获取源信息失败', error: e);
    }

    // 解析 sortUrl 生成地址列表
    if (_source?.sortUrl != null && _source!.sortUrl!.isNotEmpty) {
      _entries = SubscriptionParser.parseSortUrl(_source!.sortUrl);
    }

    // 如果没有 sortUrl，使用 sourceUrl 作为唯一地址
    if (_entries.isEmpty) {
      final urlConfig = SubscriptionParser.parseUrlWithConfig(widget.sourceUrl);
      _entries = [
        SourceEntry(
          name: widget.sourceName,
          url: urlConfig.url,
          config: urlConfig.config,
        ),
      ];
    }

    // 加载第一个地址的内容
    _loadContent(0);
  }

  /// 加载指定索引的内容
  Future<void> _loadContent(int index) async {
    if (index < 0 || index >= _entries.length) return;

    // 切换地址时释放旧的 WebView
    _disposeWebView();

    setState(() {
      _currentIndex = index;
      _hasWebError = false;
      _isLoadingPage = true;
    });

    final entry = _entries[index];

    // 判断是否使用 WebView 模式
    final useWebView =
        entry.useWebView ||
        (_source?.enableJs ?? false) ||
        (_source?.articleListRule?.isEmpty ?? true);

    LogHelper.info(
      '[订阅源] 加载地址: ${entry.name}, url=${entry.url}, webView=$useWebView',
    );

    if (useWebView) {
      setState(() => _mode = SourceMode.webView);
      _initWebView(entry.url);
    } else {
      setState(() => _mode = SourceMode.articles);
      final provider = context.read<SubscriptionProvider>();
      provider.loadArticles(entry.url, sourceRuleUrl: widget.sourceUrl);
    }
  }

  /// 初始化 WebView
  Future<void> _initWebView(String url) async {
    try {
      // 如果 WebView 未初始化，创建新实例
      if (_webController == null) {
        _webController = WebviewController();
        await _webController!.initialize();
        await _configureSubscriptionWebView(url);

        // 设置弹窗策略：在同一窗口中打开（避免新窗口）
        await _webController!.setPopupWindowPolicy(
          WebviewPopupWindowPolicy.sameWindow,
        );

        // 监听 URL 变化
        await _installBookSourceImportBridge();
        await _installSubscriptionNavigationBridge();

        _urlSubscription = _webController!.url.listen(_handleWebViewUrlChanged);
        _webLoadingSubscription = _webController!.loadingState.listen(
          _handleWebViewLoadingState,
          onError: (Object error) {
            LogHelper.warning('[订阅源] WebView 加载状态监听失败', error: error);
          },
        );
        _webMessageSubscription = _webController!.webMessage.listen(
          _handleWebViewMessage,
          onError: (Object error) {
            LogHelper.warning('[订阅源] WebView 消息解析失败', error: error);
          },
        );
        _webHistorySubscription = _webController!.historyChanged.listen((
          history,
        ) {
          if (!mounted) return;
          setState(() {
            _canWebGoBack = history.canGoBack;
            _canWebGoForward = history.canGoForward;
          });
        });

        _isWebInitialized = true;
      }

      // 加载 URL
      await _webController!.loadUrl(url);
      if (mounted) {
        setState(() {
          _isLoadingPage = false;
          _hasWebError = false;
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

  Future<void> _configureSubscriptionWebView(String url) async {
    final headers = SourceHeaderResolver.parse(_source?.header, baseUrl: url);
    SourceRequestHeaders.applyDefaults(headers);
    final userAgent = headers.entries
        .firstWhere(
          (entry) => entry.key.toLowerCase() == 'user-agent',
          orElse: () => const MapEntry(
            'User-Agent',
            SourceRequestHeaders.defaultUserAgent,
          ),
        )
        .value
        .toString();
    try {
      await _webController?.setUserAgent(userAgent);
    } catch (e) {
      LogHelper.debug('[订阅源] WebView 设置 User-Agent 失败: $e');
    }
  }

  void _handleWebViewLoadingState(LoadingState state) {
    if (!mounted) return;
    setState(() => _isLoadingPage = state == LoadingState.loading);
    if (state == LoadingState.navigationCompleted) {
      unawaited(_runInjectJs());
      unawaited(_syncWebViewCookies());
    }
  }

  Future<void> _syncWebViewCookies() async {
    if (_source?.enabledCookieJar != true || _webController == null) return;
    final urls = <String>{
      if (_currentUrl.isNotEmpty) _currentUrl,
      _currentEntry.url,
      if ((_source?.loginUrl ?? '').trim().isNotEmpty)
        SubscriptionParser.parseUrlWithConfig(_source!.loginUrl!).url,
    };
    for (final url in urls) {
      final host = Uri.tryParse(url)?.host;
      if (host == null || host.isEmpty) continue;
      try {
        final cookie = await _webController!.getCookies(url);
        if (cookie.trim().isEmpty) continue;
        SourceCookieStore.save(host, cookie);
        LogHelper.debug('[订阅源] 已同步 WebView Cookie: $host');
      } catch (e) {
        LogHelper.debug('[订阅源] 同步 WebView Cookie 失败: $e');
      }
    }
  }

  Future<void> _runInjectJs() async {
    final script = _source?.injectJs?.trim() ?? '';
    if (script.isEmpty || _webController == null) return;
    try {
      await _webController!.executeScript(script);
    } catch (e, stackTrace) {
      LogHelper.warning(
        '[订阅源] 注入 JS 执行失败: ${_currentUrl.isEmpty ? _currentEntry.url : _currentUrl}',
        error: e,
        stackTrace: stackTrace,
      );
    }
  }

  /// 安装源仓库网页中的书源导入按钮桥接
  Future<void> _installBookSourceImportBridge() async {
    const script = r'''
(() => {
  if (window.__legadoBookSourceImportBridge) return;
  window.__legadoBookSourceImportBridge = true;

  const importPattern = /(?:yuedu|legado):\/\/booksource\/importonline\?[^\s"'<>]+/i;

  const extractImportLink = (value) => {
    if (typeof value !== 'string' || !value) return '';
    const direct = value.match(importPattern);
    if (direct) return direct[0];

    let decoded = value;
    for (let i = 0; i < 2; i++) {
      try {
        const next = decodeURIComponent(decoded);
        if (next === decoded) break;
        decoded = next;
        const match = decoded.match(importPattern);
        if (match) return match[0];
      } catch (_) {
        break;
      }
    }
    return '';
  };

  const isImportLink = (url) => {
    return !!extractImportLink(url);
  };

  const sendImportLink = (url) => {
    const link = extractImportLink(url);
    if (!link) return false;
    try {
      window.chrome.webview.postMessage(JSON.stringify({
        type: 'bookSourceImport',
        url: link
      }));
      return true;
    } catch (_) {
      return false;
    }
  };

  const intercept = (url, event) => {
    if (!isImportLink(url)) return false;
    if (event) {
      event.preventDefault();
      event.stopPropagation();
    }
    return sendImportLink(url);
  };

  document.addEventListener('click', (event) => {
    const target = event.target;
    const element = target && target.closest
      ? target.closest('a[href], button, [role="button"], [data-url], [data-href], [onclick]')
      : null;
    if (!element) return;

    const candidates = [
      element.href,
      element.action,
      element.getAttribute && element.getAttribute('href'),
      element.getAttribute && element.getAttribute('action'),
      element.getAttribute && element.getAttribute('data-url'),
      element.getAttribute && element.getAttribute('data-href'),
      element.getAttribute && element.getAttribute('onclick')
    ];

    for (const candidate of candidates) {
      if (intercept(candidate, event)) return;
    }
  }, true);

  document.addEventListener('submit', (event) => {
    const form = event.target;
    const action = form && (form.action || (form.getAttribute && form.getAttribute('action')));
    intercept(action, event);
  }, true);

  const originalOpen = window.open;
  window.open = function(url) {
    if (sendImportLink(url)) {
      return null;
    }
    return originalOpen.apply(window, arguments);
  };

  const patchLocationMethod = (name) => {
    try {
      const original = window.location[name].bind(window.location);
      window.location[name] = function(url) {
        if (sendImportLink(url)) return;
        return original.apply(window.location, arguments);
      };
    } catch (_) {}
  };
  patchLocationMethod('assign');
  patchLocationMethod('replace');

  const scanImportLinks = () => {
    const nodes = document.querySelectorAll('a[href], form[action], button, [role="button"], [data-url], [data-href], [onclick]');
    nodes.forEach((node) => {
      if (node.__legadoImportBound) return;
      const values = [
        node.href,
        node.action,
        node.getAttribute && node.getAttribute('href'),
        node.getAttribute && node.getAttribute('action'),
        node.getAttribute && node.getAttribute('data-url'),
        node.getAttribute && node.getAttribute('data-href'),
        node.getAttribute && node.getAttribute('onclick')
      ];
      if (!values.some(isImportLink)) return;
      node.__legadoImportBound = true;
      node.addEventListener('click', (event) => {
        for (const value of values) {
          if (intercept(value, event)) return;
        }
      }, true);
    });
  };

  scanImportLinks();
  try {
    new MutationObserver(scanImportLinks).observe(document.documentElement, {
      childList: true,
      subtree: true,
      attributes: true,
      attributeFilter: ['href', 'action', 'data-url', 'data-href', 'onclick']
    });
  } catch (_) {}
})();
''';

    await _webController?.addScriptToExecuteOnDocumentCreated(script);
  }

  Future<void> _installSubscriptionNavigationBridge() async {
    const script = r'''
(() => {
  if (window.__legadoSubscriptionNavigationBridge) return;
  window.__legadoSubscriptionNavigationBridge = true;

  const isImportLink = (url) => /(?:yuedu|legado):\/\/booksource\/importonline\?/i.test(url || '');
  const send = (url) => {
    if (!url || isImportLink(url)) return false;
    try {
      window.chrome.webview.postMessage(JSON.stringify({
        type: 'subscriptionNavigation',
        url: new URL(url, location.href).href
      }));
      return true;
    } catch (_) {
      return false;
    }
  };

  document.addEventListener('click', (event) => {
    if (event.defaultPrevented || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    const anchor = event.target && event.target.closest ? event.target.closest('a[href]') : null;
    if (!anchor || anchor.target === '_blank' || anchor.hasAttribute('download')) return;
    if (send(anchor.href)) event.preventDefault();
  }, true);

  const originalOpen = window.open;
  window.open = function(url) {
    if (send(url)) return null;
    return originalOpen.apply(window, arguments);
  };
})();
''';

    await _webController?.addScriptToExecuteOnDocumentCreated(script);
  }

  /// 处理 WebView URL 变化
  void _handleWebViewUrlChanged(String url) {
    if (SourceImportLinkResolver.isBookSourceImportLink(url)) {
      unawaited(_importBookSourceFromProtocol(url));
      return;
    }

    if (mounted) setState(() => _currentUrl = url);
  }

  void _handleWebViewMessage(dynamic message) {
    Map<String, dynamic>? data;
    if (message is Map) {
      data = Map<String, dynamic>.from(message);
    } else if (message is String) {
      try {
        final decoded = jsonDecode(message);
        if (decoded is Map) {
          data = Map<String, dynamic>.from(decoded);
        }
      } catch (e) {
        LogHelper.warning('[订阅源] WebView 消息 JSON 解析失败', error: e);
      }
    }

    if (data == null) return;

    if (data['type'] == 'subscriptionNavigation') {
      final url = data['url']?.toString();
      if (url != null) unawaited(_handleSubscriptionNavigation(url));
      return;
    }

    if (data['type'] != 'bookSourceImport') return;

    final url = data['url']?.toString();
    if (url == null || !SourceImportLinkResolver.isBookSourceImportLink(url)) {
      return;
    }

    unawaited(_importBookSourceFromProtocol(url));
  }

  Future<void> _handleSubscriptionNavigation(String url) async {
    final normalizedUrl = url.trim();
    if (normalizedUrl.isEmpty) return;
    if (SourceImportLinkResolver.isBookSourceImportLink(normalizedUrl)) {
      await _importBookSourceFromProtocol(normalizedUrl);
      return;
    }

    final source = _source;
    final result = source == null
        ? const SubscriptionUrlInterceptionResult(intercepted: false)
        : SubscriptionWebViewRules.evaluateUrlInterceptor(
            source: source,
            url: normalizedUrl,
          );
    if (result.startBrowserRequests.isNotEmpty) {
      final request = result.startBrowserRequests.first;
      LogHelper.info('[订阅源] URL 拦截 JS 请求打开: ${request.url}');
      await _openSubscriptionWebUrl(request.url);
      return;
    }
    if (result.intercepted) {
      LogHelper.info('[订阅源] URL 跳转已被 JS 拦截: $normalizedUrl');
      return;
    }
    await _openSubscriptionWebUrl(normalizedUrl);
  }

  Future<void> _openSubscriptionWebUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      LogHelper.warning('[订阅源] 忽略无效跳转 URL: $url');
      return;
    }
    if (uri.scheme == 'http' || uri.scheme == 'https') {
      await _webController?.loadUrl(url);
      return;
    }
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e, stackTrace) {
      LogHelper.warning(
        '[订阅源] 打开外部 URL 失败: $url',
        error: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _importBookSourceFromProtocol(String link) async {
    if (_isImportingBookSource || _lastHandledBookSourceImportLink == link) {
      return;
    }

    _isImportingBookSource = true;
    _lastHandledBookSourceImportLink = link;

    final provider = context.read<BookSourceProvider>();
    final messenger = ScaffoldMessenger.of(context);

    try {
      await _webController?.stop();
      final count = await provider.importFromOnlineLink(link);
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('成功导入 $count 个书源')));
    } catch (e) {
      LogHelper.error('[订阅源] 阅读协议书源导入失败', error: e);
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('导入书源失败: $e')));
    } finally {
      _isImportingBookSource = false;
    }

    try {
      await _webController?.goBack();
    } catch (_) {
      // Some protocol navigations do not enter WebView history.
    }
  }

  /// 释放 WebView 资源
  void _disposeWebView() {
    _urlSubscription?.cancel();
    _urlSubscription = null;
    _webMessageSubscription?.cancel();
    _webMessageSubscription = null;
    _webHistorySubscription?.cancel();
    _webHistorySubscription = null;
    _webLoadingSubscription?.cancel();
    _webLoadingSubscription = null;
    _canWebGoBack = false;
    _canWebGoForward = false;

    if (_webController != null) {
      _webController!.dispose();
      _webController = null;
    }

    _isWebInitialized = false;
  }

  @override
  void dispose() {
    _disposeWebView();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _buildAppBar(),
      body: Column(
        children: [
          // 地址切换标签
          if (_entries.length > 1) _buildSourceTabs(),
          // 内容区域
          Expanded(
            child: _mode == SourceMode.articles
                ? _buildArticleView()
                : _buildWebView(),
          ),
        ],
      ),
    );
  }

  /// 切换加载模式
  void _toggleMode() {
    // 切换模式时释放旧的 WebView
    _disposeWebView();

    setState(() {
      if (_mode == SourceMode.webView) {
        _mode = SourceMode.articles;
        final provider = context.read<SubscriptionProvider>();
        provider.loadArticles(
          _currentEntry.url,
          sourceRuleUrl: widget.sourceUrl,
        );
      } else {
        _mode = SourceMode.webView;
        _isLoadingPage = true;
      }
    });

    // 如果切换到 WebView 模式，初始化 WebView
    if (_mode == SourceMode.webView) {
      _initWebView(_currentEntry.url);
    }
  }

  /// 构建地址切换标签
  Widget _buildSourceTabs() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[100],
        border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
      ),
      child: Row(
        children: _entries.asMap().entries.map((entry) {
          final index = entry.key;
          final source = entry.value;
          final isSelected = _currentIndex == index;

          return Expanded(
            child: GestureDetector(
              onTap: () => _loadContent(index),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.blue : Colors.transparent,
                  border: Border(
                    bottom: BorderSide(
                      color: isSelected ? Colors.blue : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (source.useWebView)
                      Icon(
                        Icons.language,
                        size: 14,
                        color: isSelected ? Colors.white : Colors.grey,
                      ),
                    if (source.useWebView) const SizedBox(width: 4),
                    Text(
                      source.name,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.grey[700],
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: Text(widget.sourceName),
      actions: [
        if ((_source?.loginUrl ?? '').trim().isNotEmpty ||
            (_source?.loginUi ?? '').trim().isNotEmpty)
          IconButton(
            icon: const Icon(Icons.login),
            tooltip: '登录',
            onPressed: _openLogin,
          ),
        if (_mode == SourceMode.webView) ...[
          IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: '后退',
            onPressed: _canWebGoBack
                ? () {
                    unawaited(_webController?.goBack());
                  }
                : null,
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward),
            tooltip: '前进',
            onPressed: _canWebGoForward
                ? () {
                    unawaited(_webController?.goForward());
                  }
                : null,
          ),
        ],
        // 模式切换按钮
        IconButton(
          icon: Icon(
            _mode == SourceMode.webView ? Icons.article : Icons.language,
          ),
          tooltip: _mode == SourceMode.webView ? '切换到解析模式' : '切换到 WebView',
          onPressed: () => _toggleMode(),
        ),
        // 刷新按钮
        IconButton(
          icon: _mode == SourceMode.webView && _isLoadingPage
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh),
          tooltip: '刷新',
          onPressed: () {
            if (_mode == SourceMode.webView && _isWebInitialized) {
              _webController?.reload();
            } else if (_mode == SourceMode.articles) {
              final provider = context.read<SubscriptionProvider>();
              provider.refreshSource(
                widget.sourceUrl,
                requestUrl: _currentEntry.url,
                articleSourceUrl: _currentEntry.url,
              );
            }
          },
        ),
        // 在浏览器中打开
        IconButton(
          icon: const Icon(Icons.open_in_browser),
          tooltip: '在浏览器中打开',
          onPressed: () => _openInBrowser(),
        ),
      ],
    );
  }

  Future<void> _openLogin() async {
    final source = _source;
    if (source == null) return;
    final database = context.read<AppDatabase>();
    final completed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BookSourceLoginPage(
          source: source.toLoginBookSource(),
          cacheDao: CacheDao(database),
          cookieDao: CookieDao(database),
        ),
      ),
    );
    if (completed != true || !mounted || _mode != SourceMode.articles) return;
    await context.read<SubscriptionProvider>().refreshSource(
      widget.sourceUrl,
      requestUrl: _currentEntry.url,
      articleSourceUrl: _currentEntry.url,
    );
  }

  /// 在系统浏览器中打开
  void _openInBrowser() async {
    final url = _currentUrl.isNotEmpty ? _currentUrl : _currentEntry.url;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('无法打开: $url')));
      }
    }
  }

  // ========== 文章模式 ==========

  Widget _buildArticleView() {
    return Consumer<SubscriptionProvider>(
      builder: (context, provider, child) {
        // 加载中状态
        if (provider.isLoading && provider.articles.isEmpty) {
          return _buildLoadingState();
        }

        // 错误状态
        if (provider.errorMessage != null && provider.articles.isEmpty) {
          return _buildErrorState(provider.errorMessage!, () {
            provider.loadArticles(
              _currentEntry.url,
              sourceRuleUrl: widget.sourceUrl,
            );
          });
        }

        // 空状态
        if (provider.articles.isEmpty) {
          return _buildEmptyState(() {
            provider.refreshSource(
              widget.sourceUrl,
              requestUrl: _currentEntry.url,
              articleSourceUrl: _currentEntry.url,
            );
          });
        }

        return _buildArticleCollection(provider);
      },
    );
  }

  Widget _buildArticleCollection(SubscriptionProvider provider) {
    final layout = subscriptionArticleLayoutFor(_source?.articleStyle ?? 0);
    if (layout == SubscriptionArticleLayout.grid) {
      final showFooter = provider.hasMore || provider.isLoadingMore;
      return RefreshIndicator(
        onRefresh: () => provider.refreshSource(
          widget.sourceUrl,
          requestUrl: _currentEntry.url,
          articleSourceUrl: _currentEntry.url,
        ),
        child: GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 260,
            mainAxisExtent: 286,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: provider.articles.length + (showFooter ? 1 : 0),
          itemBuilder: (context, index) {
            if (index == provider.articles.length) {
              return _buildGridFooter(provider);
            }
            return _buildGridArticleCard(provider.articles[index], provider);
          },
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => provider.refreshSource(
        widget.sourceUrl,
        requestUrl: _currentEntry.url,
        articleSourceUrl: _currentEntry.url,
      ),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: provider.articles.length + 1,
        itemBuilder: (context, index) {
          if (index == provider.articles.length) {
            return _buildListFooter(provider);
          }
          final article = provider.articles[index];
          return layout == SubscriptionArticleLayout.featured
              ? _buildFeaturedArticleCard(article, provider)
              : _buildArticleCard(article, provider);
        },
      ),
    );
  }

  /// 加载中状态
  Widget _buildLoadingState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('加载中...', style: TextStyle(color: Colors.grey, fontSize: 14)),
        ],
      ),
    );
  }

  /// 错误状态
  Widget _buildErrorState(String error, VoidCallback onRetry) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
            const SizedBox(height: 16),
            const Text(
              '加载失败',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              style: const TextStyle(color: Colors.grey, fontSize: 14),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }

  /// 空状态
  Widget _buildEmptyState(VoidCallback onRefresh) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox_outlined, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            const Text(
              '暂无内容',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              '该订阅源暂无文章，请稍后再试',
              style: TextStyle(color: Colors.grey, fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh),
              label: const Text('刷新'),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建列表底部（加载更多/已加载全部）
  Widget _buildListFooter(SubscriptionProvider provider) {
    if (provider.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Column(
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(height: 8),
              Text(
                '加载更多...',
                style: TextStyle(color: Colors.grey, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    if (provider.hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: TextButton.icon(
            onPressed: () => provider.loadMore(
              widget.sourceUrl,
              articleSourceUrl: _currentEntry.url,
            ),
            icon: const Icon(Icons.expand_more, size: 20),
            label: const Text('加载更多'),
            style: TextButton.styleFrom(foregroundColor: Colors.blue),
          ),
        ),
      );
    }

    if (provider.articles.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(width: 40, height: 1, color: Colors.grey[300]),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                '已加载全部内容',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
            Container(width: 40, height: 1, color: Colors.grey[300]),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  /// 构建文章卡片
  Widget _buildArticleCard(
    SubscriptionArticle article,
    SubscriptionProvider provider,
  ) {
    final isRead = article.isRead;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _openArticle(article, provider),
        onLongPress: () => _showArticleActions(article, provider),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (article.imageUrl?.isNotEmpty == true) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SubscriptionDecodedImage(
                        imageUrl: article.imageUrl!,
                        article: article,
                        source: _source,
                        width: 72,
                        height: 72,
                        errorWidget: (_, _) => _buildArticleImagePlaceholder(),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(child: _buildArticleTitle(article, isRead)),
                ],
              ),
              // 描述
              if (article.description != null &&
                  article.description!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 0),
                  child: Text(
                    article.description!,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[500],
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              // 底部信息
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    // 时间
                    if (article.publishTime > 0) ...[
                      Icon(
                        Icons.access_time,
                        size: 14,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _formatTime(article.publishTime),
                        style: TextStyle(fontSize: 12, color: Colors.grey[400]),
                      ),
                    ],
                    const Spacer(),
                    // 箭头图标
                    Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: Colors.grey[300],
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

  Widget _buildFeaturedArticleCard(
    SubscriptionArticle article,
    SubscriptionProvider provider,
  ) {
    final isRead = article.isRead;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openArticle(article, provider),
        onLongPress: () => _showArticleActions(article, provider),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (article.imageUrl?.isNotEmpty == true)
              AspectRatio(
                aspectRatio: 16 / 7,
                child: SubscriptionDecodedImage(
                  imageUrl: article.imageUrl!,
                  article: article,
                  source: _source,
                  errorWidget: (_, _) => _buildFeaturedImagePlaceholder(),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
              child: _buildArticleTitle(article, isRead),
            ),
            if (article.description?.isNotEmpty == true)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: Text(
                  article.description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: _buildArticleTime(article),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGridArticleCard(
    SubscriptionArticle article,
    SubscriptionProvider provider,
  ) {
    final isRead = article.isRead;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openArticle(article, provider),
        onLongPress: () => _showArticleActions(article, provider),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: article.imageUrl?.isNotEmpty == true
                  ? SubscriptionDecodedImage(
                      imageUrl: article.imageUrl!,
                      article: article,
                      source: _source,
                      errorWidget: (_, _) => _buildFeaturedImagePlaceholder(),
                    )
                  : _buildFeaturedImagePlaceholder(),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                child: Text(
                  article.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isRead ? FontWeight.normal : FontWeight.w600,
                    color: isRead ? Colors.grey[600] : null,
                    height: 1.3,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              child: _buildArticleTime(article),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGridFooter(SubscriptionProvider provider) {
    return Center(
      child: provider.isLoadingMore
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : OutlinedButton.icon(
              onPressed: () => provider.loadMore(
                widget.sourceUrl,
                articleSourceUrl: _currentEntry.url,
              ),
              icon: const Icon(Icons.expand_more, size: 18),
              label: const Text('加载更多'),
            ),
    );
  }

  Widget _buildArticleTitle(SubscriptionArticle article, bool isRead) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
        Expanded(
          child: Text(
            article.title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: isRead ? FontWeight.normal : FontWeight.w600,
              color: isRead ? Colors.grey[600] : null,
              height: 1.3,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (article.isStarred)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Icon(Icons.star, size: 18, color: Colors.amber[600]),
          ),
      ],
    );
  }

  Widget _buildArticleImagePlaceholder() {
    return Container(
      width: 72,
      height: 72,
      color: Colors.grey[200],
      alignment: Alignment.center,
      child: Icon(Icons.article_outlined, color: Colors.grey[500]),
    );
  }

  Widget _buildFeaturedImagePlaceholder() {
    return Container(
      color: Colors.grey[200],
      alignment: Alignment.center,
      child: Icon(Icons.article_outlined, color: Colors.grey[500], size: 32),
    );
  }

  Widget _buildArticleTime(SubscriptionArticle article) {
    if (article.publishTime <= 0) return const SizedBox.shrink();
    return Row(
      children: [
        Icon(Icons.access_time, size: 13, color: Colors.grey[400]),
        const SizedBox(width: 4),
        Text(
          _formatTime(article.publishTime),
          style: TextStyle(fontSize: 12, color: Colors.grey[400]),
        ),
      ],
    );
  }

  void _openArticle(
    SubscriptionArticle article,
    SubscriptionProvider provider,
  ) {
    if (!article.isRead) {
      unawaited(
        provider.markAsRead(article.sourceUrl, article.articleUrl, true),
      );
    }
    _showArticleContent(article, provider);
  }

  void _showArticleContent(
    SubscriptionArticle article,
    SubscriptionProvider provider,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _SubscriptionArticleContentPage(
          article: article,
          source: _source,
          contentLoader: () => provider.loadArticleContent(article),
        ),
      ),
    );
  }

  void _showArticleActions(
    SubscriptionArticle article,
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
                leading: Icon(
                  article.isRead ? Icons.visibility_off : Icons.visibility,
                ),
                title: Text(article.isRead ? '标记未读' : '标记已读'),
                onTap: () {
                  Navigator.pop(ctx);
                  provider.markAsRead(
                    article.sourceUrl,
                    article.articleUrl,
                    !article.isRead,
                  );
                },
              ),
            ),
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: Icon(
                  article.isStarred ? Icons.star_border : Icons.star,
                ),
                title: Text(article.isStarred ? '取消收藏' : '收藏'),
                onTap: () {
                  Navigator.pop(ctx);
                  provider.toggleStar(
                    article.sourceUrl,
                    article.articleUrl,
                    !article.isStarred,
                  );
                },
              ),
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
                _disposeWebView();
                setState(() {
                  _hasWebError = false;
                  _isLoadingPage = true;
                });
                _initWebView(_currentEntry.url);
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
                  _currentUrl.isNotEmpty ? _currentUrl : _currentEntry.url,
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
          child: _webController != null
              ? Stack(
                  children: [
                    Webview(_webController!),
                    if (_isLoadingPage)
                      const Center(child: CircularProgressIndicator()),
                  ],
                )
              : const Center(child: CircularProgressIndicator()),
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

class _SubscriptionArticleContentPage extends StatefulWidget {
  final SubscriptionArticle article;
  final SubscriptionSource? source;
  final Future<SubscriptionArticle> Function() contentLoader;

  const _SubscriptionArticleContentPage({
    required this.article,
    required this.source,
    required this.contentLoader,
  });

  @override
  State<_SubscriptionArticleContentPage> createState() =>
      _SubscriptionArticleContentPageState();
}

class _SubscriptionArticleContentPageState
    extends State<_SubscriptionArticleContentPage> {
  late final WebviewController _controller;
  StreamSubscription<LoadingState>? _loadingSubscription;
  late SubscriptionArticle _article;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _article = widget.article;
    _controller = WebviewController();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    try {
      _article = await widget.contentLoader();
      if (!mounted) return;
      await _controller.initialize();
      await _controller.setPopupWindowPolicy(
        WebviewPopupWindowPolicy.sameWindow,
      );
      final headers = SourceHeaderResolver.parse(
        widget.source?.header,
        baseUrl: _article.articleUrl,
      );
      SourceRequestHeaders.applyDefaults(headers);
      final userAgent = headers.entries
          .firstWhere(
            (entry) => entry.key.toLowerCase() == 'user-agent',
            orElse: () => const MapEntry(
              'User-Agent',
              SourceRequestHeaders.defaultUserAgent,
            ),
          )
          .value
          .toString();
      await _controller.setUserAgent(userAgent);
      _loadingSubscription = _controller.loadingState.listen((state) {
        if (mounted) setState(() => _isLoading = state == LoadingState.loading);
      });
      final content = _article.content?.trim();
      if (content == null || content.isEmpty) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }
      final description = _article.description?.trim() ?? '';
      final documentContent = description.isEmpty
          ? content
          : '<p class="subscription-summary">${htmlEscape.convert(description)}</p>$content';
      await _controller.loadStringContent(
        SubscriptionContentDocument.build(
          content: documentContent,
          baseUrl: _article.articleUrl,
          style: widget.source?.style,
          contentWhitelist: widget.source?.contentWhitelist,
          contentBlacklist: widget.source?.contentBlacklist,
        ),
      );
    } catch (e, stackTrace) {
      LogHelper.warning('[订阅源] 加载文章内容失败', error: e, stackTrace: stackTrace);
      if (mounted) setState(() => _errorMessage = e.toString());
    }
  }

  @override
  void dispose() {
    _loadingSubscription?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = _article.content?.trim() ?? '';
    return Scaffold(
      appBar: AppBar(title: Text(_article.title)),
      body: content.isEmpty
          ? Center(
              child: Text('暂无详细内容', style: TextStyle(color: Colors.grey[400])),
            )
          : _errorMessage != null
          ? Center(child: Text('内容加载失败: $_errorMessage'))
          : Stack(
              children: [
                Webview(_controller),
                if (_isLoading)
                  const Center(child: CircularProgressIndicator()),
              ],
            ),
    );
  }
}
