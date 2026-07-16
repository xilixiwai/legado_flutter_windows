import 'dart:convert';

import '../utils/text_sanitizer.dart';

enum SourceLoginUiType { text, password, button, unknown }

class SourceLoginUiItem {
  final String name;
  final SourceLoginUiType type;
  final String? action;

  const SourceLoginUiItem({
    required this.name,
    required this.type,
    this.action,
  });

  bool get isInput =>
      type == SourceLoginUiType.text || type == SourceLoginUiType.password;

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
      _ => SourceLoginUiType.unknown,
    };
    return SourceLoginUiItem(
      name: TextSanitizer.displayText(map['name']?.toString()).trim(),
      type: type,
      action: TextSanitizer.displayText(map['action']?.toString()).trim(),
    );
  }
}
