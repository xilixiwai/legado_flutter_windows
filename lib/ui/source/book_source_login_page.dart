import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/business_visual.dart';
import '../theme/moon_theme.dart';
import 'package:webview_windows/webview_windows.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/dao/cache_dao.dart';
import '../../data/dao/cookie_dao.dart';
import '../../data/entities/book_source.dart';
import '../../model/source_login_form_loader.dart';
import '../../model/source_login_ui.dart';
import '../../utils/logger.dart';
import '../../utils/source_login_info_store.dart';
import '../../utils/source_login_script_runner.dart';
import '../../utils/source_login_check_evaluator.dart';
import '../../utils/source_login_url_resolver.dart';
import '../../utils/source_login_header_store.dart';
import '../../utils/source_cookie_store.dart';
import '../../utils/text_sanitizer.dart';

class BookSourceLoginPage extends StatefulWidget {
  final BookSource source;
  final CookieDao cookieDao;
  final CacheDao cacheDao;
  final String? initialUrl;
  final String? pageTitle;

  const BookSourceLoginPage({
    super.key,
    required this.source,
    required this.cookieDao,
    required this.cacheDao,
    this.initialUrl,
    this.pageTitle,
  });

  @override
  State<BookSourceLoginPage> createState() => _BookSourceLoginPageState();
}

class _BookSourceLoginPageState extends State<BookSourceLoginPage> {
  late final WebviewController _controller = WebviewController();
  bool _webViewInitializationStarted = false;
  StreamSubscription<String>? _urlSubscription;
  StreamSubscription<LoadingState>? _loadingSubscription;
  StreamSubscription<WebErrorStatus>? _loadErrorSubscription;
  StreamSubscription<HistoryChanged>? _historySubscription;
  bool _isInitialized = false;
  bool _hasWebViewLogin = true;
  bool _isLoadingPage = false;
  bool _hasError = false;
  String _errorMessage = '';
  String? _loadErrorMessage;
  String _currentUrl = '';
  bool _isSaving = false;
  bool _isCheckingLogin = false;
  Future<bool?>? _loginCheckFuture;
  bool? _loginVerified;
  String? _loginCheckMessage;
  bool _canGoBack = false;
  bool _canGoForward = false;
  bool _disposed = false;
  List<SourceLoginUiItem> _loginUiItems = const [];
  final Map<String, TextEditingController> _loginInputControllers = {};
  final Map<String, String> _loginChoiceValues = {};
  Map<String, String> _storedLoginInfo = {};

  bool get _isPaymentFlow => widget.initialUrl?.trim().isNotEmpty == true;

