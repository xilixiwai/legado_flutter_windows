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

/// 无头 WebView 加载器
/// 用于加载 JS 动态生成的内容
class WebViewLoader {
  /// 尝试使用 WebView 加载页面，失败时返回错误信息
  ///
  /// [url] - 要加载的 URL
  /// [timeout] - 超时时间（默认 30 秒）
  /// [waitForJs] - 等待 JS 执行的时间（默认 2 秒）
  static Future<WebViewLoadResult> tryLoad(
    String url, {
    String? webJs,
    Map<String, String>? headers,
    Duration timeout = const Duration(seconds: 30),
    Duration waitForJs = const Duration(seconds: 2),
  }) async {
    try {
      final html = await load(
        url,
        webJs: webJs,
        headers: headers,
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
    Duration timeout = const Duration(seconds: 30),
    Duration waitForJs = const Duration(seconds: 2),
  }) async {
    WebviewController? controller;

    try {
      LogHelper.info('[WebView] 开始加载: $url');

      // 创建 WebView 控制器
      controller = WebviewController();
      await controller.initialize();
      await _configureController(controller, headers);

      // 加载 URL
      await controller.loadUrl(url);

      // 等待页面加载完成
      await Future.delayed(waitForJs);
      await _syncCookies(controller, url);

      // 获取 HTML 内容
      final html = await _waitForStableHtml(controller, url, timeout: timeout);

      final webJsResult = await _executeWebJs(controller, webJs);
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
        );
        if (domHtml != null && domHtml.isNotEmpty) {
          effectiveHtml = domHtml;
          LogHelper.info('[WebView] webJs 后 DOM 已稳定，长度: ${domHtml.length}');
        }
      }

      final resourceHints = await _collectPageResourceUrls(controller);
      if (effectiveHtml != null && effectiveHtml.isNotEmpty) {
        LogHelper.info('[WebView] 获取 HTML 成功，长度: ${effectiveHtml.length}');
      } else {
        LogHelper.warning('[WebView] 获取 HTML 失败或为空');
      }

      return effectiveHtml == null
          ? null
          : _appendResourceHints(effectiveHtml, resourceHints);
    } catch (e, stackTrace) {
      LogHelper.error('[WebView] 加载失败: $url', error: e, stackTrace: stackTrace);
      return null;
    } finally {
      // 清理资源
      try {
        controller?.dispose();
      } catch (_) {}
    }
  }

  /// 获取 WebView 中的 HTML 内容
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

  static Future<String?> _waitForStableHtml(
    WebviewController controller,
    String url, {
    required Duration timeout,
  }) async {
    final deadline = DateTime.now().add(timeout);
    String? lastHtml;
    var challengeSeen = false;
    var attempt = 0;

    while (DateTime.now().isBefore(deadline)) {
      attempt++;
      await _syncCookies(controller, url);

      final html = await _getHtmlContent(controller);
      if (html != null && html.isNotEmpty) {
        lastHtml = html;
        final challenge = await _isChallengePage(controller, html);
        if (challenge && _hasUsablePageContent(html)) {
          LogHelper.info('[WebView] 检测到正文DOM，提前结束安全验证等待: $url');
          return html;
        }
        if (!challenge) {
          if (challengeSeen) {
            LogHelper.info('[WebView] 安全验证完成: $url');
          }
          return html;
        }
        challengeSeen = true;
        LogHelper.info('[WebView] 检测到安全验证页，继续等待: $attempt');
      }

      await Future.delayed(const Duration(seconds: 1));
    }

    if (challengeSeen) {
      LogHelper.warning('[WebView] 安全验证等待超时，返回最后 HTML: $url');
    }
    return lastHtml;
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
      SourceCookieStore.save(host, cookie);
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
    String? webJs,
  ) async {
    final script = webJs?.trim();
    if (script == null || script.isEmpty) {
      return const _WebJsExecutionResult(executed: false);
    }

    try {
      final result = await controller.executeScript(_wrapWebJs(script));
      final value = _normalizeScriptResult(result);
      if (value == null ||
          value.isEmpty ||
          value == 'null' ||
          value == 'undefined') {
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

  static Future<String?> _waitForDomSettledAfterWebJs(
    WebviewController controller,
    String url, {
    required Duration timeout,
  }) async {
    final deadline = DateTime.now().add(timeout);
    final minObserveUntil = DateTime.now().add(_minDomObserveDuration(timeout));
    String? lastHtml;
    String? latestHtml;
    var stableSamples = 0;

    while (DateTime.now().isBefore(deadline)) {
      await Future.delayed(const Duration(milliseconds: 250));
      await _syncCookies(controller, url);

      final html = await _getHtmlContent(controller);
      if (html == null || html.isEmpty) continue;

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

  @visibleForTesting
  static Duration postWebJsSettleTimeoutForTest(Duration waitForJs) {
    return _postWebJsSettleTimeout(waitForJs);
  }

  static Duration _postWebJsSettleTimeout(Duration waitForJs) {
    final milliseconds = waitForJs.inMilliseconds.clamp(1500, 5000);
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
      final url = item?.toString().trim() ?? '';
      if (url.isEmpty) continue;
      if (!_looksLikeResourceUrl(url)) continue;
      if (seen.add(url)) urls.add(url);
      if (urls.length >= 200) break;
    }
    return urls;
  }

  static bool _looksLikeResourceUrl(String url) {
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
    return RegExp(
      r'\.(?:m3u8|mpd|mp4|m4v|flv|webm|mkv|avi|mov|ts|jpg|jpeg|png|gif|webp|bmp|avif|svg)(?:[?#].*)?$',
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
  const result = new Set();
  const add = function(value) {
    if (!value) return;
    if (Array.isArray(value)) {
      value.forEach(add);
      return;
    }
    const text = String(value).trim();
    if (text) result.add(text);
  };
  const attrs = ['src', 'href', 'poster', 'data-src', 'data-original', 'data-url'];
  document.querySelectorAll('img,video,audio,source,track,script,link,iframe,embed,object,[data-src],[data-original],[data-url]').forEach(function(el) {
    attrs.forEach(function(attr) { add(el.getAttribute(attr)); });
    add(el.currentSrc);
    add(el.src);
    add(el.href);
    add(el.poster);
  });
  if (window.performance && performance.getEntriesByType) {
    performance.getEntriesByType('resource').forEach(function(entry) {
      add(entry && entry.name);
    });
  }
  return Array.from(result);
})()
''';

  static String _wrapWebJs(String script) {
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
