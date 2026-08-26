import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:webview_windows/webview_windows.dart';
import '../utils/logger.dart';
import '../utils/source_cookie_store.dart';
import '../utils/source_request_headers.dart';

/// WebView 加载结果
class WebViewLoadResult {
  final bool success;
  final String? html;
  final String? error;

  WebViewLoadResult({required this.success, this.html, this.error});
}

class _WebJsExecutionResult {
  final bool executed;
  final String? value;

  const _WebJsExecutionResult({required this.executed, this.value});
}

@visibleForTesting
class WebJsResultState {
  final bool done;
  final String? value;
  final String? error;

  const WebJsResultState({required this.done, this.value, this.error});
}

class _ResourceUrlEntry {
  final String url;
  final String? hint;

  const _ResourceUrlEntry({required this.url, this.hint});
}

/// 无头 WebView 加载器
/// 用于加载 JS 动态生成的内容
class WebViewLoader {
  static final Set<WebviewController> _activeControllers =
      <WebviewController>{};
  static Future<void> _loadQueue = Future<void>.value();
  static int _cancelGeneration = 0;

  /// Releases a controller only after its serialized request finishes.
  /// This avoids disposing it while a WebView2 native call is still active.
  static Future<void> _disposeController(WebviewController controller) async {
    try {
      await controller.dispose();
    } catch (e, stackTrace) {
      LogHelper.warning(
        '[WebView] Controller disposal failed',
        error: e,
        stackTrace: stackTrace,
      );
    }
  }

  /// Cancels all headless WebView requests.
  ///
  /// Active controllers observe cancellation at asynchronous boundaries and
  /// dispose as part of their serialized lifecycle, never concurrently.
  static void cancelAll() {
    _cancelGeneration++;
    LogHelper.debug(
      '[WebView] All loads cancelled; waiting for safe controller release',
    );
  }

  /// Tries to load a page through WebView and returns failure details.
  static Future<WebViewLoadResult> tryLoad(
    String url, {
    String? webJs,
    Map<String, String>? headers,
    String? proxy,
    Duration timeout = const Duration(seconds: 30),
    Duration waitForJs = const Duration(seconds: 2),
  }) async {
    try {
      final html = await load(
        url,
        webJs: webJs,
        headers: headers,
        proxy: proxy,
        timeout: timeout,
        waitForJs: waitForJs,
      );
      if (html != null && html.isNotEmpty) {
        return WebViewLoadResult(success: true, html: html);
      }
      return WebViewLoadResult(success: false, error: 'HTML 为空');
    } catch (e) {
      return WebViewLoadResult(success: false, error: e.toString());
    }
  }

  /// 使用 WebView 加载页面并获取 HTML 内容
  ///
  /// [url] - 要加载的 URL
  /// [timeout] - 超时时间（默认 30 秒）
  /// [waitForJs] - 等待 JS 执行的时间（默认 2 秒）
  static Future<String?> load(
    String url, {
    String? webJs,
    Map<String, String>? headers,
    String? proxy,
    Duration timeout = const Duration(seconds: 30),
    Duration waitForJs = const Duration(seconds: 2),
  }) {
    final generation = _cancelGeneration;
    final previousTask = _loadQueue;
    final task = () async {
      try {
        await previousTask;
      } catch (e, stackTrace) {
        LogHelper.warning(
          '[WebView] Previous serialized load failed; continuing request',
          error: e,
          stackTrace: stackTrace,
        );
      }
      if (_isCancelled(generation)) {
        LogHelper.debug('[WebView] Skipped cancelled queued load: $url');
        return null;
      }
      return _loadSerialized(
        url,
        expectedGeneration: generation,
        webJs: webJs,
        headers: headers,
        proxy: proxy,
        timeout: timeout,
        waitForJs: waitForJs,
      );
    }();

    // A failed request must not block later requests; every WebView2 lifecycle
    // remains globally serialized.
    _loadQueue = task.then<void>((_) {}, onError: (_, _) {});
    return task;
  }

