import 'dart:convert';

class SourceVariableUtils {
  const SourceVariableUtils._();

  static Map<String, String> decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return {};
    try {
      final decoded = json.decode(raw);
      if (decoded is Map) {
        return decoded.map(
          (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
        );
      }
    } catch (_) {}
    return {};
  }

  static String? encode(Map<String, String> values) {
    if (values.isEmpty) return null;
    return json.encode(values);
  }

  static String? merge(String? raw, Map<String, String> updates) {
    final cleanedUpdates = {
      for (final entry in updates.entries)
        if (entry.key.trim().isNotEmpty) entry.key: entry.value,
    };
    if (cleanedUpdates.isEmpty) return raw;
    final merged = decode(raw)..addAll(cleanedUpdates);
    return encode(merged);
  }
}
