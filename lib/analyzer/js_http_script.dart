import 'dart:convert';

import 'js_http_response.dart';
import 'js_runtime.dart';

/// Existing synchronous source scripts use bounded asynchronous replay. A cache
/// miss stops evaluation before a dependent network effect can be constructed.
/// This does not promise exactly-once arbitrary JS/local state side effects.
abstract final class JsHttpScript {
  static Future<String?> run({
    required String script,
    required Future<JsHttpResponse?> Function(JsHttpRequest) fetch,
    Map<String, dynamic> globals = const {},
    Map<String, String Function(dynamic)> messageHandlers = const {},
    String? prelude,
    // Optional JS function expression encoding the completed value. Runs in
    // the same invocation, before response objects leave their bridge realm.
    String? resultEncoder,
    int maxRounds = 6,
    int maxConcurrency = 4,
  }) async {
    // The prelude and source declarations need the same invocation scope.
    // In particular source.login() must see this script's local login()
    // without leaking that function into a cached library realm.
    final invocation = prelude == null || prelude.trim().isEmpty
        ? script
        : '$prelude\n$script';
    final cache = <String, JsHttpResponse?>{};
    for (var round = 0; round <= maxRounds; round++) {
      final pending = <String, JsHttpRequest>{};
      final runtime = JsRuntime.acquire();
      Map<String, dynamic>? outcome;
      try {
        final value = runtime.evaluateWithContext(
          '''
          (function() {
            try {
              var value;
              try { value = eval(${json.encode(invocation)}); }
              catch (error) {
                if (error instanceof SyntaxError &&
                    /return not in a function|Illegal return statement|return.*outside.*function/i.test(error.message)) {
                  value = (new Function(${json.encode(invocation)}))();
                } else { throw error; }
              }
              return JSON.stringify({state: __legadoHttpWaiting ? 'pending' : 'complete',
                body: ${resultEncoder == null ? "value == null ? '' : String(value)" : '($resultEncoder)(value)'}});
            } catch (error) {
              return JSON.stringify({state: __legadoHttpWaiting ? 'pending' : 'error'});
            }
          })()
          ''',
          globals: globals,
          messageHandlers: messageHandlers,
          onHttpResponse: (request) {
            // ajaxAll intentionally collects a batch; a source catching a
            // pending exception must not enqueue an unrelated dependent POST.
            if (pending.isNotEmpty && !request.batch) return null;
            final key = request.cacheKey;
            if (cache.containsKey(key)) {
              final response = cache[key];
              if (response == null) throw StateError('HTTP request failed');
              return response;
            }
            pending[key] = request;
            return null;
          },
        );
        final decoded = json.decode(value?.toString() ?? 'null');
        if (decoded is Map<String, dynamic>) outcome = decoded;
      } on SourceJsLibraryException {
        rethrow;
      } catch (_) {
        return null;
      } finally {
        JsRuntime.release(runtime);
      }
      if (pending.isEmpty) {
        if (outcome == null || outcome['state'] != 'complete') return null;
        return outcome['body']?.toString() ?? '';
      }
      if (round == maxRounds) return null;
      // Keep batch fan-out bounded on desktop. Each transport still owns its
      // normal per-source rate-limit slot; output order is the input order.
      final entries = pending.entries.toList(growable: false);
      var next = 0;
      Future<void> worker() async {
        while (next < entries.length) {
          final entry = entries[next++];
          cache[entry.key] = await fetch(entry.value);
        }
      }

      await Future.wait([
        for (var i = 0; i < entries.length && i < maxConcurrency; i++) worker(),
      ]);
    }
    return null;
  }
}
