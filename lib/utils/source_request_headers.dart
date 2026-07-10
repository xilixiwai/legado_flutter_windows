import 'source_cookie_store.dart';
import 'source_login_header_store.dart';

class SourceRequestHeaders {
  SourceRequestHeaders._();

  static const defaultUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36';

  static const defaultAccept =
      'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8';

  static Map<String, dynamic> defaultHtml() => {
    'User-Agent': defaultUserAgent,
    'Accept': defaultAccept,
    'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
    'Accept-Encoding': 'gzip, deflate',
    'Connection': 'Keep-Alive',
    'Keep-Alive': '300',
    'Cache-Control': 'no-cache',
  };

  static void applyDefaults(Map<String, dynamic> headers) {
    headers.putIfAbsent('User-Agent', () => defaultUserAgent);
    headers.putIfAbsent('Accept', () => defaultAccept);
    headers.putIfAbsent('Accept-Language', () => 'zh-CN,zh;q=0.9,en;q=0.8');
    headers.putIfAbsent('Accept-Encoding', () => 'gzip, deflate');
    headers.putIfAbsent('Connection', () => 'Keep-Alive');
    headers.putIfAbsent('Keep-Alive', () => '300');
    headers.putIfAbsent('Cache-Control', () => 'no-cache');
  }

  static Map<String, dynamic> withCookie({
    required Map<String, dynamic> headers,
    required String url,
    bool enabledCookieJar = false,
  }) {
    final result = _withoutMetadataHeaders(headers);
    final loginHeaders = SourceLoginHeaderStore.headersForUrl(url);
    for (final entry in loginHeaders.entries) {
      if (!_hasHeader(result, entry.key)) {
        result[entry.key] = entry.value;
      }
    }

    if (_hasHeader(result, 'cookie')) {
      return result;
    }

    final cookie = SourceCookieStore.cookieForUrl(url);
    if (cookie != null && cookie.trim().isNotEmpty) {
      result['Cookie'] = cookie.trim();
    }
    return result;
  }

  static String? proxyFromMetadata(Map<String, dynamic>? headers) {
    if (headers == null || headers.isEmpty) return null;
    for (final entry in headers.entries) {
      if (entry.key.toString().toLowerCase() == 'proxy') {
        final proxy = entry.value?.toString().trim() ?? '';
        return proxy.isEmpty || proxy == 'null' ? null : proxy;
      }
    }
    return null;
  }

  static Map<String, dynamic> withoutMetadata(Map<String, dynamic>? headers) {
    if (headers == null || headers.isEmpty) return {};
    return _withoutMetadataHeaders(headers);
  }

  static Map<String, dynamic> _withoutMetadataHeaders(
    Map<String, dynamic> headers,
  ) {
    final result = <String, dynamic>{};
    for (final entry in headers.entries) {
      final key = entry.key.toString();
      if (key.toLowerCase() == 'proxy') continue;
      result[key] = entry.value;
    }
    return result;
  }

  static bool _hasHeader(Map<String, dynamic> headers, String name) {
    final lowerName = name.toLowerCase();
    return headers.keys.any((key) => key.toString().toLowerCase() == lowerName);
  }
}
