import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:webview_windows/webview_windows.dart';

import '../../providers/book_source_provider.dart';
import '../../utils/logger.dart';
import '../../utils/source_import_link_resolver.dart';

/// Shared by the subscription browser and rule-rendered article detail.
/// Only in-flight events are coalesced: a failed URL must remain retryable.
class BookSourceImportBridge {
  BookSourceImportBridge({
    required this.importOnline,
    required this.onImported,
    required this.onError,
  });

  factory BookSourceImportBridge.forContext(BuildContext context) {
    final provider = context.read<BookSourceProvider>();
    return BookSourceImportBridge(
      importOnline: provider.importFromOnlineLink,
      onImported: (count) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('成功导入 $count 个书源')));
      },
      onError: (error, stack) {
        LogHelper.error('[订阅源] 阅读协议书源导入失败', error: error, stackTrace: stack);
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('导入书源失败，可重试: $error')));
      },
    );
  }

  final Future<int> Function(String) importOnline;
  final void Function(int) onImported;
  final void Function(Object, StackTrace) onError;
  StreamSubscription<String>? _navigation;
  bool _busy = false;
  bool _disposed = false;

  Future<void> install(WebviewController controller) async {
    _navigation = controller.navigationIntercepted.listen(
      (url) => unawaited(importLink(url)),
    );
    await controller.setNavigationInterceptionPrefixes(const [
      'yuedu://booksource/importonline?',
      'legado://booksource/importonline?',
    ]);
    await controller.addScriptToExecuteOnDocumentCreated(script);
  }

  static Map<String, dynamic>? decodeMessage(dynamic message) {
    try {
      final data = message is String ? jsonDecode(message) : message;
      return data is Map ? Map<String, dynamic>.from(data) : null;
    } catch (_) {
      return null;
    }
  }

  void handleMessage(dynamic message) {
    final data = decodeMessage(message);
    if (data?['type'] == 'bookSourceImport' && data?['url'] is String) {
      unawaited(importLink(data!['url'] as String));
    }
  }

  Future<void> importLink(String link) async {
    if (_disposed ||
        _busy ||
        !SourceImportLinkResolver.isBookSourceImportLink(link)) {
      return;
    }
    _busy = true;
    try {
      final count = await importOnline(link);
      if (!_disposed) onImported(count);
    } catch (error, stack) {
      if (!_disposed) onError(error, stack);
    } finally {
      _busy = false;
    }
    // Never stop/goBack: native interception and preventDefault keep the page.
  }

  void dispose() {
    _disposed = true;
    unawaited(_navigation?.cancel());
    _navigation = null;
  }

  /// DOM support for literal onclick/data attributes and encoded wrapper URLs.
  /// Native interception additionally covers computed JS redirects/window.open;
  /// location methods are browser-owned and cannot reliably be monkey-patched.
  static const script = r'''
(() => {
  if (window.__legadoBookSourceImportBridge) return;
  window.__legadoBookSourceImportBridge = true;
  const pattern = /(?:yuedu|legado):\/\/booksource\/importonline\?[^\s"'<>]+/i;
  const extract = (value) => {
    if (typeof value !== 'string') return '';
    for (let i = 0; i < 3; i++) {
      const match = value.match(pattern);
      if (match) return match[0];
      try {
        const next = decodeURIComponent(value);
        if (next === value) break;
        value = next;
      } catch (_) { break; }
    }
    return '';
  };
  const intercept = (value, event) => {
    const url = extract(value);
    if (!url) return false;
    try {
      window.chrome.webview.postMessage(JSON.stringify({type:'bookSourceImport', url}));
      event.preventDefault();
      event.stopImmediatePropagation();
      return true;
    } catch (_) { return false; }
  };
  document.addEventListener('click', (event) => {
    const node = event.target && event.target.closest
      ? event.target.closest('a[href], button, [role="button"], [data-url], [data-href], [onclick]')
      : null;
    if (!node || event.defaultPrevented) return;
    for (const value of [node.href, node.action,
        ...['href','action','data-url','data-href','onclick'].map(n => node.getAttribute(n))]) {
      if (intercept(value, event)) return;
    }
  }, true);
  document.addEventListener('submit', (event) => {
    const form = event.target;
    intercept(form && form.action, event);
  }, true);
})();
''';
}
