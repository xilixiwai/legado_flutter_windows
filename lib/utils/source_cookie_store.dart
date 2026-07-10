import 'dart:async';

import 'logger.dart';

typedef SourceCookieSave = Future<void> Function(String host, String cookie);
typedef SourceCookieDelete = Future<void> Function(String host);

class SourceCookieStore {
  SourceCookieStore._();

  static final Map<String, String> _cookiesByHost = {};
  static SourceCookieSave? _persistSave;
  static SourceCookieDelete? _persistDelete;

  static void attachPersistence({
    SourceCookieSave? save,
    SourceCookieDelete? delete,
  }) {
    _persistSave = save;
    _persistDelete = delete;
  }

  static void clearPersistence() {
    _persistSave = null;
    _persistDelete = null;
  }

  static void replaceAll(Map<String, String> cookies) {
    _cookiesByHost
      ..clear()
      ..addAll(
        cookies.map((host, cookie) {
          return MapEntry(_normalizeHost(host), cookie.trim());
        })..removeWhere((host, cookie) => host.isEmpty || cookie.isEmpty),
      );
  }

  static void save(String host, String cookie, {bool persist = true}) {
    final cleanHost = _normalizeHost(host);
    final cleanCookie = cookie.trim();
    if (cleanHost.isEmpty) return;
    if (cleanCookie.isEmpty) {
      remove(cleanHost, persist: persist);
      return;
    }
    _cookiesByHost[cleanHost] = cleanCookie;
    if (persist) {
      _persistCookie(cleanHost, cleanCookie);
    }
  }

  static void remove(String host, {bool persist = true}) {
    final cleanHost = _normalizeHost(host);
    if (cleanHost.isEmpty) return;
    _cookiesByHost.remove(cleanHost);
    if (persist) {
      _deleteCookie(cleanHost);
    }
  }

  static String? cookieForUrl(String url) {
    final uri = Uri.tryParse(url);
    final host = _normalizeHost(uri?.host ?? '');
    if (host.isEmpty) return null;

    final exact = _cookiesByHost[host];
    if (exact != null && exact.isNotEmpty) return exact;

    for (final entry in _cookiesByHost.entries) {
      if (host.endsWith('.${entry.key}')) {
        return entry.value;
      }
    }
    return null;
  }

  static String getCookie(String url, [String? key]) {
    final cookie = cookieForUrl(url) ?? '';
    final cleanKey = key?.trim();
    if (cleanKey == null || cleanKey.isEmpty) return cookie;
    return _parseCookie(cookie)[cleanKey] ?? '';
  }

  static void putCookie(String url, String key, String value) {
    final cleanKey = key.trim();
    if (cleanKey.isEmpty) return;
    final uri = Uri.tryParse(url);
    final host = _normalizeHost(uri?.host ?? url);
    if (host.isEmpty) return;

    final cookies = _parseCookie(cookieForUrl(url) ?? '');
    final cleanValue = value.trim();
    if (cleanValue.isEmpty) {
      cookies.remove(cleanKey);
    } else {
      cookies[cleanKey] = cleanValue;
    }
    final formatted = _formatCookie(cookies);
    if (formatted.isEmpty) {
      remove(host);
    } else {
      save(host, formatted);
    }
  }

  static void _persistCookie(String host, String cookie) {
    final persistSave = _persistSave;
    if (persistSave == null) return;
    unawaited(
      persistSave(host, cookie).catchError((Object e) {
        LogHelper.warning('[SourceCookieStore] 持久化 Cookie 失败: $host', error: e);
      }),
    );
  }

  static void _deleteCookie(String host) {
    final persistDelete = _persistDelete;
    if (persistDelete == null) return;
    unawaited(
      persistDelete(host).catchError((Object e) {
        LogHelper.warning(
          '[SourceCookieStore] 删除持久化 Cookie 失败: $host',
          error: e,
        );
      }),
    );
  }

  static Map<String, String> _parseCookie(String cookie) {
    final result = <String, String>{};
    for (final part in cookie.split(';')) {
      final trimmed = part.trim();
      if (trimmed.isEmpty) continue;
      final index = trimmed.indexOf('=');
      if (index <= 0) continue;
      result[trimmed.substring(0, index).trim()] = trimmed
          .substring(index + 1)
          .trim();
    }
    return result;
  }

  static String _formatCookie(Map<String, String> cookies) {
    return cookies.entries
        .where((entry) => entry.key.trim().isNotEmpty)
        .map((entry) => '${entry.key.trim()}=${entry.value.trim()}')
        .join('; ');
  }

  static String _normalizeHost(String host) {
    var value = host.trim().toLowerCase();
    if (value.startsWith('http://') || value.startsWith('https://')) {
      value = Uri.tryParse(value)?.host ?? value;
    }
    while (value.startsWith('.')) {
      value = value.substring(1);
    }
    final portIndex = value.indexOf(':');
    if (portIndex > 0) value = value.substring(0, portIndex);
    return value;
  }
}