  static Future<String?> _loadSerialized(
    String url, {
    required int expectedGeneration,
    String? webJs,
    Map<String, String>? headers,
    String? proxy,
    required Duration timeout,
    required Duration waitForJs,
  }) async {
    WebviewController? controller;

    try {
      LogHelper.info('[WebView] Start loading: $url');
      await _ensureProxyEnvironment(proxy);
      if (_isCancelled(expectedGeneration)) return null;

      // Creation, use, and disposal are serialized to avoid WebView2 races.
      controller = WebviewController();
      _activeControllers.add(controller);
      LogHelper.info('[WebView] controller initialize begin: $url');
      await controller.initialize();
      LogHelper.info('[WebView] controller initialize complete: $url');
      if (_isCancelled(expectedGeneration)) return null;
      await _configureController(controller, headers);
      if (_isCancelled(expectedGeneration)) return null;
      await _applyRequestCookies(controller, url, headers);
      if (_isCancelled(expectedGeneration)) return null;
      await _installResourceSniffer(controller);
      if (_isCancelled(expectedGeneration)) return null;

      // Load URL.
      await controller.loadUrl(url);
      if (_isCancelled(expectedGeneration)) return null;

      // Cancellation is observed within a short polling interval.
      if (!await _waitForDelayOrCancellation(waitForJs, expectedGeneration)) {
        return null;
      }
      await _syncCookies(controller, url);

      // Read HTML content.
      final html = await _waitForStableHtml(
        controller,
        url,
        timeout: timeout,
        isCancelled: () => _isCancelled(expectedGeneration),
      );
      if (_isCancelled(expectedGeneration)) return null;

      final webJsResult = await _executeWebJs(
        controller,
        webJs,
        timeout: _webJsExecutionTimeout(waitForJs),
      );
      if (_isCancelled(expectedGeneration)) return null;
      final webJsValue = webJsResult.value;
      if (webJsValue != null && webJsValue.isNotEmpty) {
        final resourceHints = await _collectPageResourceUrls(controller);
        LogHelper.info('[WebView] webJs executed, length=${webJsValue.length}');
        return _appendResourceHints(webJsValue, resourceHints);
      }

      var effectiveHtml = html;
      if (webJsResult.executed) {
        final domHtml = await _waitForDomSettledAfterWebJs(
          controller,
          url,
          timeout: _postWebJsSettleTimeout(waitForJs),
          isCancelled: () => _isCancelled(expectedGeneration),
        );
        if (_isCancelled(expectedGeneration)) return null;
        if (domHtml != null && domHtml.isNotEmpty) {
          effectiveHtml = domHtml;
          LogHelper.info(
            '[WebView] DOM settled after webJs, length=${domHtml.length}',
          );
        }
      }

      final resourceHints = await _collectPageResourceUrls(controller);
      if (effectiveHtml != null && effectiveHtml.isNotEmpty) {
        LogHelper.info(
          '[WebView] HTML retrieved, length=${effectiveHtml.length}',
        );
      } else {
        LogHelper.warning('[WebView] HTML was empty');
      }

      return effectiveHtml == null
          ? null
          : _appendResourceHints(effectiveHtml, resourceHints);
    } catch (e, stackTrace) {
      LogHelper.error(
        '[WebView] Load failed: $url',
        error: e,
        stackTrace: stackTrace,
      );
      return null;
    } finally {
      if (controller != null && _activeControllers.remove(controller)) {
        await _disposeController(controller);
        LogHelper.debug('[WebView] controller released: $url');
      }
    }
  }

  static Future<void> _configureController(
    WebviewController controller,
    Map<String, String>? headers,
  ) async {
    final userAgent =
        _headerValue(headers, 'User-Agent') ??
        SourceRequestHeaders.defaultUserAgent;
    try {
      await controller.setUserAgent(userAgent);
    } catch (e) {
      LogHelper.debug('[WebView] 设置 User-Agent 失败: $e');
    }
  }

  static Future<void> _applyRequestCookies(
    WebviewController controller,
    String url,
    Map<String, String>? headers,
  ) async {
    final cookie = _requestCookie(headers, url);
    if (cookie == null || cookie.isEmpty) return;

    try {
      await controller.setCookies(url, cookie);
      final host = Uri.tryParse(url)?.host ?? url;
      LogHelper.debug(
        '[WebView] 已注入请求 Cookie: $host (${_cookieNames(cookie).length} 项)',
      );
    } catch (e) {
      LogHelper.warning('[WebView] 注入请求 Cookie 失败: $url', error: e);
    }
  }

  @visibleForTesting
  static String? requestCookieForTest(
    Map<String, String>? headers,
    String url,
  ) {
    return _requestCookie(headers, url);
  }

  static String? _requestCookie(Map<String, String>? headers, String url) {
    final headerCookie = _headerValue(headers, 'Cookie')?.trim();
    if (headerCookie != null && headerCookie.isNotEmpty) return headerCookie;
    return SourceCookieStore.cookieForUrl(url)?.trim();
  }

  static List<String> _cookieNames(String cookie) {
    return cookie
        .split(';')
        .map((part) => part.trim())
        .where((part) => part.contains('=') && !part.startsWith('='))
        .map((part) => part.substring(0, part.indexOf('=')).trim())
        .where((name) => name.isNotEmpty)
        .toList();
  }

  static String? _environmentArguments;
  static bool _environmentUnavailable = false;

