import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/data/entities/rule/book_info_rule.dart';
import 'package:legado_windows/data/entities/rule/explore_rule.dart';
import 'package:legado_windows/data/entities/rule/search_rule.dart';
import 'package:legado_windows/model/book_info.dart';
import 'package:legado_windows/model/web_book.dart';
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

  group('source variable writeback', () {
    const source = BookSource(
      bookSourceUrl: 'https://example.com',
      bookSourceName: 'variable source',
      variable: '{"token":"old"}',
    );

    setUp(() {
      SourceVariableStore.replaceAll({});
    });

    test('captures source variables from book info rules', () {
      final variables = BookInfoService.parseBookInfoSourceVariablesForTest(
        content: '<html><h1>Demo</h1></html>',
        source: source,
        bookUrl: 'https://example.com/book/1',
        bookInfoRule: const BookInfoRule(
          name:
              '@js:var old = source.getVariable("token"); source.putVariable("token", old + "-info"); return "Demo";',
          author: '@js:return "Author";',
        ),
      );

      expect(variables, {'token': 'old-info'});
    }, skip: !jsRuntimeAvailable);

    test(
      'captures source variables from search list rules',
      () {
        final variables = WebBook.parseSearchSourceVariablesForTest(
          content: '<html></html>',
          source: source,
          searchRule: const SearchRule(
            bookList:
                '@js:source.putVariable("token", source.getVariable("token") + "-search"); [{name:"Demo", href:"/book/1"}]',
            name: 'name',
            author: '@js:return "Author";',
            bookUrl: 'href',
          ),
        );

        expect(variables, {'token': 'old-search'});
      },
      skip: !jsRuntimeAvailable,
    );

    test(
      'captures source variables from explore list rules',
      () {
        final variables = WebBook.parseExploreSourceVariablesForTest(
          content: '<html></html>',
          source: source,
          exploreRule: const ExploreRule(
            bookList:
                '@js:source.putVariable("token", source.getVariable("token") + "-explore"); [{name:"Demo", href:"/book/1"}]',
            name: 'name',
            author: '@js:return "Author";',
            bookUrl: 'href',
          ),
        );

        expect(variables, {'token': 'old-explore'});
      },
      skip: !jsRuntimeAvailable,
    );
  });
}
