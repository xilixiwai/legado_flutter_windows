import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/rss_service.dart';

/// `package:xml` 的行为契约测试（RSS/Atom 侧）。
///
/// 存在的理由：`xml` 6→7 是大版本升级，而 `lib/model/rss_service.dart` 直接
/// 依赖它的若干细节行为。这类升级的危险在于**不报错**——`XmlDocument.parse`
/// 照样成功、`dart analyze` 干净、程序正常启动，只是某几个字段悄悄取不到了。
///
/// 所以这里锁的不是"RSS 解析大致能用"，而是每一处具体的 xml API 语义：
///
/// - `findElements(带前缀的限定名)` —— `content:encoded`、`media:content`
///   走的是限定名匹配，一旦 xml 改成按本地名匹配，正文会静默退化成
///   description。
/// - `innerText` 对 CDATA 和实体的处理
/// - `getAttribute` 取属性
/// - `rootElement.name.local` 判断 Feed 类型
/// - 解析失败时抛异常（由 `RssService` 兜成空列表）
///
/// 升级 `xml` 后这个文件全绿，才说明 RSS 链路没被动过。
void main() {
  const feedUrl = 'https://example.com/feed';

  group('xml 契约：命名空间前缀元素', () {
    test('content:encoded 按限定名取到，优先于 description', () {
      const xml = '''
<rss version="2.0" xmlns:content="http://purl.org/rss/1.0/modules/content/">
  <channel>
    <item>
      <title>带 encoded 正文</title>
      <link>https://example.com/a</link>
      <description>只是摘要</description>
      <content:encoded>完整正文</content:encoded>
    </item>
  </channel>
</rss>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(1));
      // 取到限定名元素时用它，没取到会退化成 description——那正是升级后
      // 可能发生的静默降级，所以这里必须断言的是 encoded 的内容。
      expect(articles.first.content, '完整正文');
      expect(articles.first.description, '只是摘要');
    });

    test('media:content 的 url 属性作为配图', () {
      const xml = '''
<rss version="2.0" xmlns:media="http://search.yahoo.com/mrss/">
  <channel>
    <item>
      <title>带 media 配图</title>
      <link>https://example.com/b</link>
      <media:content url="https://cdn.example.com/pic.jpg" type="image/jpeg"/>
    </item>
  </channel>
</rss>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(1));
      expect(articles.first.image, 'https://cdn.example.com/pic.jpg');
    });
  });

  group('xml 契约：innerText 的文本还原', () {
    test('CDADA 段落按纯文本取出', () {
      const xml = '''
<rss version="2.0">
  <channel>
    <item>
      <title><![CDATA[CDATA 标题]]></title>
      <link>https://example.com/c</link>
      <description><![CDATA[<p>CDATA 里的 HTML</p>]]></description>
    </item>
  </channel>
</rss>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(1));
      expect(articles.first.title, 'CDATA 标题');
      expect(articles.first.description, '<p>CDATA 里的 HTML</p>');
    });

    test('XML 实体在 innerText 中已解码', () {
      const xml = '''
<rss version="2.0">
  <channel>
    <item>
      <title>A &amp; B &lt;测试&gt;</title>
      <link>https://example.com/d</link>
      <description>引号 &quot;X&quot;</description>
    </item>
  </channel>
</rss>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(1));
      expect(articles.first.title, 'A & B <测试>');
      expect(articles.first.description, '引号 "X"');
    });

    test('innerText 会把子元素的文本一起拼进来', () {
      const xml = '''
<rss version="2.0">
  <channel>
    <item>
      <title>混合内容</title>
      <link>https://example.com/e</link>
      <description>前段<b>加粗</b>后段</description>
    </item>
  </channel>
</rss>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(1));
      expect(articles.first.description, '前段加粗后段');
    });
  });

  group('xml 契约：Feed 类型判定与属性读取', () {
    test('rootElement.name.local 区分 rss / feed', () {
      const rss = '''
<rss version="2.0">
  <channel>
    <item><title>RSS 文章</title><link>https://example.com/r</link></item>
  </channel>
</rss>
''';
      const atom = '''
<feed xmlns="http://www.w3.org/2005/Atom">
  <entry>
    <title>Atom 文章</title>
    <link href="https://example.com/a"/>
  </entry>
</feed>
''';

      expect(RssService.parseFeedXml(rss, feedUrl).first.title, 'RSS 文章');
      expect(RssService.parseFeedXml(atom, feedUrl).first.title, 'Atom 文章');
    });

    test('带命名空间前缀的根元素仍按本地名识别', () {
      // 少数站点写成 <rdf:RDF>，判定走的是 name.local，不该受前缀影响。
      // 注意这里 item 被放进了 channel 里（RSS 2.0 的形状），所以能解析出来。
      const xml = '''
<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
         xmlns="http://purl.org/rss/1.0/">
  <channel>
    <item>
      <title>RDF 文章</title>
      <link>https://example.com/rdf</link>
    </item>
  </channel>
</rdf:RDF>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(1));
      expect(articles.first.title, 'RDF 文章');
    });

    test('真实 RSS 1.0 结构（item 是 channel 的兄弟）能解析出文章', () {
      // 这条原来是**现状**测试，锁住"0 篇"——RSS 1.0 / RDF 规范里 <item> 和
      // <channel> 是同级的，channel 里只放 <items><rdf:Seq> 索引，而当时
      // `_parseRss` 只在 channel 内部找 item，所以真实 RDF Feed 一篇都出不来，
      // 根元素 rdf 的那条分支形同虚设。
      //
      // 1.0.44+140 修掉了（item 在 channel 内找不到就退回根节点找），这条随之
      // 翻成期望测试。锁 0 的历史用途已经完成：它证明了 xml 6→7 升级没引入新变化。
      const xml = '''<?xml version="1.0" encoding="utf-8"?>
<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
         xmlns="http://purl.org/rss/1.0/">
  <channel rdf:about="https://example.com/">
    <title>站点</title>
    <link>https://example.com/</link>
    <items>
      <rdf:Seq>
        <rdf:li rdf:resource="https://example.com/1"/>
      </rdf:Seq>
    </items>
  </channel>
  <item rdf:about="https://example.com/1">
    <title>RDF 真实结构文章</title>
    <link>https://example.com/1</link>
    <description>摘要</description>
  </item>
</rdf:RDF>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(1));
      expect(articles.first.title, 'RDF 真实结构文章');
      expect(articles.first.link, 'https://example.com/1');
      expect(articles.first.description, '摘要');
      // channel 里的 <items><rdf:Seq><rdf:li> 索引不能被当成文章混进来。
      expect(articles.map((a) => a.title), isNot(contains('站点')));
    });

    test('RSS 1.0 的 dc:date 作为发布时间', () {
      // RSS 1.0 没有 pubDate，时间走 Dublin Core 的 dc:date（ISO 8601）。
      // 文章列表按 pubDate 倒序排（rss_article_dao.dart:12），取不到会全为 0、
      // 顺序变随机——所以这条不是锦上添花。
      const xml = '''<?xml version="1.0" encoding="utf-8"?>
<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
         xmlns:dc="http://purl.org/dc/elements/1.1/"
         xmlns="http://purl.org/rss/1.0/">
  <channel rdf:about="https://example.com/">
    <title>站点</title>
  </channel>
  <item rdf:about="https://example.com/old">
    <title>旧文章</title>
    <link>https://example.com/old</link>
    <dc:date>2024-01-02T03:04:05Z</dc:date>
  </item>
  <item rdf:about="https://example.com/new">
    <title>新文章</title>
    <link>https://example.com/new</link>
    <dc:date>2026-08-27T10:00:00Z</dc:date>
  </item>
</rdf:RDF>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(2));
      expect(
        articles.first.pubDate,
        DateTime.utc(2024, 1, 2, 3, 4, 5).millisecondsSinceEpoch,
      );
      expect(
        articles.last.pubDate,
        DateTime.utc(2026, 8, 27, 10).millisecondsSinceEpoch,
      );
    });

    test('RSS 2.0 的 pubDate 优先于 dc:date', () {
      // 两个都在时不能被 dc:date 顶掉——RSS 2.0 的正路是 pubDate。
      const xml = '''
<rss version="2.0" xmlns:dc="http://purl.org/dc/elements/1.1/">
  <channel>
    <item>
      <title>两种时间都有</title>
      <link>https://example.com/both</link>
      <pubDate>2026-03-04T05:06:07Z</pubDate>
      <dc:date>2020-01-01T00:00:00Z</dc:date>
    </item>
  </channel>
</rss>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(1));
      expect(
        articles.first.pubDate,
        DateTime.utc(2026, 3, 4, 5, 6, 7).millisecondsSinceEpoch,
      );
    });

    test('channel 内有 item 时不会再去根节点找（RSS 2.0 不受影响）', () {
      // 兼容 RSS 1.0 的做法是"channel 里找不到才退回根节点"。这条钉住优先级：
      // 结构正常的 RSS 2.0 只认 channel 里的那些，根节点下的野 item 不混进来。
      const xml = '''
<rss version="2.0">
  <channel>
    <item><title>正常文章</title><link>https://example.com/ok</link></item>
  </channel>
  <item><title>channel 外的野 item</title><link>https://example.com/stray</link></item>
</rss>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(1));
      expect(articles.first.title, '正常文章');
    });

    test('Atom 的 link 走 href 属性而非元素文本', () {
      const xml = '''
<feed xmlns="http://www.w3.org/2005/Atom">
  <entry>
    <title>Atom 链接</title>
    <link href="https://example.com/atom-target"/>
    <summary>摘要</summary>
  </entry>
</feed>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(1));
      expect(articles.first.link, 'https://example.com/atom-target');
    });

    test('enclosure 只在 type 是 image/* 时当配图', () {
      const xml = '''
<rss version="2.0">
  <channel>
    <item>
      <title>音频附件</title>
      <link>https://example.com/audio</link>
      <enclosure url="https://cdn.example.com/a.mp3" type="audio/mpeg"/>
    </item>
    <item>
      <title>图片附件</title>
      <link>https://example.com/image</link>
      <enclosure url="https://cdn.example.com/a.png" type="image/png"/>
    </item>
  </channel>
</rss>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(2));
      expect(articles[0].image, isNull);
      expect(articles[1].image, 'https://cdn.example.com/a.png');
    });

    test('没有 enclosure 和 media 时从 description 里抽第一个 img', () {
      const xml = '''
<rss version="2.0">
  <channel>
    <item>
      <title>正文内嵌图</title>
      <link>https://example.com/inline</link>
      <description>&lt;img src="https://cdn.example.com/inline.jpg"/&gt;正文</description>
    </item>
  </channel>
</rss>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(1));
      expect(articles.first.image, 'https://cdn.example.com/inline.jpg');
    });
  });

  group('xml 契约：容错边界', () {
    test('XML 格式错误时返回空列表而不是抛出', () {
      // XmlDocument.parse 会抛，RssService 兜成空列表。升级后若改成不抛、
      // 或抛别的类型，这条会失败。
      const broken = '<rss version="2.0"><channel><item><title>没闭合';

      expect(RssService.parseFeedXml(broken, feedUrl), isEmpty);
    });

    test('未知根元素返回空列表', () {
      const xml = '<html><body>这不是 Feed</body></html>';

      expect(RssService.parseFeedXml(xml, feedUrl), isEmpty);
    });

    test('缺 title 或 link 的条目被跳过，不影响其余条目', () {
      const xml = '''
<rss version="2.0">
  <channel>
    <item><link>https://example.com/no-title</link></item>
    <item><title>没有链接</title></item>
    <item>
      <title>完整条目</title>
      <link>https://example.com/ok</link>
    </item>
  </channel>
</rss>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(1));
      expect(articles.first.title, '完整条目');
    });

    test('声明了 UTF-8 的中文内容不出现乱码', () {
      const xml = '''<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0">
  <channel>
    <item>
      <title>中文标题：第一章 试炼</title>
      <link>https://example.com/zh</link>
      <description>正文含中文标点，。！？和英文 mixed text</description>
    </item>
  </channel>
</rss>
''';

      final articles = RssService.parseFeedXml(xml, feedUrl);

      expect(articles, hasLength(1));
      expect(articles.first.title, '中文标题：第一章 试炼');
      expect(articles.first.description, contains('，。！？'));
    });
  });
}