  String? get _webViewEntryUrl =>
      _isPaymentFlow ? widget.initialUrl!.trim() : _resolveLoginUrl();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_initializeLogin());
    });
  }

  Future<void> _loadLoginInfo() async {
    if (_isPaymentFlow) return;
    final form = await SourceLoginFormLoader.load(
      source: widget.source,
      cacheDao: widget.cacheDao,
    );
    if (!mounted || _disposed) return;
    _loginUiItems = form.items;
    _storedLoginInfo = form.values;
    for (final item in _loginUiItems) {
      final value = item.initialValue(form.values);
      if (item.isInput) {
        _loginInputControllers.putIfAbsent(
          item.name,
          () => TextEditingController(text: value),
        );
      }
      if (item.isChoice) _loginChoiceValues[item.name] = value;
    }
  }

  Future<void> _initializeLogin() async {
    try {
      await _loadLoginInfo();
      if (!mounted || _disposed) return;
      await _initWebView();
    } catch (error) {
      if (!mounted || _disposed) return;
      setState(() {
        _hasError = true;
        _errorMessage = '加载登录信息失败: $error';
      });
    }
  }

  Map<String, String> _loginUiData() {
    return {
      ..._storedLoginInfo,
      ..._loginInputControllers.map(
        (key, controller) => MapEntry(key, controller.text),
      ),
      ..._loginChoiceValues,
    };
  }

  Future<void> _saveLoginInfo() async {
    final latest = await SourceLoginInfoStore.load(
      widget.cacheDao,
      widget.source.bookSourceUrl,
    );
    if (!mounted || _disposed) return;
    final values = <String, String>{
      ...latest,
      ..._loginInputControllers.map(
        (key, controller) => MapEntry(key, controller.text),
      ),
      ..._loginChoiceValues,
    };
    await SourceLoginInfoStore.save(
      widget.cacheDao,
      widget.source.bookSourceUrl,
      values,
    );
    _storedLoginInfo = values;
  }

  Future<void> _initWebView() async {
    if (_disposed || !mounted) return;
    final entryUrl = _webViewEntryUrl;
    if (entryUrl == null) {
      if (_loginUiItems.isNotEmpty) {
        if (mounted) {
          setState(() {
            _hasWebViewLogin = false;
            _isInitialized = true;
            _isLoadingPage = false;
          });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage = _isPaymentFlow ? '未配置有效支付地址' : '该书源未配置有效登录地址';
        });
      }
      return;
    }

    try {
      _webViewInitializationStarted = true;
      await _controller.initialize();
      if (_disposed || !mounted) return;
      await _controller.setPopupWindowPolicy(
        WebviewPopupWindowPolicy.sameWindow,
      );
      await _controller.setUserAgent(_loginUserAgent());
      if (_disposed || !mounted) return;

      _urlSubscription = _controller.url.listen((url) {
        if (mounted) {
          setState(() => _currentUrl = TextSanitizer.wellFormedUtf16(url));
        }
      });
      _loadingSubscription = _controller.loadingState.listen((state) {
        if (!mounted) return;
        setState(() {
          _isLoadingPage = state == LoadingState.loading;
          if (state == LoadingState.loading) {
            _loadErrorMessage = null;
          }
          if (state == LoadingState.navigationCompleted) {
            _isInitialized = true;
            _loadErrorMessage = null;
            unawaited(_cacheCurrentWebViewCookies());
            if (!_isPaymentFlow) {
              unawaited(_checkLoginStatus(silent: true));
            }
          }
        });
      });
      _loadErrorSubscription = _controller.onLoadError.listen((status) {
        if (!mounted) return;
        final shouldShow = _shouldShowLoadError(status);
        if (shouldShow) {
          LogHelper.warning(
            '[登录] WebView 加载错误: ${status.name}, currentUrl=$_currentUrl, initialized=$_isInitialized',
          );
          setState(() {
            _isLoadingPage = false;
            _loadErrorMessage = '页面加载失败：${_friendlyLoadError(status)}';
          });
        } else {
          LogHelper.debug(
            '[登录] 忽略 WebView 非阻断加载错误: ${status.name}, currentUrl=$_currentUrl, initialized=$_isInitialized',
          );
          setState(() => _loadErrorMessage = null);
        }
      });
      _historySubscription = _controller.historyChanged.listen((history) {
        if (!mounted) return;
        setState(() {
          _canGoBack = history.canGoBack;
          _canGoForward = history.canGoForward;
        });
      });

      await _controller.loadUrl(entryUrl);
      if (mounted) {
        setState(() {
          _currentUrl = entryUrl;
          _isInitialized = true;
          _isLoadingPage = true;
          _loadErrorMessage = null;
        });
        unawaited(_cacheCurrentWebViewCookies());
      }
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
    _disposed = true;
    _urlSubscription?.cancel();
    _loadingSubscription?.cancel();
    _loadErrorSubscription?.cancel();
    _historySubscription?.cancel();
    for (final controller in _loginInputControllers.values) {
      controller.dispose();
    }
    if (_webViewInitializationStarted) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.pageTitle ??
              '登录 - ${TextSanitizer.wellFormedUtf16(widget.source.bookSourceName)}',
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: '返回',
          onPressed: () => Navigator.pop(context, false),
        ),
        actions: [
          if (_isInitialized && _hasWebViewLogin)
            IconButton(
              icon: const Icon(Icons.arrow_back_ios_new),
              tooltip: '后退',
              onPressed: _canGoBack ? () => _controller.goBack() : null,
            ),
          if (_isInitialized && _hasWebViewLogin)
            IconButton(
              icon: const Icon(Icons.arrow_forward_ios),
              tooltip: '前进',
              onPressed: _canGoForward ? () => _controller.goForward() : null,
            ),
          if (_isInitialized && _hasWebViewLogin)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: '刷新',
              onPressed: () => _controller.reload(),
            ),
          IconButton(
            icon: const Icon(Icons.open_in_browser),
            tooltip: '外部浏览器打开',
            onPressed: _openInBrowser,
          ),
          IconButton(
            icon: const Icon(Icons.paste),
            tooltip: '手动输入 Cookie',
            onPressed: _showManualCookieDialog,
          ),
          if (_isInitialized)
            IconButton(
              icon: _isSaving || _isCheckingLogin
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(_isPaymentFlow ? Icons.check : Icons.save),
              tooltip: _isPaymentFlow ? '完成并刷新正文' : '保存登录状态',
              onPressed: _isSaving || _isCheckingLogin
                  ? null
                  : (_isPaymentFlow ? _completePayment : _saveCookies),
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
            Icon(
              Icons.error_outline,
              size: 64,
              color: BusinessVisual.muted(context, Colors.grey),
            ),
            const SizedBox(height: 16),
            Text(_errorMessage, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.open_in_browser),
              label: const Text('用外部浏览器打开'),
              onPressed: _openInBrowser,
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
        if (_loginUiItems.isNotEmpty) _buildLoginUiPanel(),
        // URL 显示栏
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          color: BusinessVisual.wash(context, Colors.grey[100]!),
          child: Row(
            children: [
              Icon(
                Icons.link,
                size: 16,
                color: BusinessVisual.muted(context, Colors.grey),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _currentUrl.isNotEmpty
                      ? _currentUrl
                      : (_webViewEntryUrl ?? ''),
                  style: TextStyle(
                    fontSize: 12,
                    color: BusinessVisual.muted(context, Colors.grey[600]!),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        // WebView
        Expanded(
          child: _hasWebViewLogin
              ? Stack(
                  children: [
                    Webview(_controller),
                    if (_isLoadingPage)
                      const Align(
                        alignment: Alignment.topCenter,
                        child: LinearProgressIndicator(minHeight: 2),
                      ),
                    if (_loadErrorMessage != null)
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 12,
                        child: Material(
                          color:
                              MoonThemeTokens.maybeOf(context)?.panel ??
                              Colors.orange[50],
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.warning_amber,
                                  color: Colors.orange[800],
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: Text(_loadErrorMessage!)),
                                IconButton(
                                  icon: const Icon(Icons.close),
                                  tooltip: '关闭',
                                  onPressed: () =>
                                      setState(() => _loadErrorMessage = null),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                )
              : const Center(child: Text('请填写上方登录表单并保存')),
        ),
        // 底部提示
        if (_loginCheckMessage != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: _loginVerified == false
                ? Colors.orange[50]
                : Colors.green[50],
            child: Row(
              children: [
                Icon(
                  _loginVerified == false
                      ? Icons.warning_amber
                      : Icons.verified_user,
                  size: 16,
                  color: _loginVerified == false
                      ? Colors.orange[800]
                      : Colors.green[700],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _loginCheckMessage!,
                    style: TextStyle(
                      fontSize: 12,
                      color: _loginVerified == false
                          ? Colors.orange[900]
                          : Colors.green[800],
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (!_isPaymentFlow)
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

  Widget _buildLoginUiPanel() {
    return Material(
      color: BusinessVisual.wash(context, Colors.grey[50]!),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.45,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Wrap(
            runSpacing: 8,
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: _loginUiItems.map((item) {
              switch (item.type) {
                case SourceLoginUiType.text:
                case SourceLoginUiType.password:
                  return SizedBox(
                    width: 220,
                    child: TextField(
                      controller: _loginInputControllers[item.name],
                      obscureText: item.type == SourceLoginUiType.password,
                      enabled: !_isSaving && !_isCheckingLogin,
                      decoration: InputDecoration(
                        labelText: item.name,
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  );
                case SourceLoginUiType.button:
                  return FilledButton(
                    onPressed: _isSaving || _isCheckingLogin
                        ? null
                        : () => _handleLoginUiButton(item),
                    child: Text(item.name),
                  );
                case SourceLoginUiType.toggle:
                  final value = _loginChoiceValues[item.name] ?? '';
                  return OutlinedButton(
                    onPressed:
                        _isSaving || _isCheckingLogin || item.chars.isEmpty
                        ? null
                        : () => _changeLoginChoice(
                            item,
                            item.chars[(item.chars.indexOf(value) + 1) %
                                item.chars.length],
                          ),
                    child: Text('${item.name}：$value'),
                  );
                case SourceLoginUiType.select:
                  final value = _loginChoiceValues[item.name] ?? '';
                  final options = {...item.chars, if (value.isNotEmpty) value};
                  return SizedBox(
                    width: 220,
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('login-choice-${item.name}-$value'),
                      initialValue: options.contains(value) ? value : null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: item.name,
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                      hint: const Text('未配置选项'),
                      items: options
                          .map(
                            (option) => AppDropdownMenuItem(
                              value: option,
                              child: Text(
                                option,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged:
                          _isSaving || _isCheckingLogin || item.chars.isEmpty
                          ? null
                          : (next) {
                              if (next != null) _changeLoginChoice(item, next);
                            },
                    ),
                  );
                case SourceLoginUiType.unknown:
                  return const SizedBox.shrink();
              }
            }).toList(),
          ),
        ),
      ),
    );
  }

  void _changeLoginChoice(SourceLoginUiItem item, String value) {
    setState(() => _loginChoiceValues[item.name] = value);
    if (item.action?.trim().isNotEmpty ?? false) {
      unawaited(_handleLoginUiButton(item));
    }
  }

  Future<void> _handleLoginUiButton(SourceLoginUiItem item) async {
    final action = item.action?.trim();
    if (action == null ||
        action.isEmpty ||
        _disposed ||
        !mounted ||
        _isSaving ||
        _isCheckingLogin) {
      return;
    }
    setState(() => _isSaving = true);

    try {
      await _saveLoginInfo();
      if (!mounted || _disposed) return;
      if (action.startsWith('http://') || action.startsWith('https://')) {
        await launchUrl(
          Uri.parse(action),
          mode: LaunchMode.externalApplication,
        );
        return;
      }

      final result = await SourceLoginScriptRunner.run(
        source: widget.source,
        cacheDao: widget.cacheDao,
        currentUrl: _currentUrl,
        loginInfo: _loginUiData(),
        script: _loginUiScript(action),
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${item.name} 已执行')));
        if (result.savedLoginHeader || result.savedLoginInfo) {
          setState(() {
            _loginVerified = true;
            _loginCheckMessage = result.savedLoginHeader
                ? '登录请求头已保存，后续请求会自动携带'
                : '登录信息已保存';
          });
        }
      }
    } catch (e) {
      LogHelper.warning('[登录] loginUi 按钮执行失败: ${item.name}', error: e);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('按钮执行失败: $e')));
      }
    } finally {
      if (!_disposed && mounted) setState(() => _isSaving = false);
    }
  }

  String _loginUiScript(String action) {
    final loginJs =
        SourceLoginUiItem.unwrapScript(widget.source.loginUrl) ?? '';
    if (loginJs.isEmpty) return action;
    return '$loginJs\n$action';
  }

  String? _resolveLoginUrl() {
    final resolved = SourceLoginUrlResolver.resolve(
      loginUrl: widget.source.loginUrl,
      sourceUrl: widget.source.bookSourceUrl,
    );
    if (resolved == null) {
      LogHelper.warning('[登录] 无法解析登录地址: ${widget.source.loginUrl}');
    }
    return resolved;
  }

  String _loginUserAgent() {
    final header = widget.source.header;
    if (header != null && header.isNotEmpty) {
      final match = RegExp(
        r'''["']?User-Agent["']?\s*[:=]\s*["']?([^"',\n\r}]+)''',
        caseSensitive: false,
      ).firstMatch(header);
      final ua = match?.group(1)?.trim();
      if (ua != null && ua.isNotEmpty) return ua;
    }
    return 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Safari/537.36';
  }

  bool _shouldShowLoadError(WebErrorStatus status) {
    switch (status) {
      case WebErrorStatus.WebErrorStatusUnknown:
        return false;
      case WebErrorStatus.WebErrorStatusOperationCanceled:
      case WebErrorStatus.WebErrorStatusConnectionAborted:
        return !_isInitialized && _currentUrl.isEmpty;
      default:
        return true;
    }
  }

  String _friendlyLoadError(WebErrorStatus status) {
    switch (status) {
      case WebErrorStatus.WebErrorStatusServerUnreachable:
      case WebErrorStatus.WebErrorStatusCannotConnect:
      case WebErrorStatus.WebErrorStatusDisconnected:
        return '无法连接到服务器';
      case WebErrorStatus.WebErrorStatusTimeout:
        return '连接超时';
      case WebErrorStatus.WebErrorStatusHostNameNotResolved:
        return '域名解析失败';
      case WebErrorStatus.WebErrorStatusValidAuthenticationCredentialsRequired:
        return '需要登录认证';
      case WebErrorStatus.WebErrorStatusCertificateCommonNameIsIncorrect:
      case WebErrorStatus.WebErrorStatusCertificateExpired:
      case WebErrorStatus.WebErrorStatusClientCertificateContainsErrors:
      case WebErrorStatus.WebErrorStatusCertificateRevoked:
      case WebErrorStatus.WebErrorStatusCertificateIsInvalid:
        return '证书错误';
      default:
        return status.name;
    }
  }

  Future<void> _openInBrowser() async {
    final url = _webViewEntryUrl;
    if (url == null) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _cacheCurrentWebViewCookies() async {
    try {
      final cookiesByHost = await _readWebViewCookiesByHost();
      for (final entry in cookiesByHost.entries) {
        await widget.cookieDao.saveCookie(entry.key, entry.value);
      }
      if (cookiesByHost.isNotEmpty) {
        LogHelper.debug(
          '[Login] Cached cookies: ${cookiesByHost.keys.join(", ")}',
        );
      }
    } catch (e) {
      LogHelper.debug('[Login] Cache cookies failed: $e');
    }
  }

  Future<String> _readDocumentCookie() async {
    if (!_hasWebViewLogin) return '';
    final result = await _controller.executeScript('document.cookie');
    return TextSanitizer.displayText(result?.toString()).trim();
  }

  Future<Map<String, String>> _readWebViewCookiesByHost() async {
    if (!_hasWebViewLogin) return const {};

    final result = <String, String>{};
    final visibleCookie = await _readDocumentCookie();
    final sourceHost = _sourceHost();
    final currentHost = _currentHost();

    for (final url in _cookieReadUrls()) {
      final uri = Uri.tryParse(url);
      final host = uri?.host.trim().toLowerCase() ?? '';
      if (host.isEmpty) continue;

      final cookie = await _readBrowserCookie(url);
      final merged = _mergeCookieStrings(result[host], cookie);
      if (merged.isNotEmpty) result[host] = merged;
    }

    if (visibleCookie.isNotEmpty && currentHost.isNotEmpty) {
      result[currentHost] = _mergeCookieStrings(
        result[currentHost],
        visibleCookie,
      );
    }

    if (sourceHost.isNotEmpty) {
      final sourceCookie = result[sourceHost] ?? '';
      final currentCookie = currentHost.isEmpty
          ? ''
          : result[currentHost] ?? '';
      final merged = _mergeCookieStrings(sourceCookie, currentCookie);
      if (merged.isNotEmpty) result[sourceHost] = merged;
    }

    return result..removeWhere((_, cookie) => cookie.trim().isEmpty);
  }

  Future<String> _readBrowserCookie(String url) async {
    try {
      final cookie = await _controller.getCookies(url);
      return TextSanitizer.displayText(cookie).trim();
    } catch (e) {
      LogHelper.debug('[Login] WebView CookieManager failed: $url, $e');
      return '';
    }
  }

  Future<bool?> _checkLoginStatus({bool silent = false}) async {
    if (!SourceLoginCheckEvaluator.hasCheck(widget.source)) return null;
    if (!_hasWebViewLogin) return null;
    if (!mounted) return _loginVerified;
    final runningCheck = _loginCheckFuture;
    if (_isCheckingLogin && runningCheck != null) {
      return runningCheck;
    }

    final future = _performLoginStatusCheck(silent: silent);
    _loginCheckFuture = future;
    try {
      return await future;
    } finally {
      if (identical(_loginCheckFuture, future)) _loginCheckFuture = null;
    }
  }

  Future<bool?> _performLoginStatusCheck({required bool silent}) async {
    if (_disposed || !mounted) return _loginVerified;
    setState(() => _isCheckingLogin = true);
    try {
      final cookiesByHost = await _readWebViewCookiesByHost();
      final cookie = _mergeCookieStrings(
        cookiesByHost[_sourceHost()],
        cookiesByHost[_currentHost()],
      );
      final savedHeaders = SourceLoginHeaderStore.headersForSourceUrl(
        widget.source.bookSourceUrl,
      );
      final savedCookie = savedHeaders.entries
          .where((entry) => entry.key.toLowerCase() == 'cookie')
          .map((entry) => entry.value)
          .firstWhere((value) => value.trim().isNotEmpty, orElse: () => '');
      final script = SourceLoginCheckEvaluator.buildWebViewScript(
        source: widget.source,
        currentUrl: _currentUrl,
        cookie: _mergeCookieStrings(cookie, savedCookie),
      );
      final result = await _controller.executeScript(script);
      final verified = SourceLoginCheckEvaluator.parseResult(result);
      if (_disposed || !mounted) return verified;
      setState(() {
        _loginVerified = verified;
        if (verified == true) {
          _loginCheckMessage = '登录状态检查通过';
        } else if (verified == false || !silent) {
          _loginCheckMessage = verified == false
              ? '登录状态检查未通过，请完成验证后再保存'
              : '无法判断登录状态，请确认页面已完成登录后再保存';
        }
      });
      return verified;
    } catch (e) {
      LogHelper.warning('[登录] loginCheckJs 执行失败', error: e);
      if (!_disposed && mounted && !silent) {
        setState(() {
          _loginVerified = null;
          _loginCheckMessage = '登录状态检查失败，请确认页面已完成登录';
        });
      }
      return null;
    } finally {
      if (!_disposed && mounted) setState(() => _isCheckingLogin = false);
    }
  }

  String _currentHost() {
    final uri = Uri.tryParse(_currentUrl);
    return uri?.host ?? '';
  }

  String _sourceHost() {
    final uri = Uri.tryParse(widget.source.bookSourceUrl);
    return uri?.host.trim().toLowerCase() ?? '';
  }

  List<String> _cookieReadUrls() {
    final urls = <String>[];
    void addUrl(String? url) {
      final value = TextSanitizer.displayText(url).trim();
      final uri = Uri.tryParse(value);
      if (uri == null || !uri.hasScheme || uri.host.isEmpty) return;
      final normalized = uri.toString();
      if (!urls.contains(normalized)) urls.add(normalized);
    }

    addUrl(_currentUrl);
    addUrl(_webViewEntryUrl);
    addUrl(widget.source.bookSourceUrl);
    return urls;
  }

  String _mergeCookieStrings(String? first, String? second) =>
      SourceCookieStore.mergeCookieStrings(first, second);

  void _showManualCookieDialog() {
    final controller = TextEditingController();
    final hostController = TextEditingController();
    // 预填当前 URL 的 host
    final host = _currentHost();
    if (host.isNotEmpty) {
      hostController.text = host;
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
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('Cookie 已保存 ($host)')));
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
    if (_disposed || !mounted || _isSaving || _isCheckingLogin) return;
    setState(() => _isSaving = true);

    try {
      await _saveLoginInfo();
      if (!mounted || _disposed) return;
      final loginScriptResult = await _runSourceLoginScriptIfAvailable();
      LogHelper.info('[登录] 保存时读取当前 WebView Cookie');
      final cookiesByHost = await _readWebViewCookiesByHost();

      if (cookiesByHost.isEmpty) {
        if (mounted) {
          final message = _loginUiItems.isNotEmpty
              ? (_loginScriptAuthenticated(loginScriptResult)
                    ? '登录信息和请求头已保存'
                    : '登录表单已保存；未读取到 Cookie')
              : '未获取到 Cookie，请先完成登录';
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
          if (_loginUiItems.isNotEmpty) {
            Future.delayed(const Duration(seconds: 1), () {
              if (mounted) Navigator.pop(context, true);
            });
          }
        }
        return;
      }

      for (final entry in cookiesByHost.entries) {
        await widget.cookieDao.saveCookie(entry.key, entry.value);
        LogHelper.info('[登录] Cookie 已保存: ${entry.key}');
      }

      final checkResult = await _checkLoginStatus(silent: false);
      if (mounted) {
        final hostText = cookiesByHost.keys.join(', ');
        final checkFailed =
            _hasWebViewLogin &&
            SourceLoginCheckEvaluator.hasCheck(widget.source) &&
            !_loginScriptAuthenticated(loginScriptResult) &&
            checkResult != true;
        final message = checkFailed
            ? 'Cookie 已保存 ($hostText)，但自动登录校验未通过；后续请求仍会携带 Cookie'
            : '登录状态已保存 ($hostText)';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
        Future.delayed(const Duration(seconds: 1), () {
          if (mounted) Navigator.pop(context, true);
        });
      }
    } catch (e) {
      LogHelper.error('[登录] 保存 Cookie 失败', error: e);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('保存失败: $e')));
      }
    } finally {
      if (!_disposed && mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _completePayment() async {
    if (_disposed || !mounted || _isSaving || _isCheckingLogin) return;
    setState(() => _isSaving = true);
    try {
      final cookiesByHost = await _readWebViewCookiesByHost();
      for (final entry in cookiesByHost.entries) {
        await widget.cookieDao.saveCookie(entry.key, entry.value);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      LogHelper.error('[支付] 保存 WebView Cookie 失败', error: e);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('完成操作失败: $e')));
      }
    } finally {
      if (!_disposed && mounted) setState(() => _isSaving = false);
    }
  }

  Future<SourceLoginScriptResult?> _runSourceLoginScriptIfAvailable() async {
    final loginJs =
        SourceLoginUiItem.unwrapScript(widget.source.loginUrl) ?? '';
    if (_loginUiItems.isEmpty || loginJs.isEmpty) return null;
    try {
      final result = await SourceLoginScriptRunner.run(
        source: widget.source,
        cacheDao: widget.cacheDao,
        currentUrl: _currentUrl,
        loginInfo: _loginUiData(),
        script: _loginUiScript('source.login();'),
      );
      if (mounted && result.savedLoginHeader) {
        setState(() {
          _loginVerified = true;
          _loginCheckMessage = '登录请求头已保存，后续请求会自动携带';
        });
      }
      return result;
    } catch (e) {
      LogHelper.warning('[登录] loginUi 保存时执行 login() 失败', error: e);
      return null;
    }
  }

  bool _loginScriptAuthenticated(SourceLoginScriptResult? result) {
    return result?.savedLoginHeader == true || result?.savedLoginInfo == true;
  }
}
