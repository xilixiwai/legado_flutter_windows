import 'source_cookie_store.dart';

class SourceRequestHeaders {
  SourceRequestHeaders._();

  static Map<String, dynamic> withCookie({
    required Map<String, dynamic> headers,
    required String url,
    bool enabledCookieJar = false,
  }) {
    final result = Map<String, dynamic>.from(headers);
    if (!enabledCookieJar || _hasHeader(result, 'cookie')) {
      return result;
    }

    final cookie = SourceCookieStore.cookieForUrl(url);
    if (cookie != null && cookie.trim().isNotEmpty) {
      result['Cookie'] = cookie.trim();
    }
    return result;
  }

  static bool _hasHeader(Map<String, dynamic> headers, String name) {
    final lowerName = name.toLowerCase();
    return headers.keys.any((key) => key.toString().toLowerCase() == lowerName);
  }
}
