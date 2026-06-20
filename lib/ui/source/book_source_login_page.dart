import 'dart:async';
import 'package:flutter/material.dart';
import 'package:webview_windows/webview_windows.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/dao/cookie_dao.dart';
import '../../data/entities/book_source.dart';
import '../../utils/logger.dart';

class BookSourceLoginPage extends StatefulWidget {
  final BookSource source;
  final CookieDao cookieDao;

  const BookSourceLoginPage({
    super.key,
    required this.source,
    required this.cookieDao,
  });

  @override
  State<BookSourceLoginPage> createState() => _BookSourceLoginPageState();
}

class _BookSourceLoginPageState extends State<BookSourceLoginPage> {
  final WebviewController _controller = WebviewController();
  StreamSubscription<String>? _urlSubscription;
  bool _isInitialized = false;
  bool _hasError = false;
  String _errorMessage = '';
  String _currentUrl = '';
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _initWebView();
    });
  }

  Future<void> _initWebView() async {
    try {
      await _controller.initialize();
      _urlSubscription = _controller.url.listen((url) {
        if (mounted) setState(() => _currentUrl = url);
      });

      final loginUrl = widget.source.loginUrl ?? '';
      if (loginUrl.isEmpty) {
        if (mounted) setState(() {
          _hasError = true;
          _errorMessage = '该书源未配置登录地址';
        });
        return;
      }

      await _controller.loadUrl(loginUrl);
      if (mounted) setState(() => _isInitialized = true);
    } catch (e) {
      LogHelper.error('[登录] WebView 初始化失败', error: e);
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage = 'WebView 初始化失败: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    _urlSubscription?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('登录 - ${widget.source.bookSourceName}'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_isInitialized)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: '刷新',
              onPressed: () => _controller.reload(),
            ),
          IconButton(
            icon: const Icon(Icons.paste),
            tooltip: '手动输入 Cookie',
            onPressed: _showManualCookieDialog,
          ),
          if (_isInitialized)
            IconButton(
              icon: _isSaving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save),
              tooltip: '保存登录状态',
              onPressed: _isSaving ? null : _saveCookies,
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_hasError) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(_errorMessage, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.open_in_browser),
              label: const Text('用外部浏览器打开'),
              onPressed: () {
                final url = widget.source.loginUrl;
                if (url != null && url.isNotEmpty) {
                  launchUrl(Uri.parse(url));
                }
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.paste),
              label: const Text('手动输入 Cookie'),
              onPressed: _showManualCookieDialog,
            ),
          ],
        ),
      );
    }

    if (!_isInitialized) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('正在加载登录页面...'),
          ],
        ),
      );
    }

    return Column(
      children: [
        // URL 显示栏
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          color: Colors.grey[100],
          child: Row(
            children: [
              const Icon(Icons.link, size: 16, color: Colors.grey),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _currentUrl,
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
          child: Webview(_controller),
        ),
        // 底部提示
        Container(
          padding: const EdgeInsets.all(12),
          color: Colors.blue[50],
          child: Row(
            children: [
              Icon(Icons.info_outline, size: 16, color: Colors.blue[700]),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '完成登录后，点击右上角保存按钮保存登录状态',
                  style: TextStyle(fontSize: 12, color: Colors.blue[700]),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showManualCookieDialog() {
    final controller = TextEditingController();
    final hostController = TextEditingController();
    // 预填当前 URL 的 host
    final uri = Uri.tryParse(_currentUrl);
    if (uri != null && uri.host.isNotEmpty) {
      hostController.text = uri.host;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('手动输入 Cookie'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: hostController,
              decoration: const InputDecoration(
                labelText: '域名 (host)',
                hintText: 'example.com',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Cookie 字符串',
                hintText: 'key1=value1; key2=value2; ...',
                border: OutlineInputBorder(),
              ),
              maxLines: 5,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () async {
              final host = hostController.text.trim();
              final cookie = controller.text.trim();
              if (host.isEmpty || cookie.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('域名和 Cookie 不能为空')),
                );
                return;
              }
              await widget.cookieDao.saveCookie(host, cookie);
              LogHelper.info('[登录] 手动保存 Cookie: $host');
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Cookie 已保存 ($host)')),
                );
                Future.delayed(const Duration(seconds: 1), () {
                  if (mounted) Navigator.pop(context, true);
                });
              }
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveCookies() async {
    setState(() => _isSaving = true);

    try {
      // 通过 WebView 执行 JS 获取所有 cookie
      final cookieResult = await _controller.executeScript('document.cookie');
      final cookieStr = cookieResult?.toString() ?? '';

      if (cookieStr.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('未获取到 Cookie，请先完成登录')),
          );
        }
        return;
      }

      // 从 URL 提取 host
      final uri = Uri.tryParse(_currentUrl);
      final host = uri?.host ?? '';
      if (host.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('无法解析域名')),
          );
        }
        return;
      }

      // 保存到数据库
      await widget.cookieDao.saveCookie(host, cookieStr);
      LogHelper.info('[登录] Cookie 已保存: $host');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('登录状态已保存 ($host)')),
        );
        // 延迟关闭，让用户看到提示
        Future.delayed(const Duration(seconds: 1), () {
          if (mounted) Navigator.pop(context, true);
        });
      }
    } catch (e) {
      LogHelper.error('[登录] 保存 Cookie 失败', error: e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存失败: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
