class SourceCookieStore {
  SourceCookieStore._();

  static final Map<String, String> _cookiesByHost = {};

  static void replaceAll(Map<String, String> cookies) {
    _cookiesByHost
      ..clear()
      ..addAll(
        cookies.map((host, cookie) {
          return MapEntry(_normalizeHost(host), cookie.trim());
        })..removeWhere((host, cookie) => host.isEmpty || cookie.isEmpty),
      );
  }

  static void save(String host, String cookie) {
    final cleanHost = _normalizeHost(host);
    final cleanCookie = cookie.trim();
    if (cleanHost.isEmpty || cleanCookie.isEmpty) return;
    _cookiesByHost[cleanHost] = cleanCookie;
  }

  static void remove(String host) {
    _cookiesByHost.remove(_normalizeHost(host));
  }

  static String? cookieForUrl(String url) {
    final uri = Uri.tryParse(url);
    final host = _normalizeHost(uri?.host ?? '');
    if (host.isEmpty) return null;

    final exact = _cookiesByHost[host];
    if (exact != null && exact.isNotEmpty) return exact;

    for (final entry in _cookiesByHost.entries) {
      if (host.endsWith('.${entry.key}')) {
        return entry.value;
      }
    }
    return null;
  }

  static String _normalizeHost(String host) {
    var value = host.trim().toLowerCase();
    if (value.startsWith('http://') || value.startsWith('https://')) {
      value = Uri.tryParse(value)?.host ?? value;
    }
    while (value.startsWith('.')) {
      value = value.substring(1);
    }
    final portIndex = value.indexOf(':');
    if (portIndex > 0) value = value.substring(0, portIndex);
    return value;
  }
}
