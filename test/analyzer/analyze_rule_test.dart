import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_rule.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/utils/source_args_store.dart';
import 'package:legado_windows/utils/source_info_map_store.dart';
import 'package:legado_windows/utils/source_variable_store.dart';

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

  group('AnalyzeRule', () {
    late AnalyzeRule rule;

    setUp(() {
      rule = AnalyzeRule();
    });

    group('setContent', () {
      test('set HTML content', () {
        rule.setContent('<html><body><div>test</div></body></html>');
        expect(rule.getString('div'), 'test');
      });

      test('set JSON content', () {
        rule.setContent('{"name": "test", "value": 123}');
        expect(rule.getString(r'$.name'), 'test');
      });

      test('set Map content', () {
        rule.setContent({'name': 'test', 'value': 123});
        expect(rule.getString(r'$.name'), 'test');
      });
    });

    group('getString', () {
      test('CSS selector', () {
        rule.setContent('<html><body><p>paragraph</p></body></html>');
        expect(rule.getString('p'), 'paragraph');
      });

      test('XPath selector', () {
        rule.setContent('<html><body><p>paragraph</p></body></html>');
        expect(rule.getString('//p/text()'), 'paragraph');
      });

      test('JSONPath selector', () {
        rule.setContent('{"key": "value"}');
        expect(rule.getString(r'json:$.key'), 'value');
      });

      test('decodes HTML entities once by default and can preserve them', () {
        rule.setContent('{"value":"&amp; &#38; &#x41;"}');

        expect(rule.getString(r'json:$.value'), '& & A');
        expect(
          rule.getString(r'json:$.value', unescape: false),
          '&amp; &#38; &#x41;',
        );
      });

      test(
        'decodes entities from regex and JS scalar results',
        () {
          rule.setContent('&amp; &#38; &#x41;');
          expect(rule.getString(r':(&amp; &#38; &#x41;)'), '& & A');

          rule.setContent('seed');
          expect(rule.getString(r'@js:return "&amp; &#38; &#x41;";'), '& & A');
        },
        skip: !jsRuntimeAvailable,
      );

      test('empty rule returns empty', () {
        rule.setContent('<html><body></body></html>');
        expect(rule.getString(''), '');
      });

      test('null rule returns empty', () {
        rule.setContent('<html><body></body></html>');
        expect(rule.getString(null), '');
      });

      test('supports Legado regex replacement with URL option suffix', () {
        rule.setContent(
          '<html><body><a href="/chapter/1.html">Chapter</a></body></html>',
        );

        final result = rule.getString(r'a@href##$##,{"webView":true}');

        expect(result, '/chapter/1.html,{"webView":true}');
      });

      test('supports Legado regex replacement text', () {
        rule.setContent('<html><body><p>VIP Chapter</p></body></html>');

        final result = rule.getString('p@text##VIP##Free');

        expect(result, 'Free Chapter');
      });

      test('replacement regex does not consume content across lines', () {
        rule.setContent('''
          <html>
            <body>
              <div id="nr">
                正文第一段<br />
                免费小说广告<br />
                正文第二段
              </div>
            </body>
          </html>
        ''');

        final result = rule.getString(r'#nr@html##.*免费小说.*');

        expect(result, contains('正文第一段'));
        expect(result, contains('正文第二段'));
        expect(result, isNot(contains('免费小说广告')));
      });
    });

    group('getStringList', () {
      test('CSS selector list', () {
        rule.setContent('<html><body><li>a</li><li>b</li></body></html>');
        final result = rule.getStringList('li');
        expect(result.length, 2);
      });

      test('empty rule returns empty', () {
        rule.setContent('<html><body></body></html>');
        expect(rule.getStringList(''), isEmpty);
      });
    });

    group('getElementHtmlList', () {
      test('CSS selector keeps child markup for nested rules', () {
        rule.setContent(
          '<html><body><div class="bookbox"><a href="/book/1">Book</a></div></body></html>',
        );

        final result = rule.getElementHtmlList('.bookbox');

        expect(result.length, 1);
        expect(result.first, contains('<a href="/book/1">Book</a>'));

        final nestedRule = AnalyzeRule()..setContent(result.first);
        expect(nestedRule.getString('a'), 'Book');
        expect(nestedRule.getString('a@href'), '/book/1');
      });

      test('JSONPath keeps list items as valid JSON for nested rules', () {
        rule.setContent(
          '{"books":[{"name":"Book A","url":"/a"},{"name":"Book B","url":"/b"}]}',
        );

        final result = rule.getElementHtmlList(r'$.books[*]');

        expect(result.length, 2);
        final nestedRule = AnalyzeRule()..setContent(result.first);
        expect(nestedRule.getString(r'$.name'), 'Book A');
        expect(nestedRule.getString(r'$.url'), '/a');
      });

      test('JSON nested rules support bare field names', () {
        rule.setContent('{"text":"Episode 1","href":"/video/1/2"}');

        expect(rule.getString('text'), 'Episode 1');
        expect(rule.getString('href'), '/video/1/2');
      });

      test('supports book list prefix ordering', () {
        rule.setContent('<html><body><li>a</li><li>b</li></body></html>');

        expect(rule.getElementHtmlList('+li').length, 2);
        expect(rule.getElementHtmlList('-li').first, contains('b'));
      });

      test('supports chained descendant book list selector', () {
        rule.setContent('''
          <html>
            <body>
              <div class="bd">
                <section><div class="column-2">Book A</div></section>
                <section><div class="column-2">Book B</div></section>
              </div>
            </body>
          </html>
        ''');

        final result = rule.getElementHtmlList('.bd@.column-2');

        expect(result, hasLength(2));
        expect(result.first, contains('Book A'));
        expect(result.last, contains('Book B'));
      });

      test('supports Legado legacy dot index selector for toc list', () {
        rule.setContent('''
          <html>
            <body>
              <div class="chapter-list"><li>Ignored</li></div>
              <div class="chapter-list">
                <li><a href="/1">Chapter 1</a></li>
                <li><a href="/2">Chapter 2</a></li>
              </div>
            </body>
          </html>
        ''');

        final result = rule.getElementHtmlList('.chapter-list.1@li');

        expect(result, hasLength(2));
        expect(result.first, contains('Chapter 1'));
        expect(result.last, contains('Chapter 2'));
      });
    });

    group('mode detection', () {
      test('detect CSS mode', () {
        rule.setContent('<html><body><div>test</div></body></html>');
        expect(rule.getString('css:div'), 'test');
      });

      test('detect XPath mode', () {
        rule.setContent('<html><body><div>test</div></body></html>');
        expect(rule.getString('xpath://div/text()'), 'test');
      });

      test('detect mode prefix case-insensitively', () {
        rule.setContent('<html><body><div>test</div></body></html>');
        expect(rule.getString('@XPath://div/text()'), 'test');
        expect(rule.getString('@CSS:div'), 'test');
      });

      test('detect JSON mode', () {
        rule.setContent('{"key": "value"}');
        expect(rule.getString(r'json:$.key'), 'value');
      });
    });

    group('variables', () {
      test('put and get', () {
        rule.put('testKey', 'testValue');
        expect(rule.get('testKey'), 'testValue');
      });

      test('get non-existent returns empty', () {
        expect(rule.get('nonExistent'), '');
      });

      test('inline @put stores rule result before parsing remaining rule', () {
        rule.setContent('''
          <html>
            <body>
              <span id="token">VIP</span>
              <div class="name">Book VIP</div>
            </body>
          </html>
        ''');

        final result = rule.getString(
          r'@put:{"token":"#token@text"}.name@text##@get:{token}##',
        );

        expect(result, 'Book ');
        expect(rule.get('token'), 'VIP');
      });

      test('whole @get brace rule reads stored variable', () {
        rule
          ..setContent('<html></html>')
          ..put('token', 'abc');

        expect(rule.getString('@get:{token}'), 'abc');
        expect(rule.getStringList('@get:{token}'), ['abc']);
      });

      test(
        'JS can read book variables and persist java.put values',
        () {
          rule
            ..setContent('')
            ..setBook({'name': 'Demo', 'variable': '{"custom":"0"}'});

          final result = rule.getString(
            '@js:var old = book.getVariable("custom"); var globalOld = getVariable("custom"); java.put("custom", "1"); return old + ":" + globalOld + ":" + java.get("custom");',
          );

          expect(result, '0:0:1');
          expect(rule.storedVariables['custom'], '1');
        },
        skip: !jsRuntimeAvailable,
      );

      test('JS captures scoped source variable writes', () {
        SourceVariableStore.replaceAll({});
        rule
          ..setContent('')
          ..setSource({'variable': '{"token":"old"}'});

        final result = rule.getString(
          '@js:var old = source.getVariable("token"); source.putVariable("token", "new"); return old + ":" + source.getVariable("token");',
        );

        expect(result, 'old:new');
        expect(rule.storedSourceVariables['token'], 'new');
        expect(rule.storedVariables['token'], 'new');
      }, skip: !jsRuntimeAvailable);

      test(
        'JS source variables are shared across AnalyzeRule instances',
        () {
          SourceVariableStore.replaceAll({});
          final first = AnalyzeRule()
            ..setContent('')
            ..setSource({
              'bookSourceUrl': 'https://example.com',
              'variable': '{"token":"old"}',
            });

          final saved = first.getString(
            '@js:source.putVariable("token", "new"); return source.getVariable("token");',
          );

          final second = AnalyzeRule()
            ..setContent('')
            ..setSource({'bookSourceUrl': 'https://example.com'});
          final loaded = second.getString(
            '@js:return source.getVariable("token");',
          );

          expect(saved, 'new');
          expect(first.storedSourceVariables, {'token': 'new'});
          expect(loaded, 'new');
        },
        skip: !jsRuntimeAvailable,
      );

      test(
        'source variable bridge supports whole-map and keyed overloads',
        () {
          SourceVariableStore.replaceAll({});
          rule
            ..setContent('')
            ..setSource({
              'bookSourceUrl': 'https://example.com',
              'variable': '{"old":"value"}',
            });

          final replaced = rule.getString('''@js:
var before = source.getVariable();
source.setVariable('{"token":"abc","page":2}');
source.putVariable('extra', 'yes');
return before + '|' + source.getVariable() + '|' + source.getVariable('extra');
''');

          expect(
            replaced,
            '{"old":"value"}|{"token":"abc","page":2,"extra":"yes"}|yes',
          );
          expect(rule.storedSourceVariables, {
            'token': 'abc',
            'page': '2',
            'extra': 'yes',
          });
          expect(rule.storedVariables, {
            'token': 'abc',
            'page': '2',
            'extra': 'yes',
          });
        },
        skip: !jsRuntimeAvailable,
      );

      test(
        'source get and put use an independent map shared by rule instances',
        () async {
          SourceVariableStore.replaceAll({});
          SourceInfoMapStore.replaceAll({});
          const sourceUrl = 'https://example.com';
          final database = AppDatabase.forTesting(NativeDatabase.memory());
          addTearDown(database.close);
          final cacheDao = CacheDao(database);
          SourceInfoMapStore.attachCacheDao(cacheDao);
          addTearDown(() => SourceInfoMapStore.detachCacheDao(cacheDao));
          await database.select(database.caches).get();
          SourceVariableStore.saveInMemory(
            sourceUrl,
            '{"v":"1"}',
            persist: false,
          );
          final first = AnalyzeRule()
            ..setContent('')
            ..setSource({'bookSourceUrl': sourceUrl, 'variable': '{"v":"1"}'});

          final written = first.getString('''@js:
source.put('session', 'abc');
return source.get('session') + ':' + source.getVariable('v');
''');
          final second = AnalyzeRule()
            ..setContent('')
            ..setSource({'bookSourceUrl': sourceUrl});

          expect(written, 'abc:1');
          expect(second.getString('@js:return source.get("session");'), 'abc');
          expect(SourceInfoMapStore.infoMapForSourceUrl(sourceUrl), {
            'session': 'abc',
          });
          await Future<void>.delayed(const Duration(milliseconds: 20));
          final persisted = await cacheDao.getCacheValue(
            SourceInfoMapStore.cacheKey(sourceUrl),
          );
          expect(persisted, '{"session":"abc"}');
          await SourceInfoMapStore.load(cacheDao, sourceUrl);
          expect(SourceInfoMapStore.infoMapForSourceUrl(sourceUrl), {
            'session': 'abc',
          });
          expect(
            SourceVariableStore.variableForSourceUrl(sourceUrl),
            '{"v":"1"}',
          );
        },
        skip: !jsRuntimeAvailable,
      );

      test(
        'source state overloads delete keys without crossing namespaces',
        () {
          SourceVariableStore.replaceAll({});
          SourceInfoMapStore.replaceAll({});
          const sourceUrl = 'https://example.com';
          final rule = AnalyzeRule()
            ..setContent('')
            ..setSource({
              'bookSourceUrl': sourceUrl,
              'variable': '{"token":"abc","keep":"yes"}',
            });

          final result = rule.getString('''@js:
source.putVariable('token', null);
source.put('session', 'abc');
source.put('session', null);
source.setVariable(null);
return source.getVariable() + '|' + source.get('session');
''');

          expect(result, '{}|');
          expect(rule.storedSourceVariables, isEmpty);
          expect(SourceVariableStore.variableForSourceUrl(sourceUrl), isNull);
          expect(SourceInfoMapStore.infoMapForSourceUrl(sourceUrl), isEmpty);
        },
        skip: !jsRuntimeAvailable,
      );

      test(
        'JS content bridge exposes src and captures startBrowser',
        () {
          rule
            ..setContent(
              '<iframe src="/player?url=https%3A%2F%2Fexample.com%2Fv.m3u8"></iframe>',
            )
            ..setBook({'name': 'Video'})
            ..setChapter({'title': 'Episode 1'});

          final result = rule.getString(r'''@js:
var iframe = src.match(/<iframe[^>]*src="([^"]+)"/);
var videoUrl = '';
if (iframe) {
  var m = iframe[1].match(/[?&]url=([^&]+)/);
  if (m) videoUrl = decodeURIComponent(m[1]);
}
java.startBrowser(videoUrl, book.name + ' - ' + chapter.title);
return '直链:' + videoUrl;
''');

          expect(result, '直链:https://example.com/v.m3u8');
          expect(rule.startBrowserRequests, hasLength(1));
          expect(
            rule.startBrowserRequests.first.url,
            'https://example.com/v.m3u8',
          );
          expect(rule.startBrowserRequests.first.title, 'Video - Episode 1');
        },
        skip: !jsRuntimeAvailable,
      );

      test(
        'JS browser bridge exposes startBrowserAwait response shape',
        () {
          rule.setContent('');

          final result = rule.getString(r'''@js:
var res = java.startBrowserAwait('https://verify.example.com/captcha', 'Verify', false);
return res.url + '|' + res.body() + '|' + res.code() + '|' + res.message() + '|' + res.isSuccessful();
''');

          expect(result, 'https://verify.example.com/captcha||200|OK|true');
          expect(rule.startBrowserRequests, hasLength(1));
          expect(
            rule.startBrowserRequests.first.url,
            'https://verify.example.com/captcha',
          );
          expect(rule.startBrowserRequests.first.title, 'Verify');
          expect(rule.startBrowserRequests.first.awaitResult, isTrue);
          expect(rule.startBrowserRequests.first.refetchAfterSuccess, isFalse);
        },
        skip: !jsRuntimeAvailable,
      );

      test(
        'pure js tag rule returns evaluated value directly',
        () {
          rule.setContent('<div>unused</div>');

          final result = rule.getString('<js>result = "intro text";</js>');

          expect(result, 'intro text');
        },
        skip: !jsRuntimeAvailable,
      );

      test('JS java.getString reads current HTML content', () {
        rule
          ..setContent('''
          <html>
            <body>
              <div class="page-content">
                <p>&nbsp;&nbsp;2026年<img src="/toimg/data/3043454467.png"><br><br>正文</p>
              </div>
            </body>
          </html>
        ''')
          ..setBook({'name': 'Book'})
          ..setChapter({'title': 'Chapter'});

        final result = rule.getString(r'''
          <js>
          function x(a, b) {
            result = String(result).replace(a, b);
          }
          result = java.getString('.page-content@tag.p.0@html');
          x(/[\r\n]?[\t ]*<img .+?toimg\/data\/([^\.]+)[^>]+>[\t ]*[\r\n]?/g, "#$1#");
          "\r\n" + result + "hereispagebreak";
          </js>
        ''');

        expect(result, contains('2026年#3043454467#'));
        expect(result, contains('正文'));
        expect(result, endsWith('hereispagebreak'));
      }, skip: !jsRuntimeAvailable);

      test(
        'JS java.getString preserves or decodes entities by its unescape argument',
        () {
          rule.setContent('{"value":"&amp; &#38; &#x41;"}');

          expect(rule.evalJS(r'''java.getString('json:$.value')'''), '& & A');
          expect(
            rule.evalJS(r'''java.getString('json:$.value', false, false)'''),
            '&amp; &#38; &#x41;',
          );
          expect(
            rule.evalJS(r'''java.getString('json:$.value', false, true)'''),
            '& & A',
          );
        },
        skip: !jsRuntimeAvailable,
      );

      test(
        'pure js tag element list returns virtual chapters',
        () {
          rule.setContent('<html></html>');

          final result = rule.getElementHtmlList('<js>[1]</js>');

          expect(result, ['1']);
        },
        skip: !jsRuntimeAvailable,
      );

      test('simple pure js tag element list has a fallback', () {
        rule.setContent('<html></html>');

        final result = rule.getElementHtmlList('<js>[1]</js>');

        expect(result, ['1']);
      });

      test(
        'pure js tag can read injected book in nested field rules',
        () {
          rule
            ..setContent('1')
            ..setBook({'name': 'Demo Book'});

          final result = rule.getString('<js>book.name</js>');

          expect(result, 'Demo Book');
        },
        skip: !jsRuntimeAvailable,
      );

      test('simple pure js tag can read injected book through fallback', () {
        rule
          ..setContent('1')
          ..setBook({'name': 'Demo Book'});

        final result = rule.getString('<js>book.name</js>');

        expect(result, 'Demo Book');
      });

      test(
        'simple pure js tag can derive gallery url from baseUrl fallback',
        () {
          final rule = AnalyzeRule(
            baseUrl: 'https://www.wn06.cfd/photos-index-aid-369744.html',
          )..setContent('1');

          final result = rule.getString('''<js>
num=String(baseUrl).match(/\\d+.html/)[0].split('.')[0];
url=String(baseUrl).split(',')[0];
url.replace('index','gallery');
</js>''');

          expect(result, 'https://www.wn06.cfd/photos-gallery-aid-369744.html');
        },
      );

      test(
        'JS element list returns JSON items for nested rules',
        () {
          rule.setContent('<html></html>');

          final result = rule.getElementHtmlList(
            '@js:var list = []; list.push({text:"Episode 1", href:"/video/1/2"}); list',
          );

          expect(result, hasLength(1));
          final nested = AnalyzeRule()..setContent(result.first);
          expect(nested.getString('text'), 'Episode 1');
          expect(nested.getString('href'), '/video/1/2');
          expect(nested.getString(r'$.text'), 'Episode 1');
          expect(nested.getString(r'$.href'), '/video/1/2');
        },
        skip: !jsRuntimeAvailable,
      );

      test(
        'JS element list supports helper functions before final expression',
        () {
          rule.setContent('<html></html>');

          final result = rule.getElementHtmlList(
            '@js:function name(v) { return "Episode " + v; }\nvar list = [{text:name(2), href:"/video/1/3"}];\nlist',
          );

          expect(result, hasLength(1));
          final nested = AnalyzeRule()..setContent(result.first);
          expect(nested.getString('text'), 'Episode 2');
          expect(nested.getString('href'), '/video/1/3');
        },
        skip: !jsRuntimeAvailable,
      );

      test(
        'JS element list keeps logical operators inside script',
        () {
          rule
            ..setContent(
              '<div id="grid-0"><a href="/video/1/2">Episode 1</a></div>',
            )
            ..setBook({'intro': 'line 0'});

          final result = rule.getElementHtmlList(r'''@js:
var match = String(book.intro).match(/line (\d+)/);
var index = (match && match[1]) ? match[1] : '0';
var ok = (index === '0' || index === '1');
var list = ok ? [{text:"Episode " + index, href:"/video/1/2"}] : [];
list
''');

          expect(result, hasLength(1));
          final nested = AnalyzeRule()..setContent(result.first);
          expect(nested.getString('text'), 'Episode 0');
          expect(nested.getString('href'), '/video/1/2');
        },
        skip: !jsRuntimeAvailable,
      );

      test(
        'JS args API keeps values during AnalyzeRule lifecycle',
        () {
          SourceArgsStore.replaceAll({});
          rule.setContent('');

          final saved = rule.getString(
            '@js:java.saveArgs("token", "abc"); java.saveArgs({page:"2"}); return java.getArgs("token") + ":" + java.getArgs("page");',
          );
          final loaded = rule.getString(
            '@js:return getArgs("token") + ":" + java.getArgs("page");',
          );

          expect(saved, 'abc:2');
          expect(loaded, 'abc:2');
        },
        skip: !jsRuntimeAvailable,
      );

      test(
        'JS args API shares source-scoped values across AnalyzeRule instances',
        () {
          SourceArgsStore.replaceAll({});
          final first = AnalyzeRule()
            ..setContent('')
            ..setSource({'bookSourceUrl': 'https://example.com'});

          final saved = first.getString(
            '@js:java.saveArgs("token", "abc"); return java.getArgs("token");',
          );

          final second = AnalyzeRule()
            ..setContent('')
            ..setSource({'bookSourceUrl': 'https://example.com'});
          final loaded = second.getString('@js:return getArgs("token");');

          expect(saved, 'abc');
          expect(first.storedArgs, {'token': 'abc'});
          expect(loaded, 'abc');
        },
        skip: !jsRuntimeAvailable,
      );
    });

    group('链式规则中间阶段返回空', () {
      const html = '''
        <html><body>
          <div class="b"><a href="/from-b.html">B</a></div>
        </body></html>
      ''';

      test('前段选择器失配时，JS 阶段不应拿到整页 HTML', () {
        // 站点没有 .missing 这个元素时，链式的 JS 阶段应当拿到空值。
        // 此前「非空才推进 result」会让 result 停在原始页面内容，
        // JS 里的 result 被绑定成整页 HTML，书源常见的
        // `for (let i in result) {...} result` 会把整页 HTML 原样返回，
        // 被上层当成下一页地址，拼出畸形 URL 后雪球式请求。
        final rule = AnalyzeRule(baseUrl: 'https://example.com/book/1.html')
          ..setContent(html);

        final result = rule.getString('.missing@tag.a@href@js:result');

        expect(result, isEmpty, reason: '前段失配应得到空值，而不是整页 HTML');
      }, skip: !jsRuntimeAvailable);

      test('|| 备选仍然生效：前一个候选失配时用后一个', () {
        // 备选依赖的也是「失败候选不消耗内容」，修链式时不能破坏这条。
        final rule = AnalyzeRule(baseUrl: 'https://example.com/book/1.html')
          ..setContent(html);

        expect(rule.getString('.a@tag.a@href||.b@tag.a@href'), '/from-b.html');
      });

      test('|| 与 @js: 混用时备选仍然生效', () {
        final rule = AnalyzeRule(baseUrl: 'https://example.com/book/1.html')
          ..setContent(html);

        expect(
          rule.getString('.a@tag.a@href||.b@tag.a@href@js:result'),
          '/from-b.html',
        );
      }, skip: !jsRuntimeAvailable);

      test('前一个备选的链式整体失败后，仍会回退到后一个备选', () {
        // 第一个候选是 .missing@href@js:result，整条链失败并把 result 推进成空；
        // 进入第二个候选时必须重置回原始内容，否则没有内容可匹配。
        final rule = AnalyzeRule(baseUrl: 'https://example.com/book/1.html')
          ..setContent(html);

        expect(
          rule.getString('.missing@tag.a@href@js:result||.b@tag.a@href'),
          '/from-b.html',
        );
      }, skip: !jsRuntimeAvailable);
    });
  });
}
