import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/rule/content_rule.dart';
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
    test('extracts multiple next content urls with inline js rule', () {
      final urls = BookContentService.nextContentUrlsForTest(
        content: '''
          <center class="chapterPages">
            <a href="9554_1.html" class="curr">1</a>
            <a href="9554_2.html">2</a>
            <a href="9554_3.html">3</a>
          </center>
        ''',
        contentRule: const ContentRule(
          content: '.page-content@text',
          nextContentUrl: r'''.chapterPages@tag.a!0@href@js:
for (let i in result) {
  result[i] = String(result[i]).replace(/.+?\('?\d+'?,'?\d+'?,'?(\d+)'?,'?(\d+)'?\).+?/, (str, p1, p2) => p1 + '_' + p2 + '.html');
}
result''',
        ),
        baseUrl: 'https://www.banzhu66666666.net/55/55057/9554.html',
      );

      expect(urls, [
        'https://www.banzhu66666666.net/55/55057/9554_2.html',
        'https://www.banzhu66666666.net/55/55057/9554_3.html',
      ]);
    });
  });
}
