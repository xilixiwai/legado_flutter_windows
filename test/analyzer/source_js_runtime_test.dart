import 'dart:convert';

import 'package:flutter_js/flutter_js.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_rule.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/analyzer/source_js_binding.dart';

void main() {
  setUp(() {
    JsRuntime.configureForTesting(enableFetchPolyfill: false);
    JsRuntime.resetLibraryCacheForTesting();
  });
  tearDown(JsRuntime.resetLibraryCacheForTesting);

  test(
    'binding inherits asynchronous work and clears mismatched sources',
    () async {
      final library = _library('A', 'var helper = 1;');
      expect(SourceJsBinding.current, isNull);
      await SourceJsBinding.run(library, () async {
        await Future<void>.value();
        expect(SourceJsBinding.current, same(library));
        expect(SourceJsBinding.matchesSource('A'), isTrue);
        expect(SourceJsBinding.forSource('B'), isNull);
        SourceJsBinding.runForSource('B', () {
          expect(SourceJsBinding.current, isNull);
        });
        expect(SourceJsBinding.current, same(library));
      });
      expect(SourceJsBinding.current, isNull);
    },
  );

  test(
    'var function let const and closure state initialize once per realm',
    () {
      final library = _library('A', '''
      var initializations = (globalThis.initializations || 0) + 1;
      var ordinary = 'var';
      let lexical = 'let';
      const immutable = 'const';
      var next = (function() {
        let captured = 0;
        return function() { return ++captured; };
      })();
      function inspect() {
        return [ordinary, lexical, immutable, next(), initializations,
                source.id, book.name, result, page, key, typeof optional];
      }
    ''');
      JsRuntime? firstRuntime;
      final first = SourceJsBinding.run(library, () {
        final runtime = JsRuntime.acquire();
        firstRuntime = runtime;
        try {
          return jsonDecode(
            runtime.evaluateWithContext(
                  'JSON.stringify(inspect())',
                  globals: {
                    'source': {'id': 'A'},
                    'book': {'name': 'first-book'},
                    'result': 'first-result',
                    'page': 1,
                    'key': 'first-key',
                    'optional': 'first-only',
                  },
                )
                as String,
          );
        } finally {
          JsRuntime.release(runtime);
        }
      });
      expect(first, [
        'var',
        'let',
        'const',
        1,
        1,
        'A',
        'first-book',
        'first-result',
        1,
        'first-key',
        'string',
      ]);

      SourceJsBinding.run(library, () {
        final runtime = JsRuntime.acquire();
        try {
          expect(runtime, same(firstRuntime));
          final second = jsonDecode(
            runtime.evaluateWithContext(
                  'let lexical = "rule-local"; JSON.stringify(inspect())',
                  globals: {
                    'source': {'id': 'A'},
                    'book': {'name': 'second-book'},
                    'result': 'second-result',
                    'page': 2,
                    'key': 'second-key',
                  },
                )
                as String,
          );
          expect(second, [
            'var',
            'let',
            'const',
            2,
            1,
            'A',
            'second-book',
            'second-result',
            2,
            'second-key',
            'undefined',
          ]);
          expect(runtime.evaluate('typeof source'), 'undefined');
          expect(runtime.evaluate('lexical'), 'let');
        } finally {
          JsRuntime.release(runtime);
        }
      });
    },
  );

  test(
    'identical libraries intentionally isolate state by source on Windows',
    () {
      const script = 'var count = 0; function next(){ return ++count; }';
      final a = _library('A', script, cacheKey: 'same-library');
      final b = _library('B', script, cacheKey: 'same-library');
      expect(_evaluate(a, 'next()'), '1');
      expect(_evaluate(a, 'next()'), '2');
      expect(_evaluate(b, 'next()'), '1');
      expect(_evaluate(a, 'next()'), '3');
    },
  );

  test('bindings prelude and handlers exist before library initialization', () {
    final library = _library('A', '''
      var initial = notify('init:' + source.id);
      function useLibrary(){ return initial + ':' + notify(result); }
    ''');
    final events = <String>[];
    for (final result in ['first', 'second']) {
      final value = SourceJsBinding.run(library, () {
        final runtime = JsRuntime.acquire();
        try {
          return runtime.evaluateWithContext(
            'useLibrary()',
            globals: {
              'source': {'id': 'A'},
              'result': result,
            },
            prelude: '''
              function notify(value) {
                return sendMessage(__dartChannels.notify, JSON.stringify(value));
              }
            ''',
            messageHandlers: {
              'notify': (args) {
                events.add(args.toString());
                return args.toString();
              },
            },
          );
        } finally {
          JsRuntime.release(runtime);
        }
      });
      expect(value, 'init:A:$result');
    }
    expect(events, ['init:A', 'first', 'second']);
  });

  test('ordered scripts share one native lexical scope', () {
    final library = PreparedJsLibrary(
      sourceKey: 'A',
      libraryText: '{"first":"https://fixture/1","second":"https://fixture/2"}',
      cacheKey: 'ordered',
      generation: 0,
      scripts: [
        'let first = "A"; const suffix = "!";',
        'function fromBoth(){ return first + suffix; }',
      ],
      resolvedBodyHashes: ['body-1', 'body-2'],
    );
    expect(_evaluate(library, 'fromBoth()'), 'A!');
    expect(_evaluate(library, 'fromBoth()'), 'A!');
  });

  test('real AnalyzeRule fields inherit the library and its rule bridge', () {
    final library = _library('A', '''
      var initialized = java.getString('p@text');
      function decorate(value){ return initialized + ':' + value; }
    ''');
    SourceJsBinding.run(library, () {
      final rule = AnalyzeRule()..setContent('<p>initial</p>');
      expect(rule.getString('@js:return decorate("one");'), 'initial:one');
      rule.setContent('<p>later</p>');
      expect(rule.getString('@js:return decorate("two");'), 'initial:two');
    });
  });

  test(
    'nested rule bridges use a separate realm without replacing outer context',
    () {
      final library = _library('A', '''
      var count = 0;
      function current(){ return source.id + ':' + (++count); }
    ''');
      final value = SourceJsBinding.run(library, () {
        final outer = JsRuntime.acquire();
        try {
          return outer.evaluateWithContext(
            'JSON.stringify([current(), nested(), current()])',
            globals: {
              'source': {'id': 'outer'},
            },
            prelude: '''
            function nested() {
              return sendMessage(__dartChannels.nested, '{}');
            }
          ''',
            messageHandlers: {
              'nested': (_) => _evaluate(
                library,
                'current()',
                globals: {
                  'source': {'id': 'inner'},
                },
              ),
            },
          );
        } finally {
          JsRuntime.release(outer);
        }
      });
      expect(jsonDecode(value as String), ['outer:1', 'inner:1', 'outer:2']);
      expect(
        _evaluate(
          library,
          'current()',
          globals: {
            'source': {'id': 'later'},
          },
        ),
        'later:3',
      );
      expect(JsRuntime.libraryCacheDiagnostics['active'], 0);
      expect(JsRuntime.libraryCacheDiagnostics['idle'], 1);
    },
  );

  test(
    'failed initialization is typed and never cached as a ready library',
    () {
      for (final script in [
        'let broken = ;',
        'throw new Error("init failed");',
      ]) {
        final failed = _library('A', script, cacheKey: 'same-key');
        expect(
          () => _evaluate(failed, '"not reached"'),
          throwsA(isA<SourceJsLibraryException>()),
        );
        expect(JsRuntime.libraryCacheDiagnostics['idle'], 0);
        expect(JsRuntime.libraryCacheDiagnostics['active'], 0);
      }
      final recovered = _library(
        'A',
        'var helper = "recovered";',
        cacheKey: 'same-key',
      );
      expect(_evaluate(recovered, 'helper'), 'recovered');
    },
  );

  test(
    'library errors rethrow through AnalyzeRule instead of simple fallback',
    () {
      final library = _library('A', 'throw new Error("library unavailable");');
      expect(
        () => SourceJsBinding.run(library, () {
          return (AnalyzeRule()..setContent('original')).getString(
            '@js:return "fallback";',
          );
        }),
        throwsA(isA<SourceJsLibraryException>()),
      );
    },
  );

  test('initialization HTTP cannot cache an empty replay placeholder', () {
    var calls = 0;
    for (final script in [
      'var loaded = java.ajax("https://fixture/init");',
      'try { java.get("https://fixture/init"); } catch (_) {}',
    ]) {
      final library = _library('A', script);
      expect(
        () => SourceJsBinding.run(library, () {
          final runtime = JsRuntime.acquire();
          try {
            return runtime.evaluateWithContext(
              '"must not run"',
              onHttp: (_) {
                calls++;
                return '';
              },
            );
          } finally {
            JsRuntime.release(runtime);
          }
        }),
        throwsA(isA<SourceJsLibraryException>()),
      );
      expect(JsRuntime.libraryCacheDiagnostics['idle'], 0);
      expect(JsRuntime.libraryCacheDiagnostics['active'], 0);
    }
    expect(calls, 0);
  });

  test('active invalidation finishes safely then discards the old realm', () {
    final library = _library(
      'A',
      'var count=0; function next(){return ++count;}',
    );
    final first = SourceJsBinding.run(library, () {
      final runtime = JsRuntime.acquire();
      try {
        return runtime.evaluateWithContext(
          'var first=next(); invalidate(); first + ":" + next();',
          prelude:
              'function invalidate(){sendMessage(__dartChannels.invalidate,"{}");}',
          messageHandlers: {
            'invalidate': (_) {
              JsRuntime.invalidateLibrarySource('A');
              return '';
            },
          },
        );
      } finally {
        JsRuntime.release(runtime);
      }
    });
    expect(first, '1:2');
    expect(JsRuntime.libraryCacheDiagnostics['idle'], 0);
    expect(_evaluate(library, 'next()'), '1');
  });

  test('idle realms are bounded and never contaminate the generic pool', () {
    for (var i = 0; i < 6; i++) {
      expect(
        _evaluate(_library('source-$i', 'var libraryOnly=1;'), 'libraryOnly'),
        '1',
      );
    }
    expect(JsRuntime.libraryCacheDiagnostics['idle'], 4);
    final plain = JsRuntime.acquire();
    try {
      expect(plain.evaluate('typeof libraryOnly'), 'undefined');
    } finally {
      JsRuntime.release(plain);
    }
  });

  test('rule-local declarations and implicit globals do not persist', () {
    final library = _library('A', 'var preserved = 1;');
    expect(
      _evaluate(library, 'let local=2; accidental=3; local+accidental'),
      '5',
    );
    expect(
      _evaluate(
        library,
        '[typeof local, typeof accidental, preserved].join(",")',
      ),
      'undefined,undefined,1',
    );
  });

  test(
    'library custom java methods persist while per-call methods are restored',
    () {
      final library = _library(
        'A',
        'java.libraryHelper=function(){return "library";};',
      );
      SourceJsBinding.run(library, () {
        final runtime = JsRuntime.acquire();
        try {
          expect(
            runtime.evaluateWithContext(
              'java.libraryHelper() + ":" + java.callOnly()',
              prelude: 'java.callOnly=function(){return "call";};',
            ),
            'library:call',
          );
        } finally {
          JsRuntime.release(runtime);
        }
      });
      expect(
        _evaluate(library, 'java.libraryHelper() + ":" + typeof java.callOnly'),
        'library:undefined',
      );
    },
  );

  test(
    'disposal is idempotent and removes flutter_js callback registrations',
    () {
      final before = JavascriptRuntime.channelFunctionsRegistered.keys.toSet();
      SourceJsBinding.run(_library('A', 'var ready=1;'), () {
        final runtime = JsRuntime.acquire();
        runtime.evaluateWithContext('ready');
        runtime.dispose();
        runtime.dispose();
        expect(() => runtime.evaluate('1'), throwsStateError);
        JsRuntime.release(runtime);
      });
      expect(
        JavascriptRuntime.channelFunctionsRegistered.keys.toSet().difference(
          before,
        ),
        isEmpty,
      );
      expect(JsRuntime.libraryCacheDiagnostics['active'], 0);
    },
  );

  test('library realms have no fetch polyfill or asynchronous timers', () {
    final library = _library('A', 'var initialized=1;');
    expect(_evaluate(library, 'typeof fetch'), 'undefined');
    expect(
      () => _evaluate(library, 'setTimeout(function(){}, 0)'),
      throwsStateError,
    );
  });

  test(
    'rule completion and explicit return share library state without replay',
    () {
      final library = _library('rule-completion', '''
      let count = 0;
      function next() { return ++count; }
    ''');
      SourceJsBinding.run(library, () {
        final rule = AnalyzeRule()..setContent('input');
        expect(rule.getString('@js:next();'), '1');
        expect(rule.getString('@js:return next();'), '2');
        expect(
          rule.getStringList('@js:[0].map(function() { return next(); });'),
          ['3'],
        );
        expect(rule.getStringList('@js:return [next()];'), ['4']);
        expect(rule.getString('@js:var local = next(); local;'), '5');
        expect(rule.getString('@js:typeof local === "undefined"'), 'true');
      });
    },
  );
}

PreparedJsLibrary _library(String source, String script, {String? cacheKey}) =>
    PreparedJsLibrary(
      sourceKey: source,
      libraryText: script,
      cacheKey: cacheKey ?? '$source:$script',
      generation: 0,
      scripts: [script],
      resolvedBodyHashes: [script],
    );

String _evaluate(
  PreparedJsLibrary library,
  String code, {
  Map<String, dynamic> globals = const {},
}) => SourceJsBinding.run(library, () {
  final runtime = JsRuntime.acquire();
  try {
    return runtime.evaluateWithContext(code, globals: globals).toString();
  } finally {
    JsRuntime.release(runtime);
  }
});
