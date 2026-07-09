import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import '../utils/source_cookie_store.dart';
import '../utils/source_login_header_store.dart';

/// 统一的 Dio 工厂，提供默认超时配置、Cookie 支持和请求频率控制
class DioHelper {
  static const Duration defaultConnectTimeout = Duration(seconds: 10);
  static const Duration defaultReceiveTimeout = Duration(seconds: 30);
  static const Duration defaultSendTimeout = Duration(seconds: 10);

  /// 请求频率控制
  static DateTime _lastRequestTime = DateTime.fromMillisecondsSinceEpoch(0);
  static const int _minIntervalMs = 500; // 最小间隔 500ms

  /// 创建带默认超时的 Dio 实例（支持 Cookie）
  static Dio create({
    Duration? connectTimeout,
    Duration? receiveTimeout,
    Duration? sendTimeout,
    String? proxy,
  }) {
    final dio = Dio(
      BaseOptions(
        connectTimeout: connectTimeout ?? defaultConnectTimeout,
        receiveTimeout: receiveTimeout ?? defaultReceiveTimeout,
        sendTimeout: sendTimeout ?? defaultSendTimeout,
      ),
    );

    final proxyConfig = _proxyConfig(proxy);
    if (proxyConfig != null) {
      dio.httpClientAdapter = IOHttpClientAdapter(
        createHttpClient: () {
          final client = HttpClient();
          client.findProxy = (_) => proxyConfig;
          return client;
        },
      );
    }

    // 添加请求频率控制拦截器
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          await _waitForInterval();
          final loginHeaders = SourceLoginHeaderStore.headersForUrl(
            options.uri.toString(),
          );
          for (final entry in loginHeaders.entries) {
            final exists = options.headers.keys.any(
              (key) => key.toLowerCase() == entry.key.toLowerCase(),
            );
            if (!exists) {
              options.headers[entry.key] = entry.value;
            }
          }
          final hasCookieHeader = options.headers.keys.any(
            (key) => key.toLowerCase() == 'cookie',
          );
          if (!hasCookieHeader) {
            final cookie = SourceCookieStore.cookieForUrl(
              options.uri.toString(),
            );
            if (cookie != null && cookie.isNotEmpty) {
              options.headers['Cookie'] = cookie;
            }
          }
          handler.next(options);
        },
        onResponse: (response, handler) {
          _saveResponseCookies(response);
          handler.next(response);
        },
      ),
    );

    return dio;
  }

  static String? proxyConfigForTest(String? proxy) => _proxyConfig(proxy);

  static String? _proxyConfig(String? proxy) {
    final raw = proxy?.trim();
    if (raw == null || raw.isEmpty) return null;
    if (raw.toLowerCase() == 'direct') return 'DIRECT';

    final normalized = raw.contains('://') ? raw : 'http://$raw';
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.isEmpty || uri.port <= 0) return null;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return null;
    return 'PROXY ${uri.host}:${uri.port}';
  }

  static void _saveResponseCookies(Response response) {
    final setCookies = response.headers['set-cookie'];
    if (setCookies == null || setCookies.isEmpty) return;

    final url = response.realUri.toString();
    final cookies = _parseCookieHeader(SourceCookieStore.cookieForUrl(url));
    for (final header in setCookies) {
      final cookie = _parseSetCookie(header);
      if (cookie == null) continue;
      if (cookie.value.isEmpty) {
        cookies.remove(cookie.key);
      } else {
        cookies[cookie.key] = cookie.value;
      }
    }

    final cookieString = cookies.entries
        .where((entry) => entry.key.trim().isNotEmpty)
        .map((entry) => '${entry.key.trim()}=${entry.value.trim()}')
        .join('; ');
    if (cookieString.isNotEmpty) {
      SourceCookieStore.save(response.realUri.host, cookieString);
    }
  }

  static Map<String, String> _parseCookieHeader(String? cookieHeader) {
    final result = <String, String>{};
    final value = cookieHeader?.trim();
    if (value == null || value.isEmpty) return result;
    for (final part in value.split(';')) {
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

  static ({String key, String value})? _parseSetCookie(String header) {
    final firstPart = header.split(';').first.trim();
    final index = firstPart.indexOf('=');
    if (index <= 0) return null;
    return (
      key: firstPart.substring(0, index).trim(),
      value: firstPart.substring(index + 1).trim(),
    );
  }

  /// 等待请求间隔
  static Future<void> _waitForInterval() async {
    final now = DateTime.now();
    final elapsed = now.difference(_lastRequestTime).inMilliseconds;

    if (elapsed < _minIntervalMs) {
      await Future.delayed(Duration(milliseconds: _minIntervalMs - elapsed));
    }

    _lastRequestTime = DateTime.now();
  }
}
