import 'package:html_unescape/html_unescape.dart';

/// Utilities for text that will be sent to Flutter's text layout engine.
class TextSanitizer {
  TextSanitizer._();

  static final HtmlUnescape _htmlUnescape = HtmlUnescape();

  /// Removes isolated UTF-16 surrogate code units.
  ///
  /// Dart strings can contain malformed UTF-16 when data comes from external
  /// JSON or databases. Flutter's paragraph builder rejects such strings with
  /// "string is not well-formed UTF-16", so sanitize untrusted display text at
  /// import/read boundaries.
  static String wellFormedUtf16(String text) {
    var changed = false;
    final buffer = StringBuffer();
    final units = text.codeUnits;

    for (var i = 0; i < units.length; i++) {
      final unit = units[i];
      if (_isHighSurrogate(unit)) {
        if (i + 1 < units.length && _isLowSurrogate(units[i + 1])) {
          buffer
            ..writeCharCode(unit)
            ..writeCharCode(units[i + 1]);
          i++;
        } else {
          changed = true;
        }
      } else if (_isLowSurrogate(unit)) {
        changed = true;
      } else {
        buffer.writeCharCode(unit);
      }
    }

    return changed ? buffer.toString() : text;
  }

  static String? wellFormedUtf16OrNull(String? text) {
    if (text == null) return null;
    return wellFormedUtf16(text);
  }

  static String unescapeHtmlEntities(String text) =>
      _htmlUnescape.convert(text);

  static String displayText(String? text, {String fallback = ''}) {
    if (text == null) return fallback;
    return wellFormedUtf16(text);
  }

  static String sourceDisplayText(String? text, {String fallback = ''}) {
    if (text == null) return fallback;
    return wellFormedUtf16(unescapeHtmlEntities(text));
  }

  static bool hasDisplayText(String? text) {
    return displayText(text).isNotEmpty;
  }

  static bool _isHighSurrogate(int unit) => unit >= 0xD800 && unit <= 0xDBFF;

  static bool _isLowSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;
}
