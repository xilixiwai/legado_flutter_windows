import 'dart:convert';
import 'package:dio/dio.dart';
import '../utils/logger.dart';
import 'dio_helper.dart';

/// URL 请求方法
enum RequestMethod { GET, POST }

/// URL 配置选项
class UrlOption {
  final String? method;
  final String? charset;
  final Map<String, dynamic>? headers;
  final dynamic body;
  final int retry;
  final bool useWebView;
  final String? webJs;
  final String? js;

  UrlOption({
    this.method,
    this.charset,
    this.headers,
    this.body,
    this.retry = 0,
    this.useWebView = false,
    this.webJs,
    this.js,
  });

  factory UrlOption.fromJson(Map<String, dynamic> json) {
    return UrlOption(
      method: json['method']?.toString().toUpperCase(),
      charset: json['charset']?.toString(),
      headers: json['headers'] as Map<String, dynamic>?,
      body: json['body'],
      retry: json['retry'] as int? ?? 0,
      useWebView: json['webView'] == true || json['webView'] == 'true',
      webJs: json['webJs']?.toString(),
      js: json['js']?.toString(),
    );
  }
}

/// AnalyzeUrl - URL 规则引擎
/// 解析 URL 配置，执行请求，返回响应
class AnalyzeUrl {
  final String rawUrl;
  final String? baseUrl;
  final Map<String, String>? headerMap;
  final Map<String, String>? bookInfo;
  final Map<String, String>? chapterInfo;

  late String url;
  late String urlNoQuery;
  late RequestMethod method;
  late Map<String, String> headers;
  String? body;
  String? encodedForm;
  String? encodedQuery;
  int retry = 0;
  bool useWebView = false;
  String? webJs;

  static const _defaultUA = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 Safari/604.1';

  AnalyzeUrl({
    required this.rawUrl,
    this.baseUrl,
    this.headerMap,
    this.bookInfo,
    this.chapterInfo,
  }) {
    _init();
  }

  /// 初始化：解析 URL 和配置
  void _init() {
    // 1. 合并默认 headers
    headers = {
      'User-Agent': _defaultUA,
      'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
      'Accept-Encoding': 'gzip, deflate',
      'Connection': 'keep-alive',
    };
    if (headerMap != null) {
      headers.addAll(headerMap!);
    }

    // 2. 解析 URL 配置
    _parseUrl();
  }

  /// 解析 URL，提取基础 URL 和配置
  /// 格式: url,{"method":"POST","headers":{},"body":"..."}
  void _parseUrl() {
    // 使用 indexOf 查找 ',{' 的位置，避免正则表达式的问题
    final configStart = rawUrl.indexOf(',{');

    String urlPart;
    Map<String, dynamic> config = {};

    if (configStart > 0) {
      urlPart = rawUrl.substring(0, configStart).trim();
      final configJson = rawUrl.substring(configStart + 1);
      try {
        config = json.decode(configJson) as Map<String, dynamic>;
        LogHelper.debug('[AnalyzeUrl] 解析到 URL 配置: $config');
      } catch (e) {
        LogHelper.warning('[AnalyzeUrl] JSON 解析失败: $configJson');
      }
    } else {
      urlPart = rawUrl.trim();
    }

    // 3. 处理相对 URL
    url = _getAbsoluteUrl(urlPart);
    urlNoQuery = url;

    // 4. 应用配置
    final option = UrlOption.fromJson(config);
    _applyOption(option);
  }

  /// 应用 URL 配置选项
  void _applyOption(UrlOption option) {
    // method
    if (option.method == 'POST') {
      method = RequestMethod.POST;
    } else {
      method = RequestMethod.GET;
    }

    // headers
    if (option.headers != null) {
      option.headers!.forEach((key, value) {
        headers[key] = value.toString();
      });
    }

    // body
    body = option.body?.toString();

    // retry
    retry = option.retry;

    // webView
    useWebView = option.useWebView;
    webJs = option.webJs;

    // 处理 POST body
    if (method == RequestMethod.POST && body != null) {
      final contentType = headers['Content-Type'];
      if (contentType == null || contentType.isEmpty) {
        // 默认使用 JSON
        headers['Content-Type'] = 'application/json';
      }
    }

    // ===== 诊断日志 2/5: 最终请求 URL =====
    LogHelper.info('[CONTENT] requestUrl=$url');
    // ===== 诊断日志 3/5: 请求体 =====
    if (body != null) {
      LogHelper.info('[CONTENT] requestBody=${body!.length > 500 ? '${body!.substring(0, 500)}...' : body}');
    }
    LogHelper.debug('[AnalyzeUrl] method=$method, retry=$retry, webView=$useWebView');
    LogHelper.debug('[AnalyzeUrl] headers=$headers');
  }

  /// 获取绝对 URL
  String _getAbsoluteUrl(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    if (baseUrl == null) return url;
    try {
      final base = Uri.parse(baseUrl!);
      return base.resolve(url).toString();
    } catch (e) {
      return url;
    }
  }

  /// 执行请求，返回响应字符串
  Future<String?> request() async {
    final dio = DioHelper.create();

    for (int i = 0; i <= retry; i++) {
      try {
        final options = Options(
          headers: headers,
          receiveTimeout: const Duration(seconds: 30),
          responseType: ResponseType.plain,  // 确保返回原始字符串
        );

        Response response;
        if (method == RequestMethod.POST) {
          LogHelper.networkRequest('POST', url);
          response = await dio.post(url, data: body, options: options);
        } else {
          LogHelper.networkRequest('GET', url);
          response = await dio.get(url, options: options);
        }

        // ===== 诊断日志 4/5: 服务器响应 =====
        final responseStr = response.data?.toString() ?? '';
        LogHelper.info('[CONTENT] response: statusCode=${response.statusCode}, length=${responseStr.length}, preview=${responseStr.length > 300 ? '${responseStr.substring(0, 300)}...' : responseStr}');
        return responseStr;
      } catch (e) {
        LogHelper.networkError(url, e);
        if (i < retry) {
          LogHelper.debug('[AnalyzeUrl] 重试 ${i + 1}/$retry');
          await Future.delayed(const Duration(seconds: 1));
        } else {
          LogHelper.error('[AnalyzeUrl] 请求失败', error: e);
        }
      }
    }
    return null;
  }

  /// 执行请求，返回 Response 对象
  Future<Response?> requestResponse() async {
    final dio = DioHelper.create();

    for (int i = 0; i <= retry; i++) {
      try {
        final options = Options(
          headers: headers,
          receiveTimeout: const Duration(seconds: 30),
        );

        Response response;
        if (method == RequestMethod.POST) {
          LogHelper.networkRequest('POST', url);
          response = await dio.post(url, data: body, options: options);
        } else {
          LogHelper.networkRequest('GET', url);
          response = await dio.get(url, options: options);
        }

        return response;
      } catch (e) {
        LogHelper.networkError(url, e);
        if (i < retry) {
          LogHelper.debug('[AnalyzeUrl] 重试 ${i + 1}/$retry');
          await Future.delayed(const Duration(seconds: 1));
        } else {
          LogHelper.error('[AnalyzeUrl] 请求失败', error: e);
        }
      }
    }
    return null;
  }

  /// 获取用户代理
  String getUserAgent() {
    return headers['User-Agent'] ?? _defaultUA;
  }

  /// 是否为 POST 请求
  bool isPost() {
    return method == RequestMethod.POST;
  }
}
