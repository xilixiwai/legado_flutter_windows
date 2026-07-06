import 'package:dio/dio.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import '../utils/source_cookie_store.dart';
import '../utils/source_login_header_store.dart';

/// 统一的 Dio 工厂，提供默认超时配置、Cookie 支持和请求频率控制
class DioHelper {
  static const Duration defaultConnectTimeout = Duration(seconds: 10);
  static const Duration defaultReceiveTimeout = Duration(seconds: 30);
  static const Duration defaultSendTimeout = Duration(seconds: 10);

  /// 全局 CookieJar，用于保持会话状态
  static final CookieJar cookieJar = CookieJar();

  /// 请求频率控制
  static DateTime _lastRequestTime = DateTime.fromMillisecondsSinceEpoch(0);
  static const int _minIntervalMs = 500; // 最小间隔 500ms

  /// 创建带默认超时的 Dio 实例（支持 Cookie）
  static Dio create({
    Duration? connectTimeout,
    Duration? receiveTimeout,
    Duration? sendTimeout,
  }) {
    final dio = Dio(
      BaseOptions(
        connectTimeout: connectTimeout ?? defaultConnectTimeout,
        receiveTimeout: receiveTimeout ?? defaultReceiveTimeout,
        sendTimeout: sendTimeout ?? defaultSendTimeout,
      ),
    );

    // 添加 Cookie 管理器
    dio.interceptors.add(CookieManager(cookieJar));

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
      ),
    );

    return dio;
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
