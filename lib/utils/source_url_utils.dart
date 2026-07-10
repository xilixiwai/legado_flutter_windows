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
    String Function(T source) sourceUrlOf,
  ) {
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
    return null;
  }
}
