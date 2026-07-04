import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/offline_tts_text_sanitizer.dart';

void main() {
  group('sanitizeOfflineTtsTextForModel', () {
    test('normalizes question mark emoji and question punctuation', () {
      final result = sanitizeOfflineTtsTextForModel('这是为什么❓真的吗❔可以吗?可以吗？');

      expect(result, '这是为什么，真的吗，可以吗，可以吗，');
      expect(result, isNot(contains('❓')));
      expect(result, isNot(contains('❔')));
      expect(result, isNot(contains('?')));
      expect(result, isNot(contains('？')));
    });

    test('removes variation selectors and unsupported emoji', () {
      final result = sanitizeOfflineTtsTextForModel('你好️🙂世界');

      expect(result, '你好世界');
    });

    test('keeps Chinese, ascii, numbers and safe punctuation', () {
      final result = sanitizeOfflineTtsTextForModel('第1章 ABC，开始。');

      expect(result, '第1章 ABC，开始。');
    });
  });
}
