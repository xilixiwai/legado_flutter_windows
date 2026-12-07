import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/rule_analyzer.dart';

const _seed = 0x5eed108;
const _operators = ['&&', '||', '%%'];
const _budget = Duration(seconds: 2);

void main() {
  test(
    'seeded splitting, reconstruction, reset and malformed input properties',
    () async {
      // A timeout in the worker's own isolate cannot interrupt synchronous loops.
      // The parent owns the deadline and can kill even a stuck splitRule call.
      final messages = ReceivePort();
      final finished = Completer<String>();
      var current = 'starting seed=0x${_seed.toRadixString(16)}';
      final subscription = messages.listen((dynamic message) {
        final event = message as List<dynamic>;
        switch (event[0]) {
          case 'case':
            current = event[1] as String;
          case 'done':
            if (!finished.isCompleted) finished.complete(event[1] as String);
          case 'failure':
            if (!finished.isCompleted) {
              finished.completeError(StateError(event[1] as String));
            }
        }
      });
      Isolate? worker;
      final elapsed = Stopwatch()..start();
      try {
        worker = await Isolate.spawn(_runProperties, messages.sendPort);
        final report = await finished.future.timeout(
          _budget - elapsed.elapsed,
          onTimeout: () => throw TimeoutException(
            'Property budget exceeded; worker killed. Last case: $current',
            _budget,
          ),
        );
        expect(elapsed.elapsed, lessThan(_budget), reason: report);
        // Includes generation, checks, worker startup and message handling, but
        // excludes Flutter's test runner compilation/startup shared by the suite.
        debugPrintSynchronously(
          '$report; parent elapsed=${elapsed.elapsedMilliseconds}ms',
        );
      } finally {
        worker?.kill(priority: Isolate.immediate);
        await subscription.cancel();
        messages.close();
      }
    },
  );
}

