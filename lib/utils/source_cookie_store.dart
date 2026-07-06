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

  static String getCookie(String url, [String? key]) {
    final cookie = cookieForUrl(url) ?? '';
    final cleanKey = key?.trim();
    if (cleanKey == null || cleanKey.isEmpty) return cookie;
    return _parseCookie(cookie)[cleanKey] ?? '';
  }

  static void putCookie(String url, String key, String value) {
    final cleanKey = key.trim();
    if (cleanKey.isEmpty) return;
    final uri = Uri.tryParse(url);
    final host = _normalizeHost(uri?.host ?? url);
    if (host.isEmpty) return;

    final cookies = _parseCookie(cookieForUrl(url) ?? '');
    final cleanValue = value.trim();
    if (cleanValue.isEmpty) {
      cookies.remove(cleanKey);
    } else {
      cookies[cleanKey] = cleanValue;
    }
    final formatted = _formatCookie(cookies);
    if (formatted.isEmpty) {
      remove(host);
    } else {
      save(host, formatted);
    }
  }

  static Map<String, String> _parseCookie(String cookie) {
    final result = <String, String>{};
    for (final part in cookie.split(';')) {
      final trimmed = part.trim();
      if (trimmed.isEmpty) continue;
      final index = trimmed.indexOf('=');
      if (index <= 0) continue;
      result[trimmed.substring(0, index).trim()] = trimmed
          .substring(index + 1)
          .trim();
    }
    return result;
  }

  static String _formatCookie(Map<String, String> cookies) {
    return cookies.entries
        .where((entry) => entry.key.trim().isNotEmpty)
        .map((entry) => '${entry.key.trim()}=${entry.value.trim()}')
        .join('; ');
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
