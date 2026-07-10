import 'dart:convert';
import 'dart:typed_data';

import '../analyzer/analyze_rule.dart';
import 'logger.dart';

class SourceImageDecode {
  SourceImageDecode._();

  static Uint8List? decodeBytes({
    required String? script,
    required String imageUrl,
    required Uint8List bytes,
    Map<String, String> book = const {},
    Map<String, String> source = const {},
    String logLabel = 'imageDecode',
  }) {
    final ruleJs = script?.trim() ?? '';
    if (ruleJs.isEmpty || bytes.isEmpty) return bytes;

    try {
      final rule = AnalyzeRule(baseUrl: imageUrl)
        ..setContent(imageUrl)
        ..setBook(book)
        ..setSource(source);
      final result = rule.evalJS(
        '''
(function() {
var __decodedImageBytes = (function() { $ruleJs })();
if (Array.isArray(__decodedImageBytes)) {
  return JSON.stringify(__decodedImageBytes);
}
if (__decodedImageBytes && typeof __decodedImageBytes.length === 'number' && typeof __decodedImageBytes !== 'string') {
  return JSON.stringify(Array.prototype.slice.call(__decodedImageBytes));
}
return __decodedImageBytes;
})()
''',
        content: imageUrl,
        result: bytes.toList(growable: false),
      );
      return parseDecodedBytes(result, fallback: bytes);
    } catch (e, stackTrace) {
      Logger.warning(
        '$logLabel failed: $imageUrl',
        tag: 'Parser',
        error: e,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  static Uint8List parseDecodedBytes(
    String result, {
    required Uint8List fallback,
  }) {
    final trimmed = result.trim();
    if (trimmed.isEmpty || trimmed == 'null' || trimmed == 'undefined') {
      return fallback;
    }
    try {
      final decoded = json.decode(trimmed);
      if (decoded is List) {
        return Uint8List.fromList(
          decoded
              .map((value) => int.tryParse(value.toString()) ?? 0)
              .map((value) => value.clamp(0, 255).toInt())
              .toList(),
        );
      }
    } catch (_) {}

    try {
      return Uint8List.fromList(base64.decode(trimmed));
    } catch (_) {}

    final commaParts = trimmed.split(',');
    if (commaParts.length > 1) {
      final values = <int>[];
      for (final part in commaParts) {
        final value = int.tryParse(part.trim());
        if (value == null) return fallback;
        values.add(value.clamp(0, 255).toInt());
      }
      return Uint8List.fromList(values);
    }

    return fallback;
  }
}
