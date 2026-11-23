import 'package:flutter_test/flutter_test.dart';
import 'dart:typed_data';
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/data/entities/book_chapter.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/rule/content_rule.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/model/book_content.dart';
import 'package:legado_windows/utils/source_image_decode.dart';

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

    test(
      'decodes cover bytes through BookSource.coverDecodeJs',
      () {
        const source = BookSource(
          bookSourceUrl: 'https://example.com',
          coverDecodeJs: 'return [9,8,7];',
        );
        const book = Book(bookUrl: 'https://example.com/book/1');

        final decoded = BookContentService.decodeCoverBytes(
          source: source,
          book: book,
          imageUrl: 'https://example.com/cover.jpg',
          bytes: Uint8List.fromList([1, 2, 3]),
        );

        expect(decoded, [9, 8, 7]);
      },
      skip: !jsRuntimeAvailable,
    );

    test(
      'decodes rss image bytes through shared source image decoder',
      () {
        final decoded = SourceImageDecode.decodeBytes(
          script: 'return [result[2], result[1], result[0]];',
          imageUrl: 'https://rss.example.com/image.jpg',
          bytes: Uint8List.fromList([4, 5, 6]),
          source: const {
            'sourceUrl': 'https://rss.example.com',
            'sourceName': 'RSS',
          },
          logLabel: 'RssSource.coverDecodeJs',
        );

        expect(decoded, [6, 5, 4]);
      },
      skip: !jsRuntimeAvailable,
    );

    test('parses decoded image byte fallbacks consistently', () {
      final fallback = Uint8List.fromList([1, 2, 3]);

      expect(
        SourceImageDecode.parseDecodedBytes('[300,-1,8]', fallback: fallback),
        [255, 0, 8],
      );
      expect(SourceImageDecode.parseDecodedBytes('7,8,9', fallback: fallback), [
        7,
        8,
        9,
      ]);
      expect(
        SourceImageDecode.parseDecodedBytes('', fallback: fallback),
        fallback,
      );
    });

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

    test(
      'returns chapter url when content rule is absent like source project',
      () async {
        const source = BookSource(bookSourceUrl: 'https://example.com');
        const book = Book(bookUrl: 'https://example.com/book/1');
        const chapter = BookChapter(
          url: 'https://example.com/chapter/1',
          title: '第1章',
          baseUrl: 'https://example.com/book/1',
          bookUrl: 'https://example.com/book/1',
          index: 0,
        );

        final content = await BookContentService.getContent(
          source: source,
          book: book,
          chapter: chapter,
        );

        expect(content, chapter.url);
      },
    );

    test('returns chapter url when ContentRule.content is empty', () async {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        ruleContent: r'{"title":"h1@text"}',
      );
      const book = Book(bookUrl: 'https://example.com/book/1');
      const chapter = BookChapter(
        url: 'https://example.com/chapter/1',
        title: '第1章',
        baseUrl: 'https://example.com/book/1',
        bookUrl: 'https://example.com/book/1',
        index: 0,
      );

      final content = await BookContentService.getContent(
        source: source,
        book: book,
        chapter: chapter,
      );

      expect(content, chapter.url);
    });

    test('returns volume tag without parsing first-level toc body', () async {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        ruleContent: r'{"content":"#content@text"}',
      );
      const book = Book(bookUrl: 'https://example.com/book/1');
      const chapter = BookChapter(
        url: '第一卷 风起',
        title: '第一卷 风起',
        isVolume: true,
        tag: '卷简介',
        baseUrl: 'https://example.com/book/1',
        bookUrl: 'https://example.com/book/1',
        index: 0,
      );

      final content = await BookContentService.getContent(
        source: source,
        book: book,
        chapter: chapter,
      );

      expect(content, '卷简介');
    });

    test(
      'captures source-scoped variables from content rule JS',
      () {
        const source = BookSource(
          bookSourceUrl: 'https://example.com',
          bookSourceName: 'content source',
          variable: '{"token":"old"}',
        );

        final variables = BookContentService.parseContentSourceVariablesForTest(
          content: '<html><body>demo</body></html>',
          contentRule: const ContentRule(
            content:
                '@js:var old = source.getVariable("token"); source.putVariable("token", old + "-new"); return "正文";',
          ),
          baseUrl: 'https://example.com/chapter/1',
          source: source,
        );

        expect(variables, {'token': 'old-new'});
      },
      skip: !jsRuntimeAvailable,
    );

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

    test('extracts sourceRegex resources appended by WebView hints', () {
      final matches = BookContentService.sourceRegexMatchesForTest(
        content: '''
          <html><body><p>Dynamic chapter page</p></body></html>
          <!--LEGADO_WEBVIEW_RESOURCES
          https://cdn.example.com/video/chapter-1.m3u8
          https://cdn.example.com/video/chapter-1.ts
          -->
        ''',
        sourceRegex: r'''(https://cdn\.example\.com/video/.*?\.m3u8)''',
        baseUrl: 'https://example.com/read/1.html',
      );

      expect(matches, ['https://cdn.example.com/video/chapter-1.m3u8']);
    });

    test('extracts extensionless sourceRegex resource from WebView hints', () {
      final matches = BookContentService.sourceRegexMatchesForTest(
        content: '''
          <html><body><p>Dynamic chapter page</p></body></html>
          <!--LEGADO_WEBVIEW_RESOURCES
          https://media.example.com/play?id=9&format=m3u8
          https://api.example.com/user?id=7
          -->
        ''',
        sourceRegex:
            r'''(https://media\.example\.com/play\?id=\d+&format=m3u8)''',
        baseUrl: 'https://example.com/read/1.html',
      );

      expect(matches, ['https://media.example.com/play?id=9&format=m3u8']);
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

    test(
      'preserves paragraph and br line breaks when parsing html content',
      () {
        final content = BookContentService.parseContentForTest(
          content: '''
          <div id="content">
            <p>第一段正文。</p>
            <p>第二段正文。<br>第三行正文。</p>
            <script>window.ad = '广告';</script>
          </div>
        ''',
          contentRule: const ContentRule(content: '#content@html'),
          baseUrl: 'https://example.com/chapter.html',
        );

        expect(content, contains('第一段正文。'));
        expect(content, contains('第二段正文。'));
        expect(content, contains('第三行正文。'));
        expect(content, isNot(contains('第一段正文。第二段正文。')));
        expect(content, isNot(contains('广告')));
      },
    );

    test('decodes html content once and preserves double encoded entities', () {
      final textContent = BookContentService.parseContentForTest(
        content: '<div id="content">&amp;amp; &amp; &#38;</div>',
        contentRule: const ContentRule(content: '#content@text'),
        baseUrl: 'https://example.com/chapter.html',
      );
      final content = BookContentService.parseContentForTest(
        content: '<div id="content">&amp;amp; &amp; &#38;</div>',
        contentRule: const ContentRule(content: '#content@html'),
        baseUrl: 'https://example.com/chapter.html',
      );

      expect(textContent, '&amp; & &');
      expect(content, '&amp; & &');
    });

    test('cleans common mobile novel boilerplate from content container', () {
      final content = BookContentService.parseContentForTest(
        content: '''
          <div id="nr1">
            <div style="text-align:center"><a>加入书架,看书不迷路(需注册)</a></div>
            <div id="center_tip"><b>最新网址：wap.ujxsw.org</b></div>
            &nbsp;&nbsp;&nbsp;&nbsp;第2章 惊动十八祖！ (第1/3页)<br /><br />
            &nbsp;&nbsp;&nbsp;&nbsp;第一段正文。<br />
            <br />&nbsp;&nbsp;&nbsp;&nbsp;第二段正文。<br /><br />
            &nbsp;&nbsp;&nbsp;&nbsp;（本章未完，请点击下一页继续阅读）<br /><br />
            &nbsp;&nbsp;&nbsp;&nbsp;佰度搜索 【悠久小說網 ＷＷＷ.ＵＪХＳw．ＮＥＴ】 全集TXT电子书免费下载！
            <div style="text-align:center"><a>『&nbsp;标记书签，方便阅读&nbsp;』</a></div>
          </div>
        ''',
        contentRule: const ContentRule(content: '#nr1@html'),
        baseUrl: 'http://wap.ujxsw.org/read/27887/17364589.html',
      );

      expect(content, contains('第2章 惊动十八祖！'));
      expect(content, contains('第一段正文。'));
      expect(content, contains('第二段正文。'));
      expect(content, isNot(contains('第1/3页')));
      expect(content, isNot(contains('加入书架')));
      expect(content, isNot(contains('最新网址')));
      expect(content, isNot(contains('本章未完')));
      expect(content, isNot(contains('佰度搜索')));
      expect(content, isNot(contains('标记书签')));
    });

    test('falls back to common content container when rule misses', () {
      final content = BookContentService.parseContentForTest(
        content: '''
          <html><body>
            <div class="header">开局签到荒古圣体</div>
            <div id="nr1">
              <p>第一段有效正文，需要足够长才能通过兜底阈值。</p>
              <p>第二段有效正文，继续补足字符长度。</p>
            </div>
          </body></html>
        ''',
        contentRule: const ContentRule(content: '.missing-content@html'),
        baseUrl: 'http://wap.ujxsw.org/read/27887/17364589.html',
      );

      expect(content, contains('第一段有效正文'));
      expect(content, contains('第二段有效正文'));
      expect(content, isNot(contains('开局签到荒古圣体')));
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

    test('extracts ujxsw mobile next page url from pb_next link', () {
      final urls = BookContentService.nextContentUrlsForTest(
        content: '''
          <div class="page">
            <a href="/read/27887/17364589_2.html" id="pb_next">下一页</a>
          </div>
        ''',
        contentRule: const ContentRule(
          content: '#nr1@html',
          nextContentUrl: '#pb_next@href',
        ),
        baseUrl: 'http://wap.ujxsw.org/read/27887/17364589.html',
      );

      expect(urls, ['http://wap.ujxsw.org/read/27887/17364589_2.html']);
    });

    test('ignores ujxsw pb_next when it points to next chapter', () {
      final urls = BookContentService.nextContentUrlsForTest(
        content: '''
          <div class="page">
            <a href="/read/27887/17364590.html" id="pb_next">下一章</a>
          </div>
        ''',
        contentRule: const ContentRule(
          content: '#nr1@html',
          nextContentUrl: '#pb_next@href',
        ),
        baseUrl: 'http://wap.ujxsw.org/read/27887/17364589_3.html',
        nextChapterUrl: 'http://wap.ujxsw.org/read/27887/17364590.html',
      );

      expect(urls, isEmpty);
    });

    test('ignores next-chapter text link even without nextChapterUrl', () {
      final urls = BookContentService.nextContentUrlsForTest(
        content: '''
          <div class="page">
            <a href="/read/27887/17364590.html" id="pb_next">下一章</a>
          </div>
        ''',
        contentRule: const ContentRule(
          content: '#nr1@html',
          nextContentUrl: '#pb_next@href',
        ),
        baseUrl: 'http://wap.ujxsw.org/read/27887/17364589_3.html',
      );

      expect(urls, isEmpty);
    });

    test('filters next chapter from multiple content urls', () {
      final urls = BookContentService.nextContentUrlsForTest(
        content: '''
          <div class="page">
            <a href="/read/27887/17364589_2.html">2</a>
            <a href="/read/27887/17364590.html">下一章</a>
          </div>
        ''',
        contentRule: const ContentRule(
          content: '#nr1@html',
          nextContentUrl: '.page@tag.a@href',
        ),
        baseUrl: 'http://wap.ujxsw.org/read/27887/17364589.html',
        nextChapterUrl: '/read/27887/17364590.html',
      );

      expect(urls, ['http://wap.ujxsw.org/read/27887/17364589_2.html']);
    });

    test('text.下一页@href 在分页首页取到下一页', () {
      final urls = BookContentService.nextContentUrlsForTest(
        content: '''
          <div id="nr">正文第一页</div>
          <div class="page">
            <a href="/read/129363/52025447_2.html">下一页</a>
          </div>
        ''',
        contentRule: const ContentRule(
          content: '#nr@html',
          nextContentUrl: 'text.下一页@href',
        ),
        baseUrl: 'http://wap.ujxsw.org/read/129363/52025447.html',
      );

      expect(urls, ['http://wap.ujxsw.org/read/129363/52025447_2.html']);
    });

    test('分页候选值是整页 HTML 时不当作 URL', () {
      expect(BookContentService.looksLikeUrlForTest('/read/1_2.html'), isTrue);
      expect(
        BookContentService.looksLikeUrlForTest('https://a.com/read/1_2.html'),
        isTrue,
      );
      expect(
        BookContentService.looksLikeUrlForTest(
          '<!DOCTYPE HTML><HTML><HEAD><TITLE>Bad Request</TITLE></HEAD></HTML>',
        ),
        isFalse,
      );
      expect(
        BookContentService.looksLikeUrlForTest('<html><body>正文</body></html>'),
        isFalse,
      );
      expect(
        BookContentService.looksLikeUrlForTest(
          '/read/1_2.html\n/read/1_3.html',
        ),
        isFalse,
      );
      expect(
        BookContentService.looksLikeUrlForTest('/read/${'a' * 3000}.html'),
        isFalse,
      );
    });

    test('链式规则失配时不把整页 HTML 当下一页（单值路径）', () {
      // banzhu 那类站点：.chapterPages 只出现在 <style> 的 CSS 声明里，
      // 没有元素带这个 class。链式的 JS 段此前会拿到整页 HTML 并原样返回，
      // 被当成下一页地址。
      final urls = BookContentService.nextContentUrlsForTest(
        content: '''
          <html><head><style>.chapterPages{ line-height:25px; }</style></head>
          <body>
            <div class="page-content"><p>正文</p></div>
          </body></html>
        ''',
        contentRule: const ContentRule(
          content: '.page-content@html',
          nextContentUrl:
              r'.chapterPages@tag.a!0@href@js:'
              'for (let i in result) { result[i] = String(result[i]); }\nresult',
        ),
        baseUrl: 'https://www.example.net/58/58294/12371.html',
      );

      expect(urls, isEmpty);
    });

    test('分页规则取到整页 HTML 时不产生下一页', () {
      final urls = BookContentService.nextContentUrlsForTest(
        content: '''
          <div id="main-frame-error" class="interstitial-wrapper">
            <div class="error-code">ERR_CONNECTION_CLOSED</div>
          </div>
        ''',
        contentRule: const ContentRule(
          content: '.page-content@html',
          nextContentUrl: r'.chapterPages@tag.a!0@href',
        ),
        baseUrl: 'https://www.example.net/46/46536/7583.html',
      );

      expect(urls, isEmpty);
    });

    test('text.下一页@href 在分页末页返回空', () {
      final urls = BookContentService.nextContentUrlsForTest(
        content: '''
          <div id="nr">正文最后一页</div>
          <div class="page">
            <a href="/read/129363/52025447_2.html">上一页</a>
          </div>
        ''',
        contentRule: const ContentRule(
          content: '#nr@html',
          nextContentUrl: 'text.下一页@href',
        ),
        baseUrl: 'http://wap.ujxsw.org/read/129363/52025447_3.html',
      );

      expect(urls, isEmpty);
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