  static Future<void> _ensureProxyEnvironment(String? proxy) async {
    final arguments = _proxyArguments(proxy);
    if (arguments == null || _environmentUnavailable) return;
    if (_environmentArguments == arguments) return;
    if (_environmentArguments != null && _environmentArguments != arguments) {
      LogHelper.warning('[WebView] WebView2 环境已使用其他代理参数初始化，忽略当前代理: $proxy');
      return;
    }

    try {
      await WebviewController.initializeEnvironment(
        additionalArguments: arguments,
      );
      _environmentArguments = arguments;
      LogHelper.info('[WebView] WebView2 代理参数已初始化: $arguments');
    } catch (e) {
      _environmentUnavailable = true;
      LogHelper.warning(
        '[WebView] WebView2 代理初始化失败，可能已有 WebView 环境: $proxy',
        error: e,
      );
    }
  }

  @visibleForTesting
  static String? proxyArgumentsForTest(String? proxy) => _proxyArguments(proxy);

  static String? _proxyArguments(String? proxy) {
    final raw = proxy?.trim() ?? '';
    if (raw.isEmpty || raw == 'null') return null;
    final lower = raw.toLowerCase();
    if (lower == 'direct' || lower == 'none' || lower == 'no_proxy') {
      return '--no-proxy-server';
    }
    if (RegExp(r'''[\s"'`]''').hasMatch(raw)) return null;

    final normalized = raw.contains('://') ? raw : 'http://$raw';
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.userInfo.isNotEmpty || uri.hasQuery || uri.hasFragment) {
      return null;
    }
    if (uri.path.isNotEmpty && uri.path != '/') return null;
    const allowedSchemes = {'http', 'https', 'socks', 'socks4', 'socks5'};
    final scheme = uri.scheme.toLowerCase();
    if (!allowedSchemes.contains(scheme)) return null;

