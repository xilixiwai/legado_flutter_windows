import 'dart:async';
import 'package:webview_windows/webview_windows.dart';
import '../utils/logger.dart';

/// WebView 加载结果
class WebViewLoadResult {
  final bool success;
  final String? html;
  final String? error;

  WebViewLoadResult({required this.success, this.html, this.error});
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
    Duration timeout = const Duration(seconds: 30),
    Duration waitForJs = const Duration(seconds: 2),
  }) async {
    try {
      final html = await load(url, timeout: timeout, waitForJs: waitForJs);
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
    Duration timeout = const Duration(seconds: 30),
    Duration waitForJs = const Duration(seconds: 2),
  }) async {
    WebviewController? controller;

    try {
      LogHelper.info('[WebView] 开始加载: $url');

      // 创建 WebView 控制器
      controller = WebviewController();
      await controller.initialize();

      // 加载 URL
      await controller.loadUrl(url);

      // 等待页面加载完成
      await Future.delayed(waitForJs);

      // 获取 HTML 内容
      final html = await _getHtmlContent(controller);

      if (html != null && html.isNotEmpty) {
        LogHelper.info('[WebView] 获取 HTML 成功，长度: ${html.length}');
      } else {
        LogHelper.warning('[WebView] 获取 HTML 失败或为空');
      }

      return html;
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
  static Future<String?> _getHtmlContent(WebviewController controller) async {
    try {
      // 通过 JavaScript 获取 HTML
      final result = await controller.executeScript(
        'document.documentElement.outerHTML',
      );

      if (result is String && result.isNotEmpty) {
        return result;
      }

      // 如果 executeScript 返回 null，尝试其他方法
      final html = await controller.executeScript(
        'document.body ? document.body.innerHTML : ""',
      );

      return html?.toString();
    } catch (e) {
      LogHelper.error('[WebView] 获取 HTML 失败', error: e);
      return null;
    }
  }
}
