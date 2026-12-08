import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../analyzer/js_object_parser.dart';
import '../data/dao/cache_dao.dart';
import 'source_cookie_store.dart';

class SourceLoginHeaderStore {
  SourceLoginHeaderStore._();

  static final Map<String, Map<String, String>> _headersBySourceUrl = {};
  static final Map<String, Map<String, String>> _headersByHost = {};

  static String cacheKey(String sourceUrl) {
    final hash = md5.convert(utf8.encode(sourceUrl)).toString();
    return 'login_header_$hash';
  }

  static Future<Map<String, String>> load(
    CacheDao cacheDao,
    String sourceUrl, {
    CookieAccess? cookieAccess,
  }) async {
    final access = cookieAccess ?? SourceCookieStore.capture();
    final raw = await cacheDao.getCacheValue(cacheKey(sourceUrl));
    final headers = parseHeaders(raw);
    if (access.isActive) {
      saveInMemory(sourceUrl, headers, cookieAccess: access);
    }
    return headers;
  }

  static Future<void> save(
    CacheDao cacheDao,
    String sourceUrl,
    Object? value,
  ) async {
    final headers = parseHeaders(value);
    saveInMemory(sourceUrl, headers);
    if (headers.isEmpty) {
      await cacheDao.deleteCache(cacheKey(sourceUrl));
      return;
    }
    await cacheDao.saveCache(cacheKey(sourceUrl), json.encode(headers), 0);
  }

  static Future<void> delete(CacheDao cacheDao, String sourceUrl) async {
    saveInMemory(sourceUrl, const {});
    await cacheDao.deleteCache(cacheKey(sourceUrl));
  }

  static void saveInMemory(
    String sourceUrl,
    Map<String, String> headers, {
    CookieAccess? cookieAccess,
  }) {
    final access = cookieAccess ?? SourceCookieStore.capture();
    if (!access.isActive) return;
    final clean = _cleanHeaders(headers);
    final cleanSourceUrl = sourceUrl.trim();
    final host = _normalizeHost(sourceUrl);
    if (clean.isEmpty) {
      _headersBySourceUrl.remove(cleanSourceUrl);
      if (host.isNotEmpty) _headersByHost.remove(host);
      access.remove(sourceUrl);
      return;
    }

    _headersBySourceUrl[cleanSourceUrl] = clean;
    if (host.isNotEmpty) _headersByHost[host] = clean;
    _syncCookie(sourceUrl, clean, access);
  }

  static Map<String, String> headersForSourceUrl(String sourceUrl) {
    return Map<String, String>.from(
      _headersBySourceUrl[sourceUrl.trim()] ?? const {},
    );
  }

  static Map<String, String> headersForUrl(String url) {
    final host = _normalizeHost(url);
    if (host.isEmpty) return {};

    final exact = _headersByHost[host];
    if (exact != null) return Map<String, String>.from(exact);

    for (final entry in _headersByHost.entries) {
      if (host.endsWith('.${entry.key}')) {
        return Map<String, String>.from(entry.value);
      }
    }
    return {};
  }

  static Map<String, String> parseHeaders(Object? value) {
    if (value == null) return {};
    if (value is Map) {
      return _cleanHeaders(
        value.map((key, item) => MapEntry(key.toString(), item.toString())),
      );
    }

    final raw = value.toString().trim();
    if (raw.isEmpty || raw == 'null') return {};

    try {
      final decoded = json.decode(raw);
      if (decoded is Map) {
        return _cleanHeaders(
          decoded.map(
            (key, item) => MapEntry(key.toString(), item?.toString() ?? ''),
          ),
        );
      }
    } catch (_) {
      // Try the permissive JS object parser below.
    }

    if (raw.startsWith('{')) {
      try {
        final parsed = JsObjectParser.parse(raw);
        if (parsed is Map) {
          return _cleanHeaders(
            parsed.map(
              (key, item) => MapEntry(key.toString(), item?.toString() ?? ''),
            ),
          );
        }
      } catch (_) {
        // Fall back to plain header text parsing.
      }
    }

    final headers = <String, String>{};
    for (final line in raw.split(RegExp(r'[\r\n]+'))) {
      final index = line.indexOf(':');
      if (index <= 0) continue;
      headers[line.substring(0, index).trim()] = line
          .substring(index + 1)
          .trim();
    }
    return _cleanHeaders(headers);
  }

  static void replaceAll(Map<String, Map<String, String>> headersBySourceUrl) {
    _headersBySourceUrl.clear();
    _headersByHost.clear();
    for (final entry in headersBySourceUrl.entries) {
      saveInMemory(entry.key, entry.value);
    }
  }

  static Map<String, String> _cleanHeaders(Map<String, String> headers) {
    final clean = <String, String>{};
    for (final entry in headers.entries) {
      final key = entry.key.trim();
      final value = entry.value.trim();
      if (key.isEmpty || value.isEmpty || value == 'null') continue;
      clean[key] = value;
    }
    return clean;
  }

  static void _syncCookie(
    String sourceUrl,
    Map<String, String> headers,
    CookieAccess cookieAccess,
  ) {
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == 'cookie') {
        cookieAccess.save(sourceUrl, entry.value);
        return;
      }
    }
  }

  static String _normalizeHost(String value) {
    var text = value.trim().toLowerCase();
    if (text.isEmpty) return '';
    final uri = Uri.tryParse(text);
    if (uri != null && uri.host.isNotEmpty) text = uri.host;
    while (text.startsWith('.')) {
      text = text.substring(1);
    }
    final portIndex = text.indexOf(':');
    if (portIndex > 0) text = text.substring(0, portIndex);
    return text;
  }
}
