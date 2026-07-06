import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:charset/charset.dart';
import '../analyzer/js_runtime.dart';
import '../utils/logger.dart';
import '../utils/url_utils.dart';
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
      retry: _parseRetry(json['retry']),
      useWebView: json['webView'] == true || json['webView'] == 'true',
      webJs: json['webJs']?.toString(),
      js: json['js']?.toString(),
    );
  }

  static int _parseRetry(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value < 0 ? 0 : value;
    return int.tryParse(value.toString()) ?? 0;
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
  String? charset;
  String? encodedForm;
  String? encodedQuery;
  int retry = 0;
  bool useWebView = false;
  String? webJs;

  static const _defaultUA =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 Safari/604.1';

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
      'Accept':
          'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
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
    body = _bodyToString(option.body);
    charset = option.charset;

    // retry
    retry = option.retry;

    // webView
    useWebView = option.useWebView;
    webJs = option.webJs;
    if (option.js != null && option.js!.isNotEmpty) {
      final jsUrl = _executeUrlJs(option.js!);
      if (jsUrl != null && jsUrl.isNotEmpty) {
        url = jsUrl;
      }
    }

    // 处理 POST body
    if (method == RequestMethod.POST && body != null) {
      final contentType = headers['Content-Type'];
      if (contentType == null || contentType.isEmpty) {
        // 默认使用 JSON
        headers['Content-Type'] = 'application/json';
      }
    }

    Logger.module('network', 'requestUrl=$url', tag: 'Network');
    if (body != null) {
      Logger.module('network', 'requestBody长度=${body!.length}', tag: 'Network');
    }
  }

  String? _bodyToString(dynamic value) {
    if (value == null) return null;
    if (value is String) return value;
    return json.encode(value);
  }

  String? _executeUrlJs(String js) {
    final runtime = JsRuntime.acquire();
    try {
      final globals = <String, dynamic>{
        'result': url,
        if (bookInfo != null) 'book': bookInfo,
        if (chapterInfo != null) 'chapter': chapterInfo,
      };
      final result = runtime.evaluateWithContext(js, globals: globals);
      final value = result?.toString();
      if (value == null ||
          value.isEmpty ||
          value.contains('ReferenceError') ||
          value.contains('SyntaxError') ||
          value.contains('TypeError')) {
        return null;
      }
      return value;
    } catch (e) {
      LogHelper.warning('[AnalyzeUrl] js 执行失败', error: e);
      return null;
    } finally {
      JsRuntime.release(runtime);
    }
  }

  /// 获取绝对 URL
  String _getAbsoluteUrl(String url) {
    if (baseUrl == null) return url;
    return UrlUtils.absolute(url, baseUrl!);
  }

  /// 执行请求，返回响应字符串
  Future<String?> request() async {
    if (!UrlUtils.isHttpUrl(url)) {
      LogHelper.warning('[AnalyzeUrl] 跳过非 HTTP 请求: $url');
      return null;
    }

    final dio = DioHelper.create();

    for (int i = 0; i <= retry; i++) {
      try {
        final options = Options(
          headers: headers,
          receiveTimeout: const Duration(seconds: 30),
          responseType: ResponseType.bytes,
          validateStatus: (_) => true,
        );

        Response response;
        if (method == RequestMethod.POST) {
          LogHelper.networkRequest('POST', url);
          response = await dio.post(url, data: body, options: options);
        } else {
          LogHelper.networkRequest('GET', url);
          response = await dio.get(url, options: options);
        }

        final responseStr =
            _decodeResponseData(
              response.data,
              charset: charset,
              contentType: response.headers.value(Headers.contentTypeHeader),
            ) ??
            '';
        Logger.module(
          'network',
          '响应: statusCode=${response.statusCode}, 长度=${responseStr.length}',
          tag: 'Network',
        );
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
    if (!UrlUtils.isHttpUrl(url)) {
      LogHelper.warning('[AnalyzeUrl] 跳过非 HTTP 请求: $url');
      return null;
    }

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

  static String? _decodeResponseData(
    dynamic data, {
    String? charset,
    String? contentType,
  }) {
    if (data == null) return null;
    if (data is String) return data;
    if (data is Map) return json.encode(data);

    final bytes = data is List<int>
        ? data
        : data is List
        ? data.every((e) => e is int)
              ? data.cast<int>()
              : null
        : null;
    if (bytes == null && data is List) return json.encode(data);
    if (bytes == null) return data.toString();
    if (bytes.isEmpty) return '';

    final charsetName =
        _normalizeCharset(charset) ??
        _charsetFromContentType(contentType) ??
        _charsetFromHtml(bytes);
    return _decodeBytes(bytes, charsetName);
  }

  static String _decodeBytes(List<int> bytes, String? charsetName) {
    switch (_normalizeCharset(charsetName)) {
      case 'gbk':
      case 'gb2312':
      case 'gb18030':
        return GbkCodec(allowMalformed: true).decode(bytes);
      case 'latin1':
      case 'iso-8859-1':
        return latin1.decode(bytes, allowInvalid: true);
      default:
        return utf8.decode(bytes, allowMalformed: true);
    }
  }

  static String? _charsetFromContentType(String? contentType) {
    if (contentType == null) return null;
    final match = RegExp(
      r"""charset\s*=\s*["']?([^;"']+)""",
      caseSensitive: false,
    ).firstMatch(contentType);
    return _normalizeCharset(match?.group(1));
  }

  static String? _charsetFromHtml(List<int> bytes) {
    final sample = latin1.decode(bytes.take(4096).toList(), allowInvalid: true);
    final match = RegExp(
      r"""<meta[^>]+charset\s*=\s*["']?\s*([^"'\s/>;]+)""",
      caseSensitive: false,
    ).firstMatch(sample);
    return _normalizeCharset(match?.group(1));
  }

  static String? _normalizeCharset(String? charset) {
    final value = charset?.trim().toLowerCase();
    if (value == null || value.isEmpty || value == 'auto' || value == '自动检测') {
      return null;
    }
    return value.replaceAll('_', '-');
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
