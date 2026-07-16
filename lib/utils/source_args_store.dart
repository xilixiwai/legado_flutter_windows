import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../data/dao/cache_dao.dart';

class SourceArgsStore {
  SourceArgsStore._();

  static final Map<String, Map<String, String>> _argsBySourceUrl = {};
  static final Map<String, Map<String, String>> _argsByHost = {};
  static CacheDao? _cacheDao;

  static String cacheKey(String sourceUrl) {
    final hash = md5.convert(utf8.encode(sourceUrl)).toString();
    return 'source_args_$hash';
  }

  static void attachCacheDao(CacheDao cacheDao) {
    _cacheDao = cacheDao;
  }

  static Future<Map<String, String>> load(
    CacheDao cacheDao,
    String sourceUrl,
  ) async {
    attachCacheDao(cacheDao);
    final raw = await cacheDao.getCacheValue(cacheKey(sourceUrl));
    final args = parseArgs(raw);
    saveInMemory(sourceUrl, args, persist: false);
    return args;
  }

  static Future<void> save(
    CacheDao cacheDao,
    String sourceUrl,
    Map<String, String> args,
  ) async {
    attachCacheDao(cacheDao);
    final clean = _cleanArgs(args);
    saveInMemory(sourceUrl, clean, persist: false);
    if (clean.isEmpty) {
      await cacheDao.deleteCache(cacheKey(sourceUrl));
      return;
    }
    await cacheDao.saveCache(cacheKey(sourceUrl), json.encode(clean), 0);
  }

  static void saveInMemory(
    String sourceUrl,
    Map<String, String> args, {
    bool persist = true,
  }) {
    final cleanSourceUrl = sourceUrl.trim();
    final host = _normalizeHost(cleanSourceUrl);
    final clean = _cleanArgs(args);

    if (cleanSourceUrl.isEmpty && host.isEmpty) return;

    if (clean.isEmpty) {
      if (cleanSourceUrl.isNotEmpty) _argsBySourceUrl.remove(cleanSourceUrl);
      if (host.isNotEmpty) _argsByHost.remove(host);
    } else {
      if (cleanSourceUrl.isNotEmpty) _argsBySourceUrl[cleanSourceUrl] = clean;
      if (host.isNotEmpty) _argsByHost[host] = clean;
    }

    final cacheDao = _cacheDao;
    if (persist && cacheDao != null && cleanSourceUrl.isNotEmpty) {
      unawaited(save(cacheDao, cleanSourceUrl, clean));
    }
  }

  static Map<String, String> argsForSourceUrl(String sourceUrl) {
    final cleanSourceUrl = sourceUrl.trim();
    final direct = _argsBySourceUrl[cleanSourceUrl];
    if (direct != null) return Map<String, String>.from(direct);
    return argsForUrl(sourceUrl);
  }

  static Map<String, String> argsForUrl(String url) {
    final host = _normalizeHost(url);
    if (host.isEmpty) return {};

    final exact = _argsByHost[host];
    if (exact != null) return Map<String, String>.from(exact);

    for (final entry in _argsByHost.entries) {
      if (host.endsWith('.${entry.key}')) {
        return Map<String, String>.from(entry.value);
      }
    }
    return {};
  }

  static Map<String, String> parseArgs(Object? value) {
    if (value == null) return {};
    if (value is Map) {
      return _cleanArgs(
        value.map((key, item) => MapEntry(key.toString(), item.toString())),
      );
    }

    final raw = value.toString().trim();
    if (raw.isEmpty || raw == 'null') return {};
    try {
      final decoded = json.decode(raw);
      if (decoded is Map) {
        return _cleanArgs(
          decoded.map(
            (key, item) => MapEntry(key.toString(), item?.toString() ?? ''),
          ),
        );
      }
    } catch (_) {}
    return {};
  }

  static void replaceAll(Map<String, Map<String, String>> argsBySourceUrl) {
    _argsBySourceUrl.clear();
    _argsByHost.clear();
    for (final entry in argsBySourceUrl.entries) {
      saveInMemory(entry.key, entry.value, persist: false);
    }
  }

  static Map<String, String> _cleanArgs(Map<String, String> args) {
    final clean = <String, String>{};
    for (final entry in args.entries) {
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
