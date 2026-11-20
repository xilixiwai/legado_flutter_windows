import 'dart:convert';

import '../analyzer/js_object_parser.dart';
import '../analyzer/js_runtime.dart';
import 'legado_url_parser.dart';
import 'logger.dart';
import 'source_login_header_store.dart';

class SourceHeaderResolver {
  SourceHeaderResolver._();

  static Map<String, dynamic> parse(
    String? raw, {
    required String baseUrl,
    Map<String, dynamic> variables = const {},
  }) {
    if (raw == null || raw.trim().isEmpty) return {};
    final trimmed = raw.trim();
    try {
      if (_isWholeJs(trimmed)) {
        return SourceLoginHeaderStore.parseHeaders(
          LegadoUrlParser.resolveText(
            trimmed,
            baseUrl: baseUrl,
            variables: variables,
          ),
        );
      }

      final parsed = _parseRawHeaders(trimmed);
      if (parsed.isEmpty) return {};
      return _resolveValues(parsed, baseUrl: baseUrl, variables: variables);
    } on SourceJsLibraryException {
      rethrow;
    } catch (e, stackTrace) {
      LogHelper.warning('[Header] 解析书源请求头失败', error: e, stackTrace: stackTrace);
      return {};
    }
  }

  static Map<String, String> parseStringMap(
    String? raw, {
    required String baseUrl,
    Map<String, dynamic> variables = const {},
  }) {
    return parse(
      raw,
      baseUrl: baseUrl,
      variables: variables,
    ).map((key, value) => MapEntry(key, value.toString()));
  }

  static Map<String, String> mergeStringMaps(
    Map<String, String> first,
    Map<String, dynamic> second,
  ) {
    final result = Map<String, String>.from(first);
    for (final entry in second.entries) {
      final key = entry.key.trim();
      final value = entry.value?.toString().trim() ?? '';
      if (key.isEmpty || value.isEmpty || value == 'null') continue;
      result[key] = value;
    }
    return result;
  }

  static bool _isWholeJs(String raw) {
    final lower = raw.toLowerCase();
    return lower.startsWith('@js:') ||
        lower.startsWith('js:') ||
        (lower.startsWith('<js>') && lower.endsWith('</js>'));
  }

  static Map<String, dynamic> _parseRawHeaders(String raw) {
    try {
      final decoded = json.decode(raw);
      if (decoded is Map) {
        return decoded.map(
          (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
        );
      }
    } catch (_) {}

    if (raw.startsWith('{')) {
      final loose = _parseLooseObjectHeaders(raw);
      if (loose.isNotEmpty) return loose;

      try {
        final parsed = JsObjectParser.parse(raw);
        if (parsed is Map) {
          return parsed.map(
            (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
          );
        }
      } catch (_) {}
    }

    return SourceLoginHeaderStore.parseHeaders(raw);
  }

  static Map<String, dynamic> _parseLooseObjectHeaders(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith('{') || !trimmed.endsWith('}')) return {};
    final body = trimmed.substring(1, trimmed.length - 1);
    final result = <String, dynamic>{};
    for (final part in _splitLooseObjectEntries(body)) {
      final index = part.indexOf(':');
      if (index <= 0) continue;
      final key = _unquote(part.substring(0, index).trim());
      final value = _unquote(part.substring(index + 1).trim());
      if (key.isNotEmpty && value.isNotEmpty) result[key] = value;
    }
    return result;
  }

  static List<String> _splitLooseObjectEntries(String body) {
    final parts = <String>[];
    final buffer = StringBuffer();
    var quote = '';
    var escaped = false;
    for (var i = 0; i < body.length; i++) {
      final char = body[i];
      if (escaped) {
        buffer.write(char);
        escaped = false;
        continue;
      }
      if (char == r'\') {
        buffer.write(char);
        escaped = true;
        continue;
      }
      if (quote.isNotEmpty) {
        if (char == quote) quote = '';
        buffer.write(char);
        continue;
      }
      if (char == '"' || char == "'") {
        quote = char;
        buffer.write(char);
        continue;
      }
      if (char == ',') {
        parts.add(buffer.toString().trim());
        buffer.clear();
        continue;
      }
      buffer.write(char);
    }
    final last = buffer.toString().trim();
    if (last.isNotEmpty) parts.add(last);
    return parts;
  }

  static String _unquote(String value) {
    var text = value.trim();
    if (text.length >= 2 &&
        ((text.startsWith('"') && text.endsWith('"')) ||
            (text.startsWith("'") && text.endsWith("'")))) {
      text = text.substring(1, text.length - 1);
    }
    return text
        .replaceAll(r'\"', '"')
        .replaceAll(r"\'", "'")
        .replaceAll(r'\n', '\n')
        .replaceAll(r'\r', '\r')
        .replaceAll(r'\t', '\t')
        .replaceAll(r'\\', r'\');
  }

  static Map<String, dynamic> _resolveValues(
    Map<String, dynamic> headers, {
    required String baseUrl,
    required Map<String, dynamic> variables,
  }) {
    final result = <String, dynamic>{};
    for (final entry in headers.entries) {
      final key = entry.key.toString().trim();
      final value = entry.value?.toString().trim() ?? '';
      if (key.isEmpty || value.isEmpty || value == 'null') continue;
      result[key] = LegadoUrlParser.resolveText(
        value,
        baseUrl: baseUrl,
        variables: variables,
      );
    }
    return result;
  }
}
