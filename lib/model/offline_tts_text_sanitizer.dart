/// Cleans text before sending it to the local high quality TTS model.
///
/// Kokoro/sherpa-onnx is stricter than normal text renderers. Some emoji-style
/// punctuation, especially the question-mark emoji, can be converted into an
/// unknown token by the native lexicon. Keep only characters the model handles
/// well and normalize risky punctuation to a neutral Chinese pause.
String sanitizeOfflineTtsTextForModel(String text) {
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final punctuation = _offlineTtsPunctuationReplacement(rune);
    if (punctuation != null) {
      buffer.write(punctuation);
    } else if (_isOfflineTtsAllowedRune(rune)) {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

bool _isOfflineTtsAllowedRune(int rune) {
  return rune == 0x20 ||
      rune == 0x09 ||
      rune == 0x0A ||
      (rune >= 0x30 && rune <= 0x39) ||
      (rune >= 0x41 && rune <= 0x5A) ||
      (rune >= 0x61 && rune <= 0x7A) ||
      (rune >= 0x4E00 && rune <= 0x9FFF) ||
      (rune >= 0x3400 && rune <= 0x4DBF) ||
      (rune >= 0xFF00 && rune <= 0xFFEF) ||
      (rune >= 0x3000 && rune <= 0x303F && rune != 0x303D);
}

String? _offlineTtsPunctuationReplacement(int rune) {
  switch (rune) {
    case 0x2753: // ❓
    case 0x2754: // ❔
    case 0x003F:
    case 0xFF1F:
    case 0x0021:
    case 0xFF01:
    case 0x2026:
    case 0x2014:
    case 0x2018:
    case 0x2019:
    case 0x201C:
    case 0x201D:
      return '，';
    case 0xFE0E:
    case 0xFE0F:
      return '';
  }
  return null;
}
