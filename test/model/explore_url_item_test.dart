import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/model/explore_url_item.dart';
import 'package:legado_windows/utils/source_info_map_store.dart';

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

  tearDown(() {
    SourceInfoMapStore.replaceAll({});
  });

  group('ExploreUrlItem', () {
    test('parses text categories compatible with upstream Legado', () {
      final result = ExploreUrlItem.parse(
        '排行::/top/allvisit_1/\n完本::/top/fullflag_1/',
        'http://wap.ujxsw.org',
      );

      expect(result.length, 2);
      expect(result.first.title, '排行');
      expect(result.first.url, 'http://wap.ujxsw.org/top/allvisit_1/');
      expect(result[1].title, '完本');
    });

    test('parses group headers and && separators', () {
      final result = ExploreUrlItem.parse(
        '排行榜&&总榜::/top/allvisit_1/&&分类&&玄幻::/xuanhuan/',
        'http://wap.ujxsw.org',
      );

      expect(result.length, 4);
      expect(result.first.isHeader, isTrue);
      expect(result[1].url, 'http://wap.ujxsw.org/top/allvisit_1/');
      expect(result[2].isHeader, isTrue);
      expect(result[3].title, '玄幻');
    });

    test('parses json categories and resolves relative urls', () {
      final result = ExploreUrlItem.parse(
        '[{"title":"排行","url":"/top/allvisit_1/"}]',
        'http://wap.ujxsw.org',
      );

      expect(result.single.title, '排行');
      expect(result.single.url, 'http://wap.ujxsw.org/top/allvisit_1/');
    });

    test('keeps Legado POST options when resolving relative json category url', () {
      final result = ExploreUrlItem.parse(
        '[{"title":"API","url":"/api/cate/,{\\"method\\":\\"POST\\",\\"body\\":\\"{\\\\\\"page\\\\\\":{{page}}}\\"}"}]',
        'https://example.com',
      );

      expect(
        result.single.url,
        'https://example.com/api/cate/,{"method":"POST","body":"{\\"page\\":{{page}}}"}',
      );
    });

    test('keeps page template markers when resolving relative urls', () {
      final result = ExploreUrlItem.parse(
        '[{"title":"榜单","url":"/top/allvisit_{{page}}/"}]',
        'http://wap.ujxsw.org/##@鱼',
      );

      expect(result.single.url, 'http://wap.ujxsw.org/top/allvisit_{{page}}/');
      expect(result.single.url, isNot(contains('%7B%7Bpage%7D%7D')));
    });
    test('does not resolve dynamic js explore rule as relative url', () {
      const rule = "@js:return '/top/allvisit_1/'";

      final result = ExploreUrlItem.parse(rule, 'https://example.com');

      expect(result.single.url, rule);
      expect(result.single.url, isNot(startsWith('https://example.com/')));
    });

    test('parses static dynamic ui newUrl calls', () {
      const rule =
          '@js:java.pushUI(java.newTitle("Rank"));java.pushUI(java.newUrl("Hot","/top/allvisit_{{page}}/"));';

      final result = ExploreUrlItem.parse(rule, 'https://example.com');

      expect(result.length, 2);
      expect(result[0].title, 'Rank');
      expect(result[0].isHeader, isTrue);
      expect(result[1].title, 'Hot');
      expect(result[1].url, 'https://example.com/top/allvisit_{{page}}/');
    });

    test('parses dynamic ui json result', () {
      const rule =
          '@js:return \'[{"title":"Rank","url":""},{"title":"Hot","url":"/top/hot_{{page}}/"}]\'';

      final result = ExploreUrlItem.parse(rule, 'https://example.com');

      expect(result.length, 2);
      expect(result[1].url, 'https://example.com/top/hot_{{page}}/');
    });

    test(
      'keeps dynamic toggle and select controls with their state and options',
      () {
        const rule = r'''
@js:return '[
  {"type":"toggle","title":"Finished","url":"/full","checked":true},
  {"type":"select","title":"Genre","options":[
    {"label":"Fantasy","value":"x","url":"/x"},
    {"label":"Urban","value":"d","url":"/d"}
  ]}
]'
''';

        final result = ExploreUrlItem.parse(rule, 'https://example.com');

        expect(result.length, 2);
        expect(result[0].type, ExploreUrlItemType.toggle);
        expect(result[0].isToggle, isTrue);
        expect(result[0].toggleValue, isTrue);
        expect(result[0].url, 'https://example.com/full');
        expect(result[1].type, ExploreUrlItemType.select);
        expect(result[1].isSelect, isTrue);
        expect(result[1].options.map((option) => option.label), [
          'Fantasy',
          'Urban',
        ]);
        expect(result[1].options.first.value, 'x');
        expect(result[1].options.first.url, 'https://example.com/x');
      },
      skip: !jsRuntimeAvailable,
    );

    test('preserves control types in static dynamic UI fallback', () {
      const rule =
          '@js:java.pushUI(java.newToggle("Finished","/full"));java.pushUI(java.newSelect("Genre","/genre"));';

      final result = ExploreUrlItem.parse(rule, 'https://example.com');

      expect(result.length, 2);
      expect(result[0].type, ExploreUrlItemType.toggle);
      expect(result[0].url, 'https://example.com/full');
      expect(result[1].type, ExploreUrlItemType.select);
      expect(result[1].url, 'https://example.com/genre');
    });

    test(
      'preserves toggle and select controls emitted by dynamic UI helpers',
      () {
        const rule = r'''
@js:
java.pushUI(java.newToggle("Finished", "/full", {checked: true}));
java.pushUI(java.newSelect("Genre", [
  {label: "Fantasy", value: "x", url: "/x"},
  {label: "Urban", value: "d", url: "/d"}
], {}));
''';

        final result = ExploreUrlItem.parse(rule, 'https://example.com');

        expect(result.length, 2);
        expect(result[0].type, ExploreUrlItemType.toggle);
        expect(result[0].toggleValue, isTrue);
        expect(result[0].url, 'https://example.com/full');
        expect(result[1].type, ExploreUrlItemType.select);
        expect(result[1].options.length, 2);
        expect(result[1].options.last.url, 'https://example.com/d');
      },
      skip: !jsRuntimeAvailable,
    );

    test(
      'parses dynamic comic categories from the final expression',
      () {
        const rule = r'''
@js:
var result = [];
var push = (title, url, size) => result.push({
  title: title,
  url: url,
  style: {
    layout_flexGrow: 1,
    layout_flexBasisPercent: size
  }
});
push("Categories", null, 1);
const cats = [
  ["Completed", "comic_sort=wanjie"],
  ["Ongoing", "comic_sort=lianzai"]
];
cats.forEach(c => push(
  c[0],
  "/api/getsortlist?" + c[1] + "&page={{page}}&size=20",
  0.25
));
JSON.stringify(result);
''';

        final result = ExploreUrlItem.parse(rule, 'https://www.kanman.com');

        expect(result.length, 3);
        expect(result.first.title, 'Categories');
        expect(result.first.isHeader, isTrue);
        expect(result[1].title, 'Completed');
        expect(
          result[1].url,
          'https://www.kanman.com/api/getsortlist?comic_sort=wanjie&page={{page}}&size=20',
        );
        expect(result[1].flexBasisPercent, 0.25);
        expect(result[2].title, 'Ongoing');
      },
      skip: !jsRuntimeAvailable,
    );

    test(
      'persists dynamic explore infoMap values across executions',
      () {
        const sourceUrl = 'https://example.com';
        const saveRule =
            '@js:infoMap.put("token", "abc"); infoMap.save(); return JSON.stringify([{title:"Save", url:"/save"}]);';
        const loadRule =
            '@js:return JSON.stringify([{title:"Token " + infoMap.get("token"), url:"/load"}]);';

        final saved = ExploreUrlItem.parse(saveRule, sourceUrl);
        final loaded = ExploreUrlItem.parse(loadRule, sourceUrl);

        expect(saved.single.title, 'Save');
        expect(SourceInfoMapStore.infoMapForSourceUrl(sourceUrl), {
          'token': 'abc',
        });
        expect(loaded.single.title, 'Token abc');
      },
      skip: !jsRuntimeAvailable,
    );
  });
}
