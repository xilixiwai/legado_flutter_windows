import 'dart:async';

import 'logger.dart';

typedef SourceCookieSave = Future<void> Function(String host, String cookie);
typedef SourceCookieDelete = Future<void> Function(String host);

/// A revocable Cookie owner. Capturing this handle never follows a later scope.
class CookieAccess {
  CookieAccess._({
    this.owner,
    SourceCookieSave? save,
    SourceCookieDelete? delete,
  }) : _persistSave = save,
       _persistDelete = delete;

  final Object? owner;
  final Map<String, String> _cookiesByHost = {};
  final SourceCookieSave? _persistSave;
  final SourceCookieDelete? _persistDelete;
  bool _isActive = true;

  bool get isActive => _isActive;

  void revoke() {
    _isActive = false;
    _cookiesByHost.clear();
  }

  void replaceAll(Map<String, String> cookies) {
    if (!isActive) return;
    _cookiesByHost
      ..clear()
      ..addAll(
        cookies.map((host, cookie) {
          return MapEntry(_normalizeHost(host), cookie.trim());
        })..removeWhere((host, cookie) => host.isEmpty || cookie.isEmpty),
      );
  }

  void save(String host, String cookie, {bool persist = true}) {
    if (!isActive) return;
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

  /// Combines two Cookie header values, with [second] winning per name.
  ///
  /// Duplicate names collapse to one entry.
  static String mergeCookieStrings(String? first, String? second) {
    final merged = _parseCookie(first ?? '')
      ..addAll(_parseCookie(second ?? ''));
    return merged.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join('; ');
  }

  /// Folds [cookie] into whatever is already stored for [host].
  ///
  /// Cookies observed in a browser jar are a *subset* view, not the whole
  /// truth: a freshly created headless WebView only knows the cookies the site
  /// just set, so writing that view back with [save] deletes everything it
  /// happens not to contain — a source's login session above all. Merging can
  /// only ever keep more than it had, so it is the right default for anything
  /// syncing observed cookies back into the store.
  ///
  /// Values from [cookie] win per name, since they are the newer observation.
  /// Duplicate names collapse, which also repairs entries recorded before this
  /// existed: a browser may legitimately report one name several times under
  /// different domain or path scopes.
  void merge(String host, String cookie, {bool persist = true}) {
    if (!isActive) return;
    final cleanHost = _normalizeHost(host);
    if (cleanHost.isEmpty) return;
    if (_parseCookie(cookie).isEmpty) return;

    final rendered = mergeCookieStrings(_cookiesByHost[cleanHost], cookie);
    if (rendered.isEmpty) return;

    _cookiesByHost[cleanHost] = rendered;
    if (persist) {
      _persistCookie(cleanHost, rendered);
    }
  }

  void remove(String host, {bool persist = true}) {
    if (!isActive) return;
    final cleanHost = _normalizeHost(host);
    if (cleanHost.isEmpty) return;
    _cookiesByHost.remove(cleanHost);
    if (persist) {
      _deleteCookie(cleanHost);
    }
  }

  String? cookieForUrl(String url) {
    if (!isActive) return null;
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

  String getCookie(String url, [String? key]) {
    final cookie = cookieForUrl(url) ?? '';
    final cleanKey = key?.trim();
    if (cleanKey == null || cleanKey.isEmpty) return cookie;
    return _parseCookie(cookie)[cleanKey] ?? '';
  }

  void putCookie(String url, String key, String value) {
    if (!isActive) return;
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

  void _persistCookie(String host, String cookie) {
    final persistSave = _persistSave;
    if (persistSave == null) return;
    unawaited(
      persistSave(host, cookie).catchError((Object e) {
        LogHelper.warning('[SourceCookieStore] 持久化 Cookie 失败: $host', error: e);
      }),
    );
  }

  void _deleteCookie(String host) {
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

/// Synchronous callers use the active owner; async work must capture it first.
class SourceCookieStore {
  SourceCookieStore._();

  static CookieAccess _current = CookieAccess._();

  static CookieAccess capture() => _current;

  /// A fresh handle is also a fresh generation, even for the same database.
  static CookieAccess activate({
    required Object owner,
    SourceCookieSave? save,
    SourceCookieDelete? delete,
  }) {
    _current.revoke();
    return _current = CookieAccess._(owner: owner, save: save, delete: delete);
  }

  /// During a switch there is no database-backed owner to write to.
  static void reset() {
    _current.revoke();
    _current = CookieAccess._();
  }

  /// DAO instances capture once, so an old DAO cannot sync a new owner's table.
  /// Standalone stores without a database owner retain their existing behavior.
  static CookieAccess? forOwner(Object owner) =>
      _current.owner == null || identical(_current.owner, owner)
      ? _current
      : null;

  static void attachPersistence({
    SourceCookieSave? save,
    SourceCookieDelete? delete,
  }) {
    final cookies = Map<String, String>.of(_current._cookiesByHost);
    _current.revoke();
    _current = CookieAccess._(save: save, delete: delete)..replaceAll(cookies);
  }

  static void clearPersistence() => attachPersistence();

  static void replaceAll(Map<String, String> cookies) =>
      _current.replaceAll(cookies);

  static void save(String host, String cookie, {bool persist = true}) =>
      _current.save(host, cookie, persist: persist);

  static String mergeCookieStrings(String? first, String? second) =>
      CookieAccess.mergeCookieStrings(first, second);

  static void merge(String host, String cookie, {bool persist = true}) =>
      _current.merge(host, cookie, persist: persist);

  static void remove(String host, {bool persist = true}) =>
      _current.remove(host, persist: persist);

  static String? cookieForUrl(String url) => _current.cookieForUrl(url);

  static String getCookie(String url, [String? key]) =>
      _current.getCookie(url, key);

  static void putCookie(String url, String key, String value) =>
      _current.putCookie(url, key, value);
}
