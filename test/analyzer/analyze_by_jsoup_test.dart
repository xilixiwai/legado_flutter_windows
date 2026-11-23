import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_by_jsoup.dart';

void main() {
  final html = '''
  <html>
  <body>
    <div id="content">
      <h1 class="title">Main Title</h1>
      <p class="text">First paragraph</p>
      <p class="text">Second paragraph</p>
      <ul>
        <li>Item 1</li>
        <li>Item 2</li>
        <li>Item 3</li>
      </ul>
      <a href="https://example.com">Link</a>
    </div>
    <div id="footer">
      <p>Footer text</p>
    </div>
  </body>
  </html>
  ''';

  group('AnalyzeByJSoup', () {
    group('getStringList', () {
      test('simple selector', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('p.text');
        expect(result.length, 2);
        expect(result[0], 'First paragraph');
        expect(result[1], 'Second paragraph');
      });

      test('tag selector', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('li');
        expect(result.length, 3);
        expect(result[0], 'Item 1');
      });

      test('id selector', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('#content h1');
        expect(result, ['Main Title']);
      });

      test('empty rule returns empty', () {
        final analyzer = AnalyzeByJSoup(html);
        expect(analyzer.getStringList(''), isEmpty);
      });

      test('no match returns empty', () {
        final analyzer = AnalyzeByJSoup(html);
        expect(analyzer.getStringList('.nonexistent'), isEmpty);
      });
    });

    group('getString', () {
      test('returns list of strings', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getString('li');
        expect(result.length, 3);
      });
    });

    group('getElementHtmlList', () {
      test('preserves matched element structure for nested parsing', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getElementHtmlList('#content');
        expect(result.length, 1);
        expect(result.first, contains('<h1 class="title">Main Title</h1>'));
        expect(
          result.first,
          contains('<a href="https://example.com">Link</a>'),
        );
      });
    });

    group('getStringFirst', () {
      test('returns first match', () {
        final analyzer = AnalyzeByJSoup(html);
        expect(analyzer.getStringFirst('li'), 'Item 1');
      });

      test('returns empty for no match', () {
        final analyzer = AnalyzeByJSoup(html);
        expect(analyzer.getStringFirst('.nonexistent'), '');
      });
    });

    group('chained rules', () {
      test('chained with @', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('#content@li');
        expect(result.length, 3);
        expect(result[0], 'Item 1');
      });

      test('Legado id selector works before chained rules', () {
        final analyzer = AnalyzeByJSoup(html);

        final result = analyzer.getStringList('id.content@li');

        expect(result, ['Item 1', 'Item 2', 'Item 3']);
      });

      test('chained multiple levels', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('div@p.text');
        expect(result.length, 2);
      });

      test('chained class selector searches descendants like JSoup', () {
        const sourceHtml = '''
        <div class="bd">
          <section>
            <div class="column-2">Book A</div>
          </section>
          <article>
            <div class="column-2">Book B</div>
          </article>
        </div>
        ''';
        final analyzer = AnalyzeByJSoup(sourceHtml);

        final result = analyzer.getElementHtmlList('.bd@.column-2');

        expect(result, hasLength(2));
        expect(result.first, contains('Book A'));
        expect(result.last, contains('Book B'));
      });

      test('legacy dot index selector works before chained rule', () {
        const sourceHtml = '''
        <div class="chapter-list"><li>Ignored</li></div>
        <div class="chapter-list">
          <li><a href="/1">Chapter 1</a></li>
          <li><a href="/2">Chapter 2</a></li>
        </div>
        ''';
        final analyzer = AnalyzeByJSoup(sourceHtml);

        final result = analyzer.getStringList('.chapter-list.1@li@a@text');

        expect(result, ['Chapter 1', 'Chapter 2']);
      });
    });

    group('index filtering', () {
      test('first element', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('li[0]');
        expect(result, ['Item 1']);
      });

      test('last element', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('li[-1]');
        expect(result, ['Item 3']);
      });

      test('range [0:2]', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('li[0:2]');
        expect(result.length, 3);
        expect(result[0], 'Item 1');
        expect(result[1], 'Item 2');
        expect(result[2], 'Item 3');
      });

      test('bracket multi-index preserves requested order', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('li[0,2,-1]');
        expect(result, ['Item 1', 'Item 3']);
      });

      test('bracket exclude index filters selected elements', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('li[!1]');
        expect(result, ['Item 1', 'Item 3']);
      });

      test('root index selects current children before chained rule', () {
        const sourceHtml = '''
        <section><li>Ignored</li></section>
        <section><li>Chapter A</li><li>Chapter B</li></section>
        ''';
        final analyzer = AnalyzeByJSoup(sourceHtml);

        final result = analyzer.getStringList('[1]@li@text');

        expect(result, ['Chapter A', 'Chapter B']);
      });

      test('legacy root dot index selects a direct body child', () {
        const sourceHtml = '<li>A</li><li>B</li>';
        final analyzer = AnalyzeByJSoup(sourceHtml);

        expect(analyzer.getStringList('.0'), ['A']);
      });

      test('legacy root exclude index excludes a direct body child', () {
        const sourceHtml = '<li>A</li><li>B</li>';
        final analyzer = AnalyzeByJSoup(sourceHtml);

        expect(analyzer.getStringList('!0'), ['B']);
      });

      test('plain class selector keeps CSS semantics', () {
        const sourceHtml =
            '<div class="entry">A</div><div class="entry">B</div>';
        final analyzer = AnalyzeByJSoup(sourceHtml);

        expect(analyzer.getStringList('.entry'), ['A', 'B']);
      });

      test('legacy exclude index selector supports tag rules', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('tag.li!1@text');
        expect(result, ['Item 1', 'Item 3']);
      });

      test('legacy colon index selector supports multiple indexes', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('tag.li:0:2@text');
        expect(result, ['Item 1', 'Item 3']);
      });

      test('bracket range can reverse element order', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('li[-1:0]');
        expect(result, ['Item 3', 'Item 2', 'Item 1']);
      });

      test('negative step is offset by list length', () {
        const sourceHtml = '''
        <ul>
          <li>A</li><li>B</li><li>C</li>
          <li>D</li><li>E</li><li>F</li>
        </ul>
        ''';
        final analyzer = AnalyzeByJSoup(sourceHtml);

        expect(analyzer.getStringList('li[0:5:-2]'), ['A', 'E']);
      });
    });

    group('class filter', () {
      test('filter by class', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('div@.text');
        expect(result.length, 2);
      });

      test('Legado class rule with tag and class name', () {
        const sourceHtml = '''
        <ul>
          <li class="gallary_item">Album A</li>
          <li class="gallary_item">Album B</li>
        </ul>
        ''';
        final analyzer = AnalyzeByJSoup(sourceHtml);
        final result = analyzer.getStringList('class.li gallary_item');
        expect(result, ['Album A', 'Album B']);
      });

      test('Legado class rule with multiple class tokens', () {
        const sourceHtml = '''
        <div class="li gallary_item">Album A</div>
        <div class="li">Other</div>
        ''';
        final analyzer = AnalyzeByJSoup(sourceHtml);
        final result = analyzer.getStringList('class.li gallary_item');
        expect(result, ['Album A']);
      });

      test('Legado class rule with tag and descendant class', () {
        const sourceHtml = '''
        <li><a class="gallary_item">Album A</a></li>
        <li><a class="other">Other</a></li>
        ''';
        final analyzer = AnalyzeByJSoup(sourceHtml);
        final result = analyzer.getStringList('class.li gallary_item');
        expect(result, ['Album A']);
      });

      test('legacy dot index selector supports normal CSS prefixes', () {
        const sourceHtml = '''
        <div class="bd">Summary A</div>
        <div class="bd">Summary B</div>
        <div class="bd">Summary C</div>
        <ul class="list"><li>Latest</li></ul>
        <ul class="list"><li>Other</li></ul>
        ''';
        final analyzer = AnalyzeByJSoup(sourceHtml);

        expect(analyzer.getStringList('.bd.2@text'), ['Summary C']);
        expect(analyzer.getStringList('ul.list.0@li@text'), ['Latest']);
      });
    });

    group('text. rules match own text only', () {
      const pagedHtml = '''
      <html><body>
        <div id="nr">正文内容</div>
        <div class="nav">
          <a href="/read/1/1.html">上一页</a>
          <a href="/read/1/3.html">下一页</a>
        </div>
      </body></html>
      ''';

      test('text.xxx@href 取到的是带 href 的 a 而非祖先', () {
        final analyzer = AnalyzeByJSoup(pagedHtml);
        final result = analyzer.getStringList('text.下一页@href');
        expect(result, ['/read/1/3.html']);
      });

      test('text.xxx 只命中直接包含该文本的元素', () {
        final analyzer = AnalyzeByJSoup(pagedHtml);
        final result = analyzer.getStringList('text.下一页');
        expect(result, ['下一页']);
      });

      test('文本不存在时返回空', () {
        final analyzer = AnalyzeByJSoup(pagedHtml);
        expect(analyzer.getStringList('text.没有这个词@href'), isEmpty);
      });
    });

    group('combination rules', () {
      test('&& combines results', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('h1&&p.text');
        expect(result.length, 3);
        expect(result.contains('Main Title'), true);
        expect(result.contains('First paragraph'), true);
      });

      test('|| returns first non-empty', () {
        final analyzer = AnalyzeByJSoup(html);
        final result = analyzer.getStringList('.nonexistent||li');
        expect(result.length, 3);
      });
    });
  });
}