    final host = uri.host.contains(':') ? '[${uri.host}]' : uri.host;
    final port = uri.hasPort ? ':${uri.port}' : '';
    return '--proxy-server=$scheme://$host$port';
  }

  static Future<void> _installResourceSniffer(
    WebviewController controller,
  ) async {
    try {
      await controller.addScriptToExecuteOnDocumentCreated(
        _resourceSnifferInstallScript,
      );
    } catch (e) {
      LogHelper.debug(
        '[WebView] 注入资源嗅探脚本失败: $e',
        module: DebugFlags.webViewKey,
      );
    }
  }

  /// Attempts spent waiting on a security challenge before giving up.
  ///
  /// A headless WebView offers no way to complete an interactive challenge, so
  /// polling past the point where the page might still settle on its own only
  /// holds the reader on a blank screen. A few probes still cover the case
  /// where the challenge clears itself.
  static const _maxChallengeAttempts = 3;

  /// Hosts where the headless WebView has just failed a security challenge.
  ///
  /// Failing that challenge is structural, not transient: without user
  /// interaction the page never clears. Repeating the full probe for every
  /// following chapter costs seconds each time and always ends the same way,
  /// so callers consult this to skip straight to a plain HTTP request.
  static final Map<String, DateTime> _challengeBlockedHosts = {};

  /// How long a host stays marked before the headless probe is retried.
  static const _challengeBlockDuration = Duration(minutes: 10);

  /// Whether [url]'s host recently defeated the headless challenge probe.
  static bool isChallengeBlocked(String url) {
    final host = _hostOf(url);
    if (host == null) return false;
    final blockedAt = _challengeBlockedHosts[host];
    if (blockedAt == null) return false;
    if (DateTime.now().difference(blockedAt) >= _challengeBlockDuration) {
      _challengeBlockedHosts.remove(host);
      return false;
    }
    return true;
  }

  /// Generation counter observed by in-flight loads; changes on [cancelAll].
  ///
  /// Callers capture this before a load and compare afterwards to tell a real
  /// failure from a cancellation, so they do not retry work the user abandoned.
  static int get loadGeneration => _cancelGeneration;

  static void _markChallengeBlocked(String url) {
    final host = _hostOf(url);
    if (host == null) return;
    _challengeBlockedHosts[host] = DateTime.now();
  }

  static void _clearChallengeBlock(String url) {
    final host = _hostOf(url);
    if (host == null) return;
    _challengeBlockedHosts.remove(host);
  }

  static String? _hostOf(String url) {
    final host = Uri.tryParse(url)?.host;
    if (host == null || host.isEmpty) return null;
    return host.toLowerCase();
  }

  @visibleForTesting
  static void markChallengeBlockedForTest(String url) =>
      _markChallengeBlocked(url);

  @visibleForTesting
  static void clearChallengeBlocks() => _challengeBlockedHosts.clear();

  static Future<String?> _waitForStableHtml(
    WebviewController controller,
    String url, {
    required Duration timeout,
    required bool Function() isCancelled,
  }) async {
    final deadline = DateTime.now().add(timeout);
    String? lastHtml;
    var challengeAttempts = 0;
    var attempt = 0;

    while (DateTime.now().isBefore(deadline)) {
      if (isCancelled()) return lastHtml;
      attempt++;
      await _syncCookies(controller, url);

      final html = await _getHtmlContent(controller);
      if (html != null && html.isNotEmpty) {
        if (_isBrowserErrorPage(html)) {
          LogHelper.warning('[WebView] 取到的是浏览器网络错误页，放弃 WebView: $url');
          return null;
        }
        lastHtml = html;
        final challenge = await _isChallengePage(controller, html);
        if (isCancelled()) return lastHtml;
        if (challenge && _hasUsablePageContent(html)) {
          LogHelper.info('[WebView] 检测到正文DOM，提前结束安全验证等待: $url');
          _clearChallengeBlock(url);
          return html;
        }
        if (!challenge) {
          if (challengeAttempts > 0) {
            LogHelper.info('[WebView] 安全验证完成: $url');
          }
          _clearChallengeBlock(url);
          return html;
        }
        challengeAttempts++;
        if (challengeAttempts >= _maxChallengeAttempts) {
          LogHelper.warning(
            '[WebView] 无头环境无法完成安全验证，放弃等待: $url',
          );
          _markChallengeBlocked(url);
          return null;
        }
        LogHelper.info('[WebView] 检测到安全验证页，继续等待: $attempt');
      }

      await Future.delayed(const Duration(seconds: 1));
    }

    if (challengeAttempts > 0) {
      LogHelper.warning('[WebView] 安全验证等待超时，不返回验证页 HTML: $url');
      _markChallengeBlocked(url);
      return null;
    }
    return lastHtml;
  }

  @visibleForTesting
  static bool isBrowserErrorPageForTest(String html) =>
      _isBrowserErrorPage(html);

  /// Chromium/Edge 自身的网络错误页（`ERR_CONNECTION_CLOSED` 一类）。
  ///
  /// 站点连不上时 WebView2 会把这个错误页当作页面内容交回来，长度可达几十万
  /// 字符。上层「非空即成功」的判断于是把它当成正文，书源规则在错误页上匹配，
  /// 结果全空——而普通请求此时往往是好的（它复用了已保存的验证/登录 Cookie）。
  /// 识别出错误页并当作失败，才能让回退真正生效。
  static bool _isBrowserErrorPage(String html) {
    if (!html.contains('id="main-frame-error"') &&
        !html.contains('id="sub-frame-error"')) {
      return false;
    }
    return html.contains('interstitial-wrapper') ||
        html.contains('loadTimeDataRaw');
  }

  static Future<bool> _isChallengePage(
    WebviewController controller,
    String html,
  ) async {
    try {
      final cf = await controller.executeScript('!!window._cf_chl_opt');
      if (cf == true || cf.toString() == 'true') return true;
    } catch (_) {}

    final lower = html.toLowerCase();
    return lower.contains('challenge-platform') ||
        lower.contains('cf_chl') ||
        lower.contains('turnstile') ||
        (lower.contains('cloudflare') && lower.contains('安全验证')) ||
        lower.contains('enable javascript and cookies to continue') ||
        html.contains('正在进行安全验证') ||
        html.contains('请稍候');
  }

  @visibleForTesting
  static bool hasUsablePageContentForTest(String html) {
    return _hasUsablePageContent(html);
  }

  static bool _hasUsablePageContent(String html) {
    final lower = html.toLowerCase();
    final contentIndex = lower.indexOf('page-content');
    if (contentIndex < 0) return false;

    final endCandidates = [
      lower.indexOf('chapterpages', contentIndex),
      lower.indexOf('page-control', contentIndex),
      lower.indexOf('</body>', contentIndex),
    ].where((index) => index > contentIndex).toList()..sort();

    final endIndex = endCandidates.isNotEmpty
        ? endCandidates.first
        : (contentIndex + 12000).clamp(0, html.length);
    final section = html.substring(contentIndex, endIndex);
    final sectionLower = section.toLowerCase();

    if (sectionLower.contains('/toimg/data/')) return true;

    final text = section
        .replaceAll(
          RegExp(r'<script[^>]*>[\s\S]*?</script>', caseSensitive: false),
          '',
        )
        .replaceAll(
          RegExp(r'<style[^>]*>[\s\S]*?</style>', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'\s+'), '')
        .trim();
    return text.length >= 40;
  }

  static Future<void> _syncCookies(
    WebviewController controller,
    String url,
  ) async {
    try {
      final cookie = await controller.getCookies(url);
      if (cookie.trim().isEmpty) return;
      final host = Uri.tryParse(url)?.host ?? url;
      // Merge, never replace: this jar is a subset view and would otherwise
      // delete the source's login cookie. See SourceCookieStore.merge.
      SourceCookieStore.merge(host, cookie);
      LogHelper.debug('[WebView] 已同步 Cookie: $host');
    } catch (e) {
      LogHelper.debug('[WebView] 同步 Cookie 失败: $e');
    }
  }

  static String? _headerValue(Map<String, String>? headers, String name) {
    if (headers == null || headers.isEmpty) return null;
    final lowerName = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == lowerName) return entry.value;
    }
    return null;
  }

  static Future<_WebJsExecutionResult> _executeWebJs(
    WebviewController controller,
    String? webJs, {
    required Duration timeout,
  }) async {
    final script = webJs?.trim();
    if (script == null || script.isEmpty) {
      return const _WebJsExecutionResult(executed: false);
    }

    try {
      await controller.executeScript(_wrapWebJs(script));
      final result = await _waitForWebJsResult(controller, timeout: timeout);
      if (result.error != null && result.error!.isNotEmpty) {
        LogHelper.warning('[WebView] webJs failed: ${result.error}');
      }
      final value = result.value;
      if (value == null || value.isEmpty || value == 'null') {
        return const _WebJsExecutionResult(executed: true);
      }
      return _WebJsExecutionResult(executed: true, value: value);
    } catch (e, stackTrace) {
      LogHelper.warning(
        '[WebView] webJs failed',
        error: e,
        stackTrace: stackTrace,
      );
      return const _WebJsExecutionResult(executed: true);
    }
  }

  static Future<WebJsResultState> _waitForWebJsResult(
    WebviewController controller, {
    required Duration timeout,
  }) async {
    final deadline = DateTime.now().add(timeout);
    WebJsResultState? latest;

    while (DateTime.now().isBefore(deadline)) {
      final raw = await controller.executeScript(_webJsResultStateScript);
      final state = _decodeWebJsResultState(raw);
      latest = state;
      if (state.done) return state;
      await Future.delayed(const Duration(milliseconds: 100));
    }

    return latest ?? const WebJsResultState(done: true);
  }

  static Future<String?> _waitForDomSettledAfterWebJs(
    WebviewController controller,
    String url, {
    required Duration timeout,
    required bool Function() isCancelled,
  }) async {
    final deadline = DateTime.now().add(timeout);
    final minObserveUntil = DateTime.now().add(_minDomObserveDuration(timeout));
    String? lastHtml;
    String? latestHtml;
    var stableSamples = 0;

    while (DateTime.now().isBefore(deadline)) {
      if (isCancelled()) return latestHtml;
      await Future.delayed(const Duration(milliseconds: 250));
      if (isCancelled()) return latestHtml;
      await _syncCookies(controller, url);

      final html = await _getHtmlContent(controller);
      if (html == null || html.isEmpty) continue;
      if (_isBrowserErrorPage(html)) {
        LogHelper.warning('[WebView] 取到的是浏览器网络错误页，放弃 WebView: $url');
        return null;
      }

      latestHtml = html;
      if (html == lastHtml) {
        stableSamples++;
      } else {
        stableSamples = 0;
        lastHtml = html;
      }

      if (stableSamples >= 2 && DateTime.now().isAfter(minObserveUntil)) {
        return html;
      }
    }
    return latestHtml;
  }

  static Future<bool> _waitForDelayOrCancellation(
    Duration delay,
    int generation,
  ) async {
    final deadline = DateTime.now().add(delay);
    while (DateTime.now().isBefore(deadline)) {
      if (_isCancelled(generation)) return false;
      final remaining = deadline.difference(DateTime.now()).inMilliseconds;
      await Future<void>.delayed(
        Duration(milliseconds: remaining.clamp(1, 100)),
      );
    }
    return !_isCancelled(generation);
  }

  static bool _isCancelled(int generation) => generation != _cancelGeneration;

  @visibleForTesting
  static Duration postWebJsSettleTimeoutForTest(Duration waitForJs) {
    return _postWebJsSettleTimeout(waitForJs);
  }

  static Duration _postWebJsSettleTimeout(Duration waitForJs) {
    final milliseconds = waitForJs.inMilliseconds.clamp(1500, 5000);
    return Duration(milliseconds: milliseconds);
  }

  @visibleForTesting
  static Duration webJsExecutionTimeoutForTest(Duration waitForJs) {
    return _webJsExecutionTimeout(waitForJs);
  }

  static Duration _webJsExecutionTimeout(Duration waitForJs) {
    final milliseconds = waitForJs.inMilliseconds.clamp(3000, 8000);
    return Duration(milliseconds: milliseconds);
  }

  @visibleForTesting
  static Duration minDomObserveDurationForTest(Duration timeout) {
    return _minDomObserveDuration(timeout);
  }

  static Duration _minDomObserveDuration(Duration timeout) {
    final milliseconds = timeout.inMilliseconds.clamp(500, 1000);
    return Duration(milliseconds: milliseconds);
  }

  static Future<List<String>> _collectPageResourceUrls(
    WebviewController controller,
  ) async {
    try {
      final result = await controller.executeScript(_resourceCollectorScript);
      final urls = _normalizeResourceUrlResult(result);
      if (urls.isNotEmpty) {
        LogHelper.debug(
          '[WebView] 捕获页面资源 ${urls.length} 个',
          module: DebugFlags.webViewKey,
        );
      }
      return urls;
    } catch (e) {
      LogHelper.debug('[WebView] 捕获页面资源失败: $e', module: DebugFlags.webViewKey);
      return const [];
    }
  }

  @visibleForTesting
  static List<String> normalizeResourceUrlResultForTest(dynamic result) {
    return _normalizeResourceUrlResult(result);
  }

  static List<String> _normalizeResourceUrlResult(dynamic result) {
    if (result == null) return const [];
    final rawItems = <dynamic>[];
    if (result is Iterable) {
      rawItems.addAll(result);
    } else {
      final normalized = _normalizeScriptResult(result);
      if (normalized == null || normalized.isEmpty) return const [];
      try {
        final decoded = json.decode(normalized);
        if (decoded is Iterable) {
          rawItems.addAll(decoded);
        } else {
          rawItems.add(normalized);
        }
      } catch (_) {
        rawItems.addAll(normalized.split(RegExp(r'[\r\n]+')));
      }
    }

    final urls = <String>[];
    final seen = <String>{};
    for (final item in rawItems) {
      final entry = _resourceEntryFromResult(item);
      final url = entry.url;
      if (url.isEmpty) continue;
      if (!_looksLikeResourceUrl(url, hint: entry.hint)) continue;
      if (seen.add(url)) urls.add(url);
      if (urls.length >= 200) break;
    }
    return urls;
  }

  static _ResourceUrlEntry _resourceEntryFromResult(dynamic item) {
    if (item is Map) {
      final url =
          _firstNonEmpty([
            item['url'],
            item['name'],
            item['src'],
            item['href'],
            item['currentSrc'],
            item['poster'],
          ]) ??
          '';
      final hint = _firstNonEmpty([
        item['initiatorType'],
        item['type'],
        item['tagName'],
        item['source'],
      ]);
      return _ResourceUrlEntry(url: url, hint: hint);
    }
    return _ResourceUrlEntry(url: item?.toString().trim() ?? '');
  }

  static String? _firstNonEmpty(Iterable<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  static bool _looksLikeResourceUrl(String url, {String? hint}) {
    final lower = url.toLowerCase();
    if (lower.startsWith('data:')) return true;
    if (!lower.startsWith('http://') &&
        !lower.startsWith('https://') &&
        !lower.startsWith('//') &&
        !lower.startsWith('/') &&
        !lower.startsWith('./') &&
        !lower.startsWith('../')) {
      return false;
    }
    if (RegExp(
      r'\.(?:m3u8|mpd|mp4|m4v|flv|webm|mkv|avi|mov|ts|jpg|jpeg|png|gif|webp|bmp|avif|svg)(?:[?#].*)?$',
      caseSensitive: false,
    ).hasMatch(lower)) {
      return true;
    }

    final hintLower = hint?.toLowerCase() ?? '';
    if (_resourceHintSuggestsMedia(hintLower) &&
        _urlContainsResourceMarker(lower)) {
      return true;
    }
    if (RegExp(
      r'([?&](?:format|type|ext|mime|media|file|url|src|source)=)(?:[^&#]*)(?:m3u8|mpd|mp4|m4v|flv|webm|jpg|jpeg|png|gif|webp|avif|image|video|audio)',
      caseSensitive: false,
    ).hasMatch(lower)) {
      return true;
    }
    return _urlContainsResourceMarker(lower) &&
        RegExp(
          r'/(?:video|vod|play|player|stream|media|hls|m3u8|mp4|image|img|manga|comic|pic|toimg)(?:[/_.-]|$|\?)',
          caseSensitive: false,
        ).hasMatch(lower);
  }

  static bool _resourceHintSuggestsMedia(String hint) {
    return hint == 'img' ||
        hint == 'image' ||
        hint == 'video' ||
        hint == 'audio' ||
        hint == 'source' ||
        hint == 'track' ||
        hint == 'css' ||
        hint == 'script' ||
        hint == 'fetch' ||
        hint == 'xmlhttprequest' ||
        hint == 'beacon';
  }

  static bool _urlContainsResourceMarker(String lower) {
    return RegExp(
      r'(m3u8|mpd|mp4|m4v|flv|webm|hls|video|vod|play|player|stream|media|image|img|manga|comic|pic|toimg|format=|mime=)',
      caseSensitive: false,
    ).hasMatch(lower);
  }

  @visibleForTesting
  static String appendResourceHintsForTest(
    String content,
    List<String> resourceUrls,
  ) {
    return _appendResourceHints(content, resourceUrls);
  }

  static String _appendResourceHints(
    String content,
    List<String> resourceUrls,
  ) {
    if (resourceUrls.isEmpty) return content;
    final sanitized = resourceUrls
        .map((url) => url.trim())
        .where((url) => url.isNotEmpty)
        .map((url) => url.replaceAll('-->', '-- >'))
        .toSet()
        .toList();
    if (sanitized.isEmpty) return content;
    return '$content\n<!--LEGADO_WEBVIEW_RESOURCES\n${sanitized.join('\n')}\n-->';
  }

  static const String _resourceCollectorScript = r'''
(function() {
  const result = [];
  const seen = new Set();
  const add = function(value, type) {
    if (!value) return;
    if (Array.isArray(value)) {
      value.forEach(function(item) { add(item, type); });
      return;
    }
    if (typeof value === 'object') {
      const text = String(value.url || value.name || value.src || value.href || '').trim();
      if (!text) return;
      const objectType = value.type || value.initiatorType || value.tagName || type;
      const key = objectType ? objectType + '\n' + text : text;
      if (seen.has(key)) return;
      seen.add(key);
      result.push(objectType ? { url: text, type: objectType } : text);
      return;
    }
    const text = String(value).trim();
    if (!text) return;
    const key = type ? type + '\n' + text : text;
    if (seen.has(key)) return;
    seen.add(key);
    result.push(type ? { url: text, type: type } : text);
  };
  const extractFromText = function(text, type) {
    if (!text) return;
    String(text)
      .replace(/\\\//g, '/')
      .replace(/\\u0026/g, '&')
      .replace(/&amp;/g, '&')
      .replace(/(?:https?:)?\/\/[^\s"'<>\\)]+|(?:\.\.?\/|\/)[A-Za-z0-9_~.%/#?&=,:;+@!-]+/g, function(url) {
        add(url, type);
        return url;
      });
  };
  const addSrcset = function(value, type) {
    if (!value) return;
    String(value).split(',').forEach(function(part) {
      const url = part.trim().split(/\s+/)[0];
      add(url, type);
    });
  };
  const attrs = [
    'src', 'href', 'poster', 'data-src', 'data-original', 'data-url',
    'data-href', 'data-cover', 'data-poster', 'content'
  ];
  document.querySelectorAll('img,video,audio,source,track,script,link,iframe,embed,object,[srcset],[data-srcset],[style],[data-src],[data-original],[data-url]').forEach(function(el) {
    const tag = (el.tagName || '').toLowerCase();
    attrs.forEach(function(attr) { add(el.getAttribute(attr), tag); });
    add(el.currentSrc, tag);
    add(el.src, tag);
    add(el.href, tag);
    add(el.poster, tag);
    addSrcset(el.getAttribute('srcset'), tag);
    addSrcset(el.getAttribute('data-srcset'), tag);
    extractFromText(el.getAttribute('style'), 'css');
  });
  document.querySelectorAll('script,style').forEach(function(el) {
    const tag = (el.tagName || '').toLowerCase();
    extractFromText(el.textContent || '', tag);
  });
  if (window.performance && performance.getEntriesByType) {
    performance.getEntriesByType('resource').forEach(function(entry) {
      if (!entry || !entry.name) return;
      add({ url: entry.name, type: entry.initiatorType || 'resource' });
    });
  }
  if (Array.isArray(window.__legadoResourceUrls)) {
    window.__legadoResourceUrls.forEach(function(entry) { add(entry, 'request'); });
  }
  return JSON.stringify(result);
})()
''';

  static const String _resourceSnifferInstallScript = r'''
(function() {
  if (window.__legadoResourceSnifferInstalled) return;
  window.__legadoResourceSnifferInstalled = true;
  var urls = window.__legadoResourceUrls = window.__legadoResourceUrls || [];
  var seen = new Set();
  var add = function(value, type) {
    if (!value) return;
    var text = '';
    try {
      if (typeof value === 'string') {
        text = value;
      } else if (value && typeof value.url === 'string') {
        text = value.url;
      } else if (value && typeof value.toString === 'function') {
        text = value.toString();
      }
    } catch (_) {}
    text = String(text || '').trim();
    if (!text || seen.has(text)) return;
    seen.add(text);
    urls.push(type ? { url: text, type: type } : text);
  };

  try {
    var nativeFetch = window.fetch;
    if (typeof nativeFetch === 'function') {
      window.fetch = function(input, init) {
        add(input, 'fetch');
        return nativeFetch.apply(this, arguments);
      };
    }
  } catch (_) {}

  try {
    var nativeOpen = XMLHttpRequest && XMLHttpRequest.prototype.open;
    if (typeof nativeOpen === 'function') {
      XMLHttpRequest.prototype.open = function(method, url) {
        add(url, 'xmlhttprequest');
        return nativeOpen.apply(this, arguments);
      };
    }
  } catch (_) {}

  try {
    var nativeSendBeacon = navigator && navigator.sendBeacon;
    if (typeof nativeSendBeacon === 'function') {
      navigator.sendBeacon = function(url, data) {
        add(url, 'beacon');
        return nativeSendBeacon.apply(this, arguments);
      };
    }
  } catch (_) {}

  try {
    var imageSrc = Object.getOwnPropertyDescriptor(Image.prototype, 'src');
    if (imageSrc && imageSrc.set) {
      Object.defineProperty(Image.prototype, 'src', {
        get: imageSrc.get,
        set: function(value) {
          add(value, 'image');
          return imageSrc.set.call(this, value);
        }
      });
    }
  } catch (_) {}
})()
''';

  @visibleForTesting
  static String wrapWebJsForTest(String script) {
    return _wrapWebJs(script);
  }

  static String _wrapWebJs(String script) {
    final invocation = _webJsInvocation(script);
    return '''
(function() {
  var key = '__legadoWebJsResult';
  var normalize = function(value) {
    if (value === undefined || value === null) return null;
    if (typeof value === 'string') return value;
    try { return JSON.stringify(value); } catch (_) { return String(value); }
  };
  window[key] = { done: false, value: null, error: null };
  try {
    var value = $invocation;
    if (value && typeof value.then === 'function') {
      value.then(function(resolved) {
        window[key] = { done: true, value: normalize(resolved), error: null };
      }).catch(function(error) {
        window[key] = {
          done: true,
          value: null,
          error: error && (error.stack || error.message) ? (error.stack || error.message) : String(error)
        };
      });
    } else {
      window[key] = { done: true, value: normalize(value), error: null };
    }
  } catch (error) {
    window[key] = {
      done: true,
      value: null,
      error: error && (error.stack || error.message) ? (error.stack || error.message) : String(error)
    };
  }
  return null;
})()
''';
  }

  static String _webJsInvocation(String script) {
    final trimmed = script.trim();
    if (trimmed.startsWith('(function') || trimmed.startsWith('function')) {
      return '($trimmed)()';
    }
    if (trimmed.contains('return')) {
      return '(function(){ $trimmed })()';
    }
    if (_looksLikeExpression(trimmed)) {
      return '(function(){ var __result = ($trimmed); return __result; })()';
    }
    return '(function(){ $trimmed; return null; })()';
  }

  static const String _webJsResultStateScript = r'''
(function() {
  var state = window.__legadoWebJsResult;
  if (!state) return JSON.stringify({ done: true, value: null, error: null });
  return JSON.stringify({
    done: !!state.done,
    value: state.value === undefined ? null : state.value,
    error: state.error === undefined ? null : state.error
  });
})()
''';

  @visibleForTesting
  static WebJsResultState decodeWebJsResultStateForTest(dynamic result) {
    return _decodeWebJsResultState(result);
  }

  static WebJsResultState _decodeWebJsResultState(dynamic result) {
    final normalized = _normalizeScriptResult(result);
    if (normalized == null || normalized.isEmpty) {
      return const WebJsResultState(done: false);
    }
    try {
      final decoded = json.decode(normalized);
      if (decoded is Map) {
        return WebJsResultState(
          done: decoded['done'] == true || decoded['done'].toString() == 'true',
          value: decoded['value']?.toString(),
          error: decoded['error']?.toString(),
        );
      }
    } catch (_) {}
    return WebJsResultState(done: true, value: normalized);
  }

  static bool _looksLikeExpression(String script) {
    if (script.contains(';')) return false;
    final lower = script.trimLeft().toLowerCase();
    return !lower.startsWith('var ') &&
        !lower.startsWith('let ') &&
        !lower.startsWith('const ') &&
        !lower.startsWith('if ') &&
        !lower.startsWith('for ') &&
        !lower.startsWith('while ');
  }

  static Future<String?> _getHtmlContent(WebviewController controller) async {
    try {
      // 通过 JavaScript 获取 HTML
      final result = await controller.executeScript(
        'document.documentElement.outerHTML',
      );

      if (result is String && result.isNotEmpty) {
        return _normalizeScriptResult(result);
      }

      // 如果 executeScript 返回 null，尝试其他方法
      final html = await controller.executeScript(
        'document.body ? document.body.innerHTML : ""',
      );

      return _normalizeScriptResult(html);
    } catch (e) {
      LogHelper.error('[WebView] 获取 HTML 失败', error: e);
      return null;
    }
  }

  static String? _normalizeScriptResult(dynamic result) {
    if (result == null) return null;
    var value = result.toString();
    if (value.length >= 2 &&
        ((value.startsWith('"') && value.endsWith('"')) ||
            (value.startsWith("'") && value.endsWith("'")))) {
      value = value.substring(1, value.length - 1);
      value = value
          .replaceAll(r'\"', '"')
          .replaceAll(r"\'", "'")
          .replaceAll(r'\n', '\n')
          .replaceAll(r'\r', '\r')
          .replaceAll(r'\t', '\t')
          .replaceAll(r'\\', '\\');
    }
    return value;
  }
}
