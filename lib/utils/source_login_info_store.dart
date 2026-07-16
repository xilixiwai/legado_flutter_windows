import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../data/dao/cache_dao.dart';

class SourceLoginInfoStore {
  SourceLoginInfoStore._();

  static String cacheKey(String sourceUrl) {
    final hash = md5.convert(utf8.encode(sourceUrl)).toString();
    return 'login_info_$hash';
  }

  static Future<Map<String, String>> load(
    CacheDao cacheDao,
    String sourceUrl,
  ) async {
    final raw = await cacheDao.getCacheValue(cacheKey(sourceUrl));
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = json.decode(raw);
      if (decoded is! Map) return {};
      return decoded.map(
        (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
      );
    } catch (_) {
      return {};
    }
  }

  static Future<void> save(
    CacheDao cacheDao,
    String sourceUrl,
    Map<String, String> info,
  ) async {
    final clean = Map<String, String>.from(info)
      ..removeWhere((key, value) => key.trim().isEmpty);
    if (clean.isEmpty) {
      await cacheDao.deleteCache(cacheKey(sourceUrl));
      return;
    }
    await cacheDao.saveCache(cacheKey(sourceUrl), json.encode(clean), 0);
  }
}
