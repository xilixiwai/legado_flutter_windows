import 'dart:async';

import 'source_js_binding.dart';
import 'source_js_library_loader.dart';

/// Prepares optional source libraries at asynchronous business boundaries.
///
/// Synchronous rule parsers inherit this binding across awaits. Sources without
/// a library keep their existing fast path; neither parsing nor widget build
/// performs a network request or initializes every installed source eagerly.
class SourceJsLibrary {
  SourceJsLibrary._();

  static bool isActiveFor(String sourceKey, String? jsLib) {
    final current = SourceJsBinding.current;
    if (jsLib == null || jsLib.trim().isEmpty) return current == null;
    return current != null &&
        current.sourceKey == sourceKey &&
        current.libraryText == jsLib;
  }

  static Future<T> run<T>({
    required String sourceKey,
    required String? jsLib,
    required FutureOr<T> Function() action,
  }) async {
    if (isActiveFor(sourceKey, jsLib)) return action();
    final prepared = await SourceJsLibraryLoader.shared.prepare(
      sourceKey,
      jsLib,
    );
    return SourceJsBinding.run(prepared, action);
  }
}
