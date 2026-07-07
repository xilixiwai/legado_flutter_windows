import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/book_content.dart';

void main() {
  group('BookContentService', () {
    test('applies simple replaceRegex after content join', () {
      final result = BookContentService.applyReplaceRegexForTest(
        '正文\n广告内容\n下一段',
        '##广告内容\\n##',
      );

      expect(result, '正文\n下一段');
    });

    test('supports replacement text in replaceRegex', () {
      final result = BookContentService.applyReplaceRegexForTest(
        '正文 VIP 下一段',
        '##VIP##普通',
      );

      expect(result, '正文 普通 下一段');
    });

    test('keeps content when replaceRegex is empty', () {
      expect(BookContentService.applyReplaceRegexForTest('正文', ''), '正文');
    });
    test('extracts video urls from formatted startBrowser content', () {
      final urls = BookContentService.extractVideoUrls(
        '视频地址：https://vod.example.com/episode/index.m3u8?token=abc',
      );

      expect(urls, ['https://vod.example.com/episode/index.m3u8?token=abc']);
    });
  });
}
