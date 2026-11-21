import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../data/dao/cache_dao.dart';

class SourceInfoMapStore {
  SourceInfoMapStore._();

  static final Map<String, Map<String, String>> _mapsBySourceUrl = {};
  static final Map<String, Map<String, String>> _mapsByHost = {};
  static CacheDao? _cacheDao;

  static String cacheKey(String sourceUrl) {
    final hash = md5.convert(utf8.encode(sourceUrl)).toString();
    return 'source_info_map_$hash';
  }

  static void attachCacheDao(CacheDao cacheDao) {
    _cacheDao = cacheDao;
  }

  /// Release the database handle when a short-lived test or profile database closes.
  static void detachCacheDao(CacheDao cacheDao) {
    if (identical(_cacheDao, cacheDao)) _cacheDao = null;
  }

  static Future<Map<String, String>> load(
    CacheDao cacheDao,
    String sourceUrl,
  ) async {
    attachCacheDao(cacheDao);
    final raw = await cacheDao.getCacheValue(cacheKey(sourceUrl));
    final infoMap = parseInfoMap(raw);
    saveInMemory(sourceUrl, infoMap, persist: false);
    return infoMap;
  }

  static Future<void> save(
    CacheDao cacheDao,
    String sourceUrl,
    Map<String, String> infoMap,
  ) async {
    attachCacheDao(cacheDao);
    final clean = _cleanInfoMap(infoMap);
    saveInMemory(sourceUrl, clean, persist: false);
    if (clean.isEmpty) {
      await cacheDao.deleteCache(cacheKey(sourceUrl));
      return;
    }
    await cacheDao.saveCache(cacheKey(sourceUrl), json.encode(clean), 0);
  }

  static void saveInMemory(
    String sourceUrl,
    Map<String, String> infoMap, {
    bool persist = true,
  }) {
    final cleanSourceUrl = sourceUrl.trim();
    final host = _normalizeHost(cleanSourceUrl);
    final clean = _cleanInfoMap(infoMap);

    if (cleanSourceUrl.isEmpty && host.isEmpty) return;

    if (clean.isEmpty) {
      if (cleanSourceUrl.isNotEmpty) _mapsBySourceUrl.remove(cleanSourceUrl);
      if (host.isNotEmpty) _mapsByHost.remove(host);
    } else {
      if (cleanSourceUrl.isNotEmpty) _mapsBySourceUrl[cleanSourceUrl] = clean;
      if (host.isNotEmpty) _mapsByHost[host] = clean;
    }

    final cacheDao = _cacheDao;
    if (persist && cacheDao != null && cleanSourceUrl.isNotEmpty) {
      unawaited(save(cacheDao, cleanSourceUrl, clean));
    }
  }

  static Map<String, String> infoMapForSourceUrl(String sourceUrl) {
    final cleanSourceUrl = sourceUrl.trim();
    final direct = _mapsBySourceUrl[cleanSourceUrl];
    if (direct != null) return Map<String, String>.from(direct);
    return infoMapForUrl(sourceUrl);
  }

  static Map<String, String> infoMapForUrl(String url) {
    final host = _normalizeHost(url);
    if (host.isEmpty) return {};

    final exact = _mapsByHost[host];
    if (exact != null) return Map<String, String>.from(exact);

    for (final entry in _mapsByHost.entries) {
      if (host.endsWith('.${entry.key}')) {
        return Map<String, String>.from(entry.value);
      }
    }
    return {};
  }

  static Map<String, String> parseInfoMap(Object? value) {
    if (value == null) return {};
    if (value is Map) {
      return _cleanInfoMap(
        value.map((key, item) => MapEntry(key.toString(), item.toString())),
      );
    }

    final raw = value.toString().trim();
    if (raw.isEmpty || raw == 'null') return {};
    try {
      final decoded = json.decode(raw);
      if (decoded is Map) {
        return _cleanInfoMap(
          decoded.map(
            (key, item) => MapEntry(key.toString(), item?.toString() ?? ''),
          ),
        );
      }
    } catch (_) {}
    return {};
  }

  static void replaceAll(Map<String, Map<String, String>> mapsBySourceUrl) {
    _mapsBySourceUrl.clear();
    _mapsByHost.clear();
    for (final entry in mapsBySourceUrl.entries) {
      saveInMemory(entry.key, entry.value, persist: false);
    }
  }

  static Map<String, String> _cleanInfoMap(Map<String, String> infoMap) {
    final clean = <String, String>{};
    for (final entry in infoMap.entries) {
      final key = entry.key.trim();
      if (key.isEmpty) continue;
      clean[key] = entry.value.trim();
    }
    return clean;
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