void _runProperties(SendPort port) {
  final random = Random(_seed);
  var count = 0;
  final elapsed = Stopwatch()..start();

  void check(String property, _Sample sample) {
    final context = '$property case=${count++} ${sample.describe()}';
    port.send(['case', context]);
    final issue = _issue(sample);
    if (issue == null) return;
    final minimal = _shrink(sample);
    throw StateError(
      '$context\n$issue\n'
      'Reduced counterexample (same failure category, greedy deletion of '
      'characters or generated parts):\n'
      '${minimal.describe()}\n${_issue(minimal)}',
    );
  }

  try {
    // Exact malformed outcomes pin the existing distinction: no discovered
    // operator means unchanged text; an opened, scanned group may reject it.
    for (final code in [false, true]) {
      // These are explicit compatibility boundaries, not claims that the
      // legacy splitter implements general escape/brace expression grammar.
      check(
        'legacy standalone braces are not barriers',
        _Sample.expression(_Expression(['{a', 'b}'], ['&&']), code: code),
      );
      const escapedQuote = r'"a\"b"&&tail';
      check(
        'legacy top-level quote search ignores escapes',
        _Sample.expression(_Expression([escapedQuote], []), code: code),
      );
      for (final input in ['', '\\', '[', '(', '{', '"', "'", '&&&&', '||%%']) {
        check('edge safety', _Sample.raw(input, code: code));
      }
      for (final open in ['[', '(']) {
        for (final operator in _operators) {
          check(
            'trailing escape rejection',
            _Sample.raw('$open$operator\\', code: code, rejects: true),
          );
        }
      }
      check('truncated inner escape', _Sample.inner(r'{$.&&\', code: code));
      for (final depth in [32, 256, 1024]) {
        final nested =
            '${List.filled(depth, '[').join()}&&'
            '${List.filled(depth, ']').join()}';
        check(
          'deep nesting',
          _Sample.expression(_Expression([nested, 'tail'], ['&&']), code: code),
        );
        check(
          'deep truncated nesting',
          _Sample.raw(
            nested.substring(0, nested.length - 1),
            code: code,
            rejects: true,
          ),
        );
      }
    }

    for (var iteration = 0; iteration < 240; iteration++) {
      final operator = _operators[iteration % _operators.length];
      for (final code in [false, true]) {
        // Top-level literals use the established quote grammar. Escapes with
        // escaped quotes are tested separately inside code-mode group scans.
        final quote = iteration.isEven ? '"' : "'";
        final literal =
            '$quote${_word(random)}$operator\\\\'
            '${_word(random)}$quote';
        final protected = _group(random, 1 + random.nextInt(6));
        final parts = [literal, protected, '', _word(random)];
        final expression = _Expression(parts, [operator, operator, operator]);
        for (final split in [
          <String>[operator],
          _operators,
        ]) {
          check(
            'protected regions',
            _Sample.expression(expression, code: code, split: split),
          );
        }

        final size = 2 + random.nextInt(5);
        final generated = _Expression(
          List.generate(size, (i) => i % 3 == 0 ? '' : _group(random, 3)),
          List.generate(size - 1, (_) => _operators[random.nextInt(3)]),
        );
        check(
          'first outer operator and lossless reconstruction',
          _Sample.expression(generated, code: code),
        );
      }

      // Put an unquoted operator before the literal so the initial legacy
      // quote-only search enters the balanced code scan. There it must skip
      // escaped quotes, odd/even backslash runs and quoted closing brackets.
      final quote = iteration.isEven ? '"' : "'";
      final slashes = List.filled(1 + random.nextInt(4), r'\').join();
      final escaped =
          '$operator$quote${_word(random)}\\$quote'
          '$operator)]}$slashes\\${_word(random)}$quote';
      final wrapped = iteration.isEven ? '[$escaped]' : '($escaped)';
      check(
        'code scan escape protection',
        _Sample.expression(
          _Expression([wrapped, 'tail'], [operator]),
          code: true,
        ),
      );

      final body = '{${_word(random)}:["}\\"$operator",(x)]}';
      check(
        'nested brace interpolation',
        _Sample.inner('head{\$.$body}tail', code: true, innerBody: '\$.$body'),
      );

      final length = random.nextInt(100);
      const tokens = [
        'a',
        '中',
        '😀',
        ' ',
        '@',
        '\\',
        '"',
        "'",
        '[',
        ']',
        '(',
        ')',
        '{',
        '}',
        '&',
        '|',
        '%',
        '&&',
        '||',
        '%%',
      ];
      final arbitrary = List.generate(
        length,
        (_) => tokens[random.nextInt(tokens.length)],
      ).join();
      for (final code in [false, true]) {
        for (final split in [
          <String>[operator],
          _operators,
        ]) {
          check(
            'arbitrary safety',
            _Sample.raw(arbitrary, code: code, split: split),
          );
        }
        check(
          'arbitrary interpolation safety',
          _Sample.inner('{\$.$arbitrary', code: code),
        );
      }

      final valid = _Expression(
        [_group(random, 4), _group(random, 2), 'tail'],
        [operator, operator],
      ).input;
      // Every prefix, not just one random truncation, on bounded expressions.
      if (iteration < 24) {
        for (var cut = 0; cut <= valid.length; cut++) {
          for (final code in [false, true]) {
            check(
              'every truncated prefix',
              _Sample.raw(valid.substring(0, cut), code: code),
            );
          }
        }
      }
    }
    port.send([
      'done',
      'seed=0x${_seed.toRadixString(16)}; $count cases; '
          'worker=${elapsed.elapsedMilliseconds}ms',
    ]);
  } catch (error, stack) {
    port.send(['failure', '$error\n$stack']);
  }
}

String _word(Random random) => ['a', '中', '😀', 'path', '0'][random.nextInt(5)];

String _group(Random random, int depth) {
  if (depth == 0) return _word(random);
  final operator = _operators[random.nextInt(3)];
  final inner = _group(random, depth - 1);
  return switch (random.nextInt(4)) {
    0 => '[$operator$inner]',
    1 => '($inner$operator)',
    // Braces nest inside a real split barrier; they are not themselves one.
    2 => '[{$operator$inner}]',
    _ => '("$operator\\\\"$inner)',
  };
}

class _Expression {
  final List<String> parts;
  final List<String> joins;
  const _Expression(this.parts, this.joins);

  String get input {
    final buffer = StringBuffer(parts.first);
    for (var i = 0; i < joins.length; i++) {
      buffer
        ..write(joins[i])
        ..write(parts[i + 1]);
    }
    return buffer.toString();
  }

  // An oracle from the construction, independent of character/quote scanning.
  // Only the first outer operator is active; other operators stay in a part.
  List<String> get expected {
    final result = [parts.first];
    for (var i = 0; i < joins.length; i++) {
      if (joins[i] == joins.first) {
        result.add(parts[i + 1]);
      } else {
        result[result.length - 1] += '${joins[i]}${parts[i + 1]}';
      }
    }
    return result;
  }
}

class _Sample {
  final String input;
  final bool code;
  final List<String> split;
  final _Expression? expression;
  final bool rejects;
  final bool inner;
  final String? innerBody;

  const _Sample.raw(
    this.input, {
    required this.code,
    this.split = _operators,
    this.rejects = false,
  }) : expression = null,
       inner = false,
       innerBody = null;

  _Sample.expression(
    _Expression value, {
    required this.code,
    this.split = _operators,
  }) : input = value.input,
       expression = value,
       rejects = false,
       inner = false,
       innerBody = null;

  const _Sample.inner(this.input, {required this.code, this.innerBody})
    : split = _operators,
      expression = null,
      rejects = false,
      inner = true;

  String describe() =>
      'seed=0x${_seed.toRadixString(16)} code=$code '
      'split=$split inner=$inner input=${jsonEncode(input)}';
}

String? _issue(_Sample sample) {
  try {
    final analyzer = RuleAnalyzer(sample.input, code: sample.code);
    if (sample.inner) {
      var calls = 0;
      final result = analyzer.innerRule(
        inner: '{\$.',
        replacer: (body) {
          calls++;
          if (calls > sample.input.length) {
            throw StateError('unbounded callbacks');
          }
          if (sample.innerBody != null && body != sample.innerBody) {
            throw StateError('interpolation body ${jsonEncode(body)}');
          }
          return 'R';
        },
      );
      if (sample.innerBody != null && (calls != 1 || result != 'headRtail')) {
        return 'interpolation mismatch: calls=$calls result=${jsonEncode(result)}';
      }
      return null;
    }
    final outcome = _scan(analyzer, sample.split);
    final actual = outcome.parts;
    if (actual == null) {
      if (sample.expression != null) return 'legal input: FormatException';
    } else {
      if (sample.rejects) return 'rejection contract: expected FormatException';
      if (actual.isEmpty || actual.length > sample.input.length + 1) {
        return 'segment bounds: count=${actual.length}';
      }
      if (actual.length > 1 && !sample.split.contains(outcome.type)) {
        return 'operator contract: unrequested type=${outcome.type}';
      }
      if (actual.join(outcome.type) != sample.input) {
        return 'lossy split: ${jsonEncode(actual)} type=${outcome.type}';
      }
      final expression = sample.expression;
      if (expression != null &&
          (!listEquals(actual, expression.expected) ||
              (actual.length > 1 &&
                  (expression.joins.isEmpty ||
                      outcome.type != expression.joins.first)))) {
        return 'split mismatch: expected=${jsonEncode(expression.expected)} '
            'actual=${jsonEncode(actual)} type=${outcome.type}';
      }
    }
    // Compare successful AND rejected outcomes, including after an earlier
    // rejection. A FormatException during reset must not mask a regression.
    analyzer.reSetPos();
    if (!_sameOutcome(_scan(analyzer, sample.split), outcome)) {
      return 'reset mismatch: differs from the initial scan';
    }
    analyzer.reSetPos();
    analyzer.trim();
    // trim's exact prefix is known without parsing the expression grammar.
    final trimmed = sample.input.replaceFirst(RegExp(r'^[@\x00-\x20]+'), '');
    final repeated = _scan(analyzer, sample.split);
    final fresh = _scan(RuleAnalyzer(trimmed, code: sample.code), sample.split);
    if (!_sameOutcome(repeated, fresh)) {
      return 'trim mismatch: differs from a fresh scan';
    }
    return null;
  } catch (error) {
    // In particular, RangeError and StackOverflowError must never be accepted
    // as the malformed-input FormatException contract.
    return '${error.runtimeType}: $error';
  }
}

typedef _Outcome = ({List<String>? parts, String type});

_Outcome _scan(RuleAnalyzer analyzer, List<String> split) {
  try {
    // Copy before reset: production returns its mutable internal list.
    final parts = List<String>.of(analyzer.splitRule(split));
    return (parts: parts, type: analyzer.elementsType);
  } on FormatException {
    // The only accepted rejection; RangeError and other errors escape.
    return (parts: null, type: '');
  }
}

bool _sameOutcome(_Outcome a, _Outcome b) =>
    listEquals(a.parts, b.parts) &&
    ((a.parts?.length ?? 0) <= 1 || a.type == b.type);

_Sample _shrink(_Sample original) {
  var current = original;
  // Keep the same failure category: deleting a crashing group must not turn
  // its RangeError into a different missing-rejection/expected-value failure.
  final category = _issue(original)!.split(':').first;
  bool stillFails(_Sample candidate) =>
      _issue(candidate)?.split(':').first == category;
  var width = current.input.length ~/ 2;
  // Failure-only shrinking stays in the killable worker, under the same budget.
  if (current.expression == null) {
    while (width > 0) {
      var reduced = false;
      for (var start = 0; start + width <= current.input.length; start++) {
        final text = current.input.replaceRange(start, start + width, '');
        final candidate = current.inner
            ? _Sample.inner(
                text,
                code: current.code,
                innerBody: current.innerBody,
              )
            : _Sample.raw(
                text,
                code: current.code,
                split: current.split,
                rejects: current.rejects,
              );
        if (stillFails(candidate)) {
          current = candidate;
          reduced = true;
          break;
        }
      }
      if (!reduced) width ~/= 2;
    }
  } else {
    for (var i = 0; i < current.expression!.parts.length; i++) {
      final value = current.expression!;
      if (value.parts[i].isEmpty) continue;
      final parts = List<String>.of(value.parts)..[i] = '';
      final candidate = _Sample.expression(
        _Expression(parts, value.joins),
        code: current.code,
        split: current.split,
      );
      if (stillFails(candidate)) current = candidate;
    }
  }
  return current;
}
