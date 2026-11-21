import 'dart:convert';

import '../utils/text_sanitizer.dart';

enum SourceLoginUiType { text, password, button, toggle, select, unknown }

class SourceLoginUiItem {
  final String name;
  final SourceLoginUiType type;
  final String? action;
  final String? defaultValue;
  final List<String> chars;

  const SourceLoginUiItem({
    required this.name,
    required this.type,
    this.action,
    this.defaultValue,
    this.chars = const [],
  });

  bool get isInput =>
      type == SourceLoginUiType.text || type == SourceLoginUiType.password;

  bool get isChoice =>
      type == SourceLoginUiType.toggle || type == SourceLoginUiType.select;

  /// Null means a static value; an empty script remains a dynamic value and
  /// must be validated by its consumer instead of silently becoming no form.
  static String? unwrapScript(String? value) {
    final raw = TextSanitizer.displayText(value).trim();
    if (raw.startsWith('@js:')) return raw.substring(4).trim();
    if (raw.toLowerCase().startsWith('<js>')) {
      final end = raw.toLowerCase().lastIndexOf('</js>');
      if (end >= 4) return raw.substring(4, end).trim();
      return raw.substring(4).trim();
    }
    return null;
  }

  String initialValue(Map<String, String> saved) {
    final stored = saved[name];
    // Empty text is an explicit user value. Choices without a saved selection
    // start at their declared default or first available char.
    if (stored != null && (!isChoice || stored.isNotEmpty)) return stored;
    return defaultValue ?? (isChoice && chars.isNotEmpty ? chars.first : '');
  }

  static List<SourceLoginUiItem> parseList(String? loginUi) {
    final raw = TextSanitizer.displayText(loginUi).trim();
    if (raw.isEmpty || raw == 'null') return const [];
    try {
      final decoded = json.decode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map(SourceLoginUiItem.fromMap)
          .where((item) => item.name.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  factory SourceLoginUiItem.fromMap(Map map) {
    final typeText = map['type']?.toString().toLowerCase().trim() ?? 'text';
    final type = switch (typeText) {
      'text' => SourceLoginUiType.text,
      'password' => SourceLoginUiType.password,
      'button' => SourceLoginUiType.button,
      'toggle' => SourceLoginUiType.toggle,
      'select' => SourceLoginUiType.select,
      _ => SourceLoginUiType.unknown,
    };
    return SourceLoginUiItem(
      name: TextSanitizer.displayText(map['name']?.toString()).trim(),
      type: type,
      action: TextSanitizer.displayText(map['action']?.toString()).trim(),
      defaultValue: map['default'] == null
          ? null
          : TextSanitizer.displayText(map['default'].toString()),
      chars: map['chars'] is List
          ? (map['chars'] as List)
                .whereType<String>()
                .map(TextSanitizer.wellFormedUtf16)
                .toSet()
                .toList(growable: false)
          : const [],
    );
  }
}
