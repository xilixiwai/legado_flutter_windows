class SourceUrlUtils {
  const SourceUrlUtils._();

  static String normalizeSourceLookupUrl(String url) {
    var value = url.trim();
    final hashIndex = value.indexOf('##');
    if (hashIndex > 0) {
      value = value.substring(0, hashIndex).trim();
    }
    while (value.endsWith('/') && value.length > 1) {
      value = value.substring(0, value.length - 1);
    }
    return value.toLowerCase();
  }

  static T? findByOrigin<T>(
    Iterable<T> sources,
    String origin,
    String Function(T source) sourceUrlOf, {
    String? bookUrl,
    String? Function(T source)? bookUrlPatternOf,
  }) {
    for (final source in sources) {
      if (sourceUrlOf(source) == origin) {
        return source;
      }
    }

    final normalizedOrigin = normalizeSourceLookupUrl(origin);
    for (final source in sources) {
      if (normalizeSourceLookupUrl(sourceUrlOf(source)) == normalizedOrigin) {
        return source;
      }
    }
    if (bookUrl != null && bookUrlPatternOf != null) {
      final matches = <T>[];
      for (final source in sources) {
        final pattern = bookUrlPatternOf(source);
        if (pattern == null || pattern.trim().isEmpty) continue;
        try {
          if (RegExp(pattern).hasMatch(bookUrl)) {
            matches.add(source);
          }
        } catch (_) {
          // Invalid third-party source rules must not break source lookup.
        }
      }
      if (matches.length == 1) return matches.single;
      if (matches.length > 1) return null;
    }

    final originHost = _hostOf(origin);
    if (originHost == null) return null;
    final hostMatches = sources
        .where((source) => _hostOf(sourceUrlOf(source)) == originHost)
        .toList();
    return hostMatches.length == 1 ? hostMatches.single : null;
  }

  static String? _hostOf(String url) {
    final uri = Uri.tryParse(normalizeSourceLookupUrl(url));
    final host = uri?.host.toLowerCase();
    return host == null || host.isEmpty ? null : host;
  }
}
