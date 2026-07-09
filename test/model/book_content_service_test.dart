import 'package:flutter_test/flutter_test.dart';
import 'dart:typed_data';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/rule/content_rule.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/model/book_content.dart';

bool canRunJsRuntime() {
  JsRuntime? runtime;
  try {
    runtime = JsRuntime.acquire();
    runtime.evaluate('1 + 1');
    return true;
  } catch (_) {
    return false;
  } finally {
    if (runtime != null) {
      JsRuntime.release(runtime);
    }
  }
}

void main() {
  final jsRuntimeAvailable = canRunJsRuntime();

  group('BookContentService', () {
    test('parses and serializes ContentRule.imageDecode', () {
      final rule = ContentRule.fromJsonString(
        r'{"content":"#content@text","imageDecode":"return result;"}',
      );

      expect(rule.imageDecode, 'return result;');
      expect(rule.toJson()['imageDecode'], 'return result;');
    });

    test('keeps original image bytes when imageDecode is absent', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        ruleContent: r'{"content":"#content@text"}',
      );
      const book = Book(bookUrl: 'https://example.com/book/1');
      final bytes = Uint8List.fromList([1, 2, 3]);

      final decoded = BookContentService.decodeImageBytesForTest(
        source: source,
        book: book,
        imageUrl: 'https://example.com/1.jpg',
        bytes: bytes,
      );

      expect(decoded, bytes);
    });

    test(
      'decodes image bytes through ContentRule.imageDecode JS',
      () {
        const source = BookSource(
          bookSourceUrl: 'https://example.com',
          ruleContent:
              r'{"content":"#content@text","imageDecode":"return [3,2,1];"}',
        );
        const book = Book(bookUrl: 'https://example.com/book/1');

        final decoded = BookContentService.decodeImageBytesForTest(
          source: source,
          book: book,
          imageUrl: 'https://example.com/1.jpg',
          bytes: Uint8List.fromList([1, 2, 3]),
        );

        expect(decoded, [3, 2, 1]);
      },
      skip: !jsRuntimeAvailable,
    );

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

    test('extracts sourceRegex video URL from static response body', () {
      final matches = BookContentService.sourceRegexMatchesForTest(
        content:
            r'''<script>var videoUrl='https:\/\/vod.example.com\/play\/index.m3u8?token=abc&from=web';</script>''',
        sourceRegex: r'''videoUrl='(.*?)&''',
        baseUrl: 'https://example.com/chapter.html',
      );

      expect(matches, ['https://vod.example.com/play/index.m3u8?token=abc']);
      expect(BookContentService.extractVideoUrls(matches.join('\n')), [
        'https://vod.example.com/play/index.m3u8?token=abc',
      ]);
    });

    test('normalizes relative image URL captured by sourceRegex', () {
      final matches = BookContentService.sourceRegexMatchesForTest(
        content: r'''<script>window.img="/manga/001.webp";</script>''',
        sourceRegex: r'''"(/manga/.*?\.webp)"''',
        baseUrl: 'https://img.example.com/book/1.html',
      );

      expect(matches, ['https://img.example.com/manga/001.webp']);
    });

    test('extracts nested URL when sourceRegex matches a large script block', () {
      final matches = BookContentService.sourceRegexMatchesForTest(
        content:
            r'''<script>window.player={url:"https:\/\/vod.example.com\/play\/index.m3u8?token=abc"};</script>''',
        sourceRegex: r'''.*m3u8.*''',
        baseUrl: 'https://example.com/chapter.html',
      );

      expect(matches, ['https://vod.example.com/play/index.m3u8?token=abc']);
    });

    test('keeps all non-empty sourceRegex capture groups', () {
      final matches = BookContentService.sourceRegexMatchesForTest(
        content:
            r'''<script>imgs=["/manga/001.webp","/manga/002.webp"];</script>''',
        sourceRegex: r'''"(/manga/001\.webp)","(/manga/002\.webp)"''',
        baseUrl: 'https://img.example.com/book/1.html',
      );

      expect(matches, [
        'https://img.example.com/manga/001.webp',
        'https://img.example.com/manga/002.webp',
      ]);
    });

    test('extracts chapter title with ContentRule.title', () {
      final title = BookContentService.contentTitleForTest(
        content: '<html><body><h1>第十二章 新标题</h1></body></html>',
        contentRule: const ContentRule(
          title: 'h1@text',
          content: '#content@text',
        ),
        baseUrl: 'https://example.com/chapter.html',
      );

      expect(title, '第十二章 新标题');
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

    test('normalizes direct relative payAction URL', () async {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'pay source',
        ruleContent: r'{"content":"#content@text","payAction":"/pay/9"}',
      );
      const book = Book(bookUrl: 'https://example.com/book/1', name: 'Demo');
      const chapter = BookChapter(
        url: 'https://example.com/chapter/9',
        title: 'VIP 9',
        baseUrl: 'https://example.com/book/1',
        bookUrl: 'https://example.com/book/1',
        index: 9,
        isVip: true,
      );

      final result = await BookContentService.evaluatePayActionForTest(
        source: source,
        book: book,
        chapter: chapter,
      );

      expect(result.isUrl, isTrue);
      expect(result.value, 'https://example.com/pay/9');
    });

    test(
      'evaluates payAction URL template against chapter context',
      () async {
        const source = BookSource(
          bookSourceUrl: 'https://example.com',
          bookSourceName: 'pay source',
          ruleContent:
              r'{"content":"#content@text","payAction":"/pay/{{chapter.url.match(/chapter\\/(\\d+)/)[1]}}"}',
        );
        const book = Book(bookUrl: 'https://example.com/book/1', name: 'Demo');
        const chapter = BookChapter(
          url: 'https://example.com/chapter/9',
          title: 'VIP 9',
          baseUrl: 'https://example.com/book/1',
          bookUrl: 'https://example.com/book/1',
          index: 9,
          isVip: true,
        );

        final result = await BookContentService.evaluatePayActionForTest(
          source: source,
          book: book,
          chapter: chapter,
        );

        expect(result.isUrl, isTrue);
        expect(result.value, 'https://example.com/pay/9');
      },
      skip: !jsRuntimeAvailable,
    );

    test('evaluates truthy payAction JS result', () async {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'pay source',
        ruleContent:
            '''{"content":"#content@text","payAction":"return chapter.isVip === 'true' && source.bookSourceName === 'pay source';"}''',
      );
      const book = Book(bookUrl: 'https://example.com/book/1', name: 'Demo');
      const chapter = BookChapter(
        url: 'https://example.com/chapter/9',
        title: 'VIP 9',
        baseUrl: 'https://example.com/book/1',
        bookUrl: 'https://example.com/book/1',
        index: 9,
        isVip: true,
      );

      final result = await BookContentService.evaluatePayActionForTest(
        source: source,
        book: book,
        chapter: chapter,
      );

      expect(result.isTruthy, isTrue);
      expect(result.value, 'true');
    }, skip: !jsRuntimeAvailable);
  });
}
