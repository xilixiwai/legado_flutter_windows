import 'dart:async';

/// A successfully downloaded, ordered library revision. Compilation is lazy:
/// the runtime installs the current call's bridges before initializing it.
class PreparedJsLibrary {
  final String sourceKey;
  final String libraryText;
  final String cacheKey;
  final int generation;
  final List<String> scripts;
  final List<String> resolvedBodyHashes;

  PreparedJsLibrary({
    required this.sourceKey,
    required this.libraryText,
    required this.cacheKey,
    required this.generation,
    required List<String> scripts,
    required List<String> resolvedBodyHashes,
  }) : scripts = List.unmodifiable(scripts),
       resolvedBodyHashes = List.unmodifiable(resolvedBodyHashes);
}

/// Carries an already prepared library through existing synchronous parsers.
/// Network preparation belongs at their asynchronous service boundaries.
class SourceJsBinding {
  SourceJsBinding._();

  static final Object _zoneKey = Object();

  static PreparedJsLibrary? get current =>
      Zone.current[_zoneKey] as PreparedJsLibrary?;

  static PreparedJsLibrary? forSource(String sourceKey) {
    final library = current;
    return library?.sourceKey == sourceKey ? library : null;
  }

  static bool matchesSource(String sourceKey) =>
      current?.sourceKey == sourceKey;

  static T run<T>(PreparedJsLibrary? library, T Function() body) =>
      runZoned(body, zoneValues: {_zoneKey: library});

  /// Synchronous nested work for a different source must not inherit its
  /// caller's library. It can prepare its own binding at an async boundary.
  static T runForSource<T>(String sourceKey, T Function() body) =>
      run(forSource(sourceKey), body);
}
