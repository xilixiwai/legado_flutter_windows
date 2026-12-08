import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import '../utils/source_cookie_store.dart';
import '../utils/source_login_header_store.dart';

/// 统一的 Dio 工厂，提供默认超时配置、Cookie 支持和请求频率控制
class DioHelper {
  static const _cookieAccessKey = 'legado.cookieAccess';
  static const Duration defaultConnectTimeout = Duration(seconds: 10);
  static const Duration defaultReceiveTimeout = Duration(seconds: 30);
  static const Duration defaultSendTimeout = Duration(seconds: 10);

  /// Dio's realUri is the last Location verbatim. Dart IO can retain relative
  /// locations, so resolve the existing redirect chain without another fetch.
  static Uri responseUri(Response response) {
    var uri = response.requestOptions.uri;
    for (final redirect in response.redirects) {
      uri = uri.resolveUri(redirect.location);
    }
    return uri;
  }

  /// 请求频率控制：按主机串行放行，同一主机相邻请求间隔 ≥[_minIntervalMs]，
  /// 首个请求立即放行；不同主机互不影响。
  ///
  /// 此前的实现是全局共享一个"上次请求时间"：跨站点请求互相等待；
  /// 且同一瞬间到达的并发请求会读到相同的剩余等待、在约 500ms 后
  /// 一起放行——既拖慢聚合搜索，又没有真正起到间隔控制作用。
  static const int _minIntervalMs = 500; // 最小间隔 500ms
  static final Map<String, DateTime> _nextAllowedByHost = {};
  static final Map<String, Future<void>> _hostGates = {};

  /// 创建带默认超时的 Dio 实例（支持 Cookie）
  static Dio create({
    Duration? connectTimeout,
    Duration? receiveTimeout,
    Duration? sendTimeout,
    String? proxy,
    CookieAccess? cookieAccess,
  }) {
    final dio = _CookieScopedDio(
      BaseOptions(
        connectTimeout: connectTimeout ?? defaultConnectTimeout,
        receiveTimeout: receiveTimeout ?? defaultReceiveTimeout,
        sendTimeout: sendTimeout ?? defaultSendTimeout,
      ),
      cookieAccess,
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

    // 添加请求频率控制拦截器（按请求目标主机分桶）
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final cookies = options.extra[_cookieAccessKey] as CookieAccess;
          await _waitForInterval(options.uri.host);
          final enabledCookieJar =
              options.extra['enabledCookieJar'] as bool? ?? true;
          final loginHeaders = cookies.isActive
              ? SourceLoginHeaderStore.headersForUrl(options.uri.toString())
              : const <String, String>{};
          for (final entry in loginHeaders.entries) {
            if (!enabledCookieJar && entry.key.toLowerCase() == 'cookie') {
              continue;
            }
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
          if (enabledCookieJar && !hasCookieHeader) {
            final cookie = cookies.cookieForUrl(options.uri.toString());
            if (cookie != null && cookie.isNotEmpty) {
              options.headers['Cookie'] = cookie;
            }
          }
          handler.next(options);
        },
        onResponse: (response, handler) {
          final enabledCookieJar =
              response.requestOptions.extra['enabledCookieJar'] as bool? ??
              true;
          if (enabledCookieJar) _saveResponseCookies(response);
          handler.next(response);
        },
        onError: (error, handler) {
          final response = error.response;
          final enabledCookieJar =
              response?.requestOptions.extra['enabledCookieJar'] as bool? ??
              true;
          if (response != null && enabledCookieJar) {
            _saveResponseCookies(response);
          }
          handler.next(error);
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
    final access =
        response.requestOptions.extra[_cookieAccessKey] as CookieAccess;
    if (!access.isActive) return;
    final setCookies = response.headers['set-cookie'];
    if (setCookies == null || setCookies.isEmpty) return;

    final uri = responseUri(response);
    final url = uri.toString();
    final cookies = _parseCookieHeader(access.cookieForUrl(url));
    var removedCookie = false;
    for (final header in setCookies) {
      final cookie = _parseSetCookie(header);
      if (cookie == null) continue;
      if (cookie.value.isEmpty) {
        cookies.remove(cookie.key);
        removedCookie = true;
      } else {
        cookies[cookie.key] = cookie.value;
      }
    }

    final cookieString = cookies.entries
        .where((entry) => entry.key.trim().isNotEmpty)
        .map((entry) => '${entry.key.trim()}=${entry.value.trim()}')
        .join('; ');
    if (cookieString.isNotEmpty) {
      access.save(uri.host, cookieString);
    } else if (removedCookie) {
      // A response containing only an expired cookie must remove the stored
      // host entry as well; otherwise the old value is sent on the next call.
      access.remove(uri.host);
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

  /// 等待本主机的放行窗口。
  ///
  /// 每个主机一条串行放行链：链上的请求逐个通过，通过时若早于该主机
  /// 的下次允许时间则等待到点；放行后把允许时间推到"当前 + 500ms"。
  /// 首个请求立即放行。Dart 单 isolate 内无数据竞争，链式 Future
  /// 保证顺序，无需加锁。
  static Future<void> _waitForInterval(String host) {
    final previous = _hostGates[host] ?? Future<void>.value();
    final gate = previous.then((_) async {
      final nextAllowed = _nextAllowedByHost[host];
      final now = DateTime.now();
      if (nextAllowed != null && nextAllowed.isAfter(now)) {
        await Future<void>.delayed(nextAllowed.difference(now));
      }
      _nextAllowedByHost[host] = DateTime.now().add(
        const Duration(milliseconds: _minIntervalMs),
      );
    });
    _hostGates[host] = gate;
    return gate;
  }
}

/// Bind before Dio schedules its interceptor Future chain. Shared clients may
/// serve a new owner on a new request; retries retain the original request owner.
class _CookieScopedDio extends DioForNative {
  _CookieScopedDio(super.options, this._sessionCookies);

  final CookieAccess? _sessionCookies;

  @override
  Future<Response<T>> fetch<T>(RequestOptions requestOptions) {
    requestOptions.extra.putIfAbsent(
      DioHelper._cookieAccessKey,
      () => _sessionCookies ?? SourceCookieStore.capture(),
    );
    return super.fetch<T>(requestOptions);
  }
}
