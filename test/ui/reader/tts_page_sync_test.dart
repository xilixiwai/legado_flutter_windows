import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/tts_page_sync.dart';

void main() {
  group('TtsPageSync', () {
    test('maps sentences to their source pages', () {
      final result = TtsPageSync.mapSentencesToPages(
        pageTexts: const ['第一句。\n第二句。', '第三句。\n第四句。'],
        sentences: const ['第一句。', '第二句。', '第三句。', '第四句。'],
      );

      expect(result, [0, 0, 1, 1]);
    });

    test('keeps duplicate sentences in playback order', () {
      final result = TtsPageSync.mapSentencesToPages(
        pageTexts: const ['重复。\n过渡。', '重复。\n结尾。'],
        sentences: const ['重复。', '过渡。', '重复。', '结尾。'],
      );

      expect(result, [0, 0, 1, 1]);
    });

    test('keeps the last page when an engine normalizes a segment', () {
      final result = TtsPageSync.mapSentencesToPages(
        pageTexts: const ['第一页。', '第二页。'],
        sentences: const ['第一页。', '引擎改写文本', '第二页。'],
      );

      expect(result, [0, 0, 1]);
    });
  });
}
