import 'dart:convert';
import 'package:charset/charset.dart';

void main() {
  // Known Chinese text
  final chinese = '书名：极品家丁';

  // Encode to UTF-8 bytes (always works)
  final utf8Bytes = utf8.encode(chinese);
  print('UTF-8 bytes: $utf8Bytes');

  // ===== Test 1: Round-trip GBK encode/decode =====
  print('\n=== Test 1: GBK round-trip ===');
  try {
    final gbkBytes = gbk.encode(chinese);
    print('GBK encoded bytes: $gbkBytes');

    final decoded = gbk.decode(gbkBytes);
    print('GBK decode result: "$decoded"');
    print('Match original: ${decoded == chinese}');

    final allLatin1 = decoded.runes.every((r) => r <= 0xFF);
    print('All Latin-1 range: $allLatin1  (should be false)');
  } catch (e) {
    print('Error: $e');
  }

  // ===== Test 2: Decode known GBK bytes =====
  // [0xCA, 0xE9, 0xC3, 0xF8, 0xA3, 0xBA] = "书名：" in GBK
  print('\n=== Test 2: Decode known GBK bytes ===');
  final testBytes = [0xCA, 0xE9, 0xC3, 0xF8, 0xA3, 0xBA];
  final result = gbk.decode(testBytes);
  print('Decoded: "$result"');
  print('Expected: "书名："');
  print('Match: ${result == "书名："}');
  print('Code points: ${result.runes.toList()}');

  // If this returns Latin-1 garbage like ÊéÃû£º, the decoder is broken
  final isLatin1Garbage = result.runes.every((r) => r <= 0xFF);
  print('Looks like Latin-1 garbage: $isLatin1Garbage  (MUST be false)');

  // ===== Test 3: Detect charset from bytes =====
  print('\n=== Test 3: Charset detection ===');
  final detected = Charset.detect(testBytes);
  print('Detected charset: ${detected?.name}');
}
