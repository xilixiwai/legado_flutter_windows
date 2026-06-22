# AnalyzeUrl 完整实现方案

## 问题根源

原项目的 `AnalyzeUrl` 是一个**完整的 URL 规则引擎**，负责：
1. 解析 URL 中的 JSON 配置（method、headers、body、webView、retry、js 等）
2. 替换参数（key、page、js）
3. 执行请求
4. 返回响应

当前 Windows 项目只实现了**片段**，导致：
- 生成了 URL 配置字符串，但无法解析执行
- 每个环节都有遗漏，需要反复修补

---

## 原项目 AnalyzeUrl 功能清单

| 功能 | 说明 | Windows 项目状态 |
|------|------|-----------------|
| URL 解析 | 解析 `url,{"method":"POST",...}` 格式 | ❌ 未实现 |
| 参数替换 | 处理 `{{key}}`、`<page>`、`{{@js:...}}` | ❌ 未实现 |
| JS 执行 | 执行 URL 中的 `<js></js>` 代码 | ❌ 未实现 |
| GET 请求 | 发送 GET 请求 | ✅ 已实现 |
| POST 请求 | 发送 POST 请求（JSON/Form） | ❌ 未实现 |
| 自定义 Headers | 支持 URL 配置中的 headers | ❌ 未实现 |
| 重试机制 | 支持 retry 参数 | ❌ 未实现 |
| WebView | 支持 webView 参数 | ✅ 已实现 |
| Cookie 处理 | 合并 Cookie | ❌ 未实现 |

---

## 实现方案

### 1. 新建 `lib/model/analyze_url.dart`

```dart
import 'dart:convert';
import 'package:dio/dio.dart';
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
      'User-Agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 Safari/604.1',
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
  void _parseUrl() {
    // 匹配: url , {"key":"value"}
    final match = RegExp(r'^(.*?),(?=\{.*\}$)').firstMatch(rawUrl);
    
    String urlPart;
    Map<String, dynamic> config = {};

    if (match != null) {
      urlPart = match.group(1)!.trim();
      final configJson = rawUrl.substring(match.start + 1);
      try {
        config = json.decode(configJson) as Map<String, dynamic>;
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

    LogHelper.debug('[AnalyzeUrl] url=$url, method=$method, retry=$retry, webView=$useWebView');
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
        );

        Response response;
        if (method == RequestMethod.POST) {
          LogHelper.networkRequest('POST', url);
          response = await dio.post(url, data: body, options: options);
        } else {
          LogHelper.networkRequest('GET', url);
          response = await dio.get(url, options: options);
        }

        LogHelper.debug('HTTP响应状态码: ${response.statusCode}');
        return response.data?.toString();
      } catch (e) {
        LogHelper.networkError(url, e);
        if (i < retry) {
          LogHelper.debug('[AnalyzeUrl] 重试 ${i + 1}/$retry');
          await Future.delayed(const Duration(seconds: 1));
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
          await Future.delayed(const Duration(seconds: 1));
        }
      }
    }
    return null;
  }
}
```

---

### 2. 集成到 BookContentService

```dart
// lib/model/book_content.dart

import 'analyze_url.dart';

// 在 _fetchContent 方法中：
static Future<String?> _fetchContent({
  required BookSource source,
  required Book book,
  required BookChapter chapter,
  CacheDao? cacheDao,
}) async {
  // ... 现有代码 ...

  // 构建 book/chapter Map
  final bookMap = _bookToJsMap(book);
  final chapterMap = _chapterToJsMap(chapter);

  // 使用 AnalyzeUrl 解析和执行请求
  final analyzeUrl = AnalyzeUrl(
    rawUrl: chapter.url,
    baseUrl: book.bookUrl,
    headerMap: _parseHeaders(source.header),
    bookInfo: bookMap,
    chapterInfo: chapterMap,
  );

  String? response;
  if (analyzeUrl.useWebView) {
    response = await WebViewLoader.load(analyzeUrl.url);
  } else {
    response = await analyzeUrl.request();
  }

  // ... 后续解析代码 ...
}
```

---

### 3. 参数替换功能（可选，后续实现）

```dart
/// 替换 URL 中的参数
String _replaceParams(String url) {
  var result = url;

  // 替换 {{key}} 变量
  if (result.contains('{{') && result.contains('}}')) {
    final pattern = RegExp(r'\{\{(.*?)\}\}');
    result = result.replaceAllMapped(pattern, (match) {
      final key = match.group(1) ?? '';
      return _variables[key] ?? '';
    });
  }

  // 替换 <page> 页码
  if (result.contains('<page>') && page != null) {
    result = result.replaceAll('<page>', page.toString());
  }

  return result;
}
```

---

## 实现步骤

### 第一阶段：基础功能（1-2 小时）
1. ✅ 新建 `lib/model/analyze_url.dart`
2. ✅ 实现 URL 解析（method、headers、body）
3. ✅ 实现请求执行（GET/POST）
4. ✅ 集成到 `BookContentService`

### 第二阶段：增强功能（可选）
1. 参数替换（key、page、js）
2. Cookie 处理
3. 代理支持

---

## 验收标准

- [ ] 支持 URL 中的 JSON 配置解析
- [ ] 支持 POST 方法和请求体
- [ ] 支持自定义 headers
- [ ] 支持重试机制
- [ ] 正文内容正常获取
- [ ] 现有书源不受影响

---

## 与当前代码的关系

| 文件 | 作用 | 修改方式 |
|------|------|---------|
| `analyze_url.dart` | **新建** - URL 规则引擎 | 新建 |
| `book_content.dart` | 使用 AnalyzeUrl | 修改 `_fetchContent` 方法 |
| `analyze_rule.dart` | 规则解析 | 保持不变 |

---

## 总结

这不是"修一个 Bug"，而是**补全一个核心功能模块**。

原项目的 `AnalyzeUrl` 是规则引擎的入口，负责：
1. 解析 URL 配置
2. 执行请求
3. 返回响应

当前 Windows 项目只实现了第 3 步（执行请求），遗漏了第 1、2 步。

**一次性实现 AnalyzeUrl，才能从根本上解决问题。**
