import 'dart:async';

import '../data/dao/book_source_dao.dart';
import 'logger.dart';
import 'source_variable_utils.dart';

class SourceVariableStore {
  SourceVariableStore._();

  static final Map<String, String?> _variablesBySourceUrl = {};
  static final Map<String, String?> _variablesByHost = {};
  static BookSourceDao? _dao;

  static void attachDao(BookSourceDao dao) {
    _dao = dao;
  }

  static void saveInMemory(
    String sourceUrl,
    String? variable, {
    bool persist = false,
  }) {
    final cleanSourceUrl = sourceUrl.trim();
    final host = _normalizeHost(cleanSourceUrl);
    final cleanVariable = _normalizeVariable(variable);
    if (cleanSourceUrl.isEmpty && host.isEmpty) return;

    if (cleanVariable == null) {
      if (cleanSourceUrl.isNotEmpty) {
        _variablesBySourceUrl.remove(cleanSourceUrl);
      }
      if (host.isNotEmpty) {
        _variablesByHost.remove(host);
      }
    } else {
      if (cleanSourceUrl.isNotEmpty) {
        _variablesBySourceUrl[cleanSourceUrl] = cleanVariable;
      }
      if (host.isNotEmpty) {
        _variablesByHost[host] = cleanVariable;
      }
    }

    if (persist && cleanSourceUrl.isNotEmpty) {
      final dao = _dao;
      if (dao != null) {
        unawaited(
          dao
              .updateBookSourceVariable(cleanSourceUrl, cleanVariable)
              .catchError((Object e) {
                LogHelper.warning(
                  '[SourceVariableStore] 持久化书源变量失败: $cleanSourceUrl',
                  error: e,
                );
              }),
        );
      }
    }
  }

  static String? mergeInMemory(
    String sourceUrl,
    Map<String, String> updates, {
    String? fallback,
    bool persist = true,
  }) {
    final cleanSourceUrl = sourceUrl.trim();
    if (cleanSourceUrl.isEmpty || updates.isEmpty) {
      return variableForUrl(sourceUrl);
    }
    final merged = SourceVariableUtils.merge(
      variableForSourceUrl(cleanSourceUrl) ?? fallback,
      updates,
    );
    saveInMemory(cleanSourceUrl, merged, persist: persist);
    return merged;
  }

  static String? variableForSourceUrl(String sourceUrl) {
    final cleanSourceUrl = sourceUrl.trim();
    final direct = _variablesBySourceUrl[cleanSourceUrl];
    if (direct != null) return direct;
    return variableForUrl(sourceUrl);
  }

  static String? variableForUrl(String url) {
    final host = _normalizeHost(url);
    if (host.isEmpty) return null;

    final exact = _variablesByHost[host];
    if (exact != null) return exact;

    for (final entry in _variablesByHost.entries) {
      if (host.endsWith('.${entry.key}')) {
        return entry.value;
      }
    }
    return null;
  }

  static void replaceAll(Map<String, String?> variablesBySourceUrl) {
    _variablesBySourceUrl.clear();
    _variablesByHost.clear();
    for (final entry in variablesBySourceUrl.entries) {
      saveInMemory(entry.key, entry.value, persist: false);
    }
  }

  static String? _normalizeVariable(String? variable) {
    final value = variable?.trim();
    if (value == null || value.isEmpty || value == 'null') return null;
    final decoded = SourceVariableUtils.decode(value);
    return SourceVariableUtils.encode(decoded);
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
