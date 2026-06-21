import 'dart:convert';
import '../utils/logger.dart';

/// 图片 URL 提取工具
/// 用于从 HTML 内容中提取图片 URL 列表（漫画书源专用）
class ImageUrlExtractor {
  /// 从 HTML 内容中提取图片 URL 列表
  static List<String> extractFromHtml(String html, String baseUrl) {
    if (html.isEmpty) return [];

    final urls = <String>[];
    final seen = <String>{};

    try {
      // 提取 <img> 标签的 src
      final imgReg = RegExp(r'<img[^>]*src=["\x27]([^"\x27]*)["\x27][^>]*>', caseSensitive: false);
      for (final match in imgReg.allMatches(html)) {
        final src = match.group(1);
        if (src != null && src.isNotEmpty) {
          urls.add(src);
        }
      }

      // 提取 data-src（懒加载）
      final dataSrcReg = RegExp(r'<img[^>]*data-src=["\x27]([^"\x27]*)["\x27][^>]*>', caseSensitive: false);
      for (final match in dataSrcReg.allMatches(html)) {
        final src = match.group(1);
        if (src != null && src.isNotEmpty) {
          urls.add(src);
        }
      }

      // 提取 CSS background-image
      final bgReg = RegExp(r'background[^"]*:\s*url\(["\x27]?([^"\x27\)\s]+)["\x27]?\)', caseSensitive: false);
      for (final match in bgReg.allMatches(html)) {
        final src = match.group(1);
        if (src != null && src.isNotEmpty) {
          urls.add(src);
        }
      }

      // 规范化 URL 并去重
      final result = <String>[];
      for (final url in urls) {
        final normalized = normalizeUrl(url, baseUrl);
        if (normalized.isNotEmpty && !seen.contains(normalized)) {
          seen.add(normalized);
          result.add(normalized);
        }
      }

      LogHelper.debug('[图片提取] 从 HTML 中提取到 ${result.length} 个图片 URL');
      return result;
    } catch (e) {
      LogHelper.error('[图片提取] 提取失败', error: e);
      return [];
    }
  }

  /// 从 JSON 数据中提取图片 URL
  static List<String> extractFromJson(String jsonStr, String baseUrl) {
    final urls = <String>[];

    try {
      final dynamic data = jsonDecode(jsonStr);
      _extractUrlsFromDynamic(data, urls);

      // 规范化 URL
      final result = <String>[];
      final seen = <String>{};
      for (final url in urls) {
        final normalized = normalizeUrl(url, baseUrl);
        if (normalized.isNotEmpty && !seen.contains(normalized)) {
          seen.add(normalized);
          result.add(normalized);
        }
      }

      return result;
    } catch (e) {
      LogHelper.warning('[图片提取] JSON 解析失败', error: e);
      return [];
    }
  }

  /// 递归从动态数据中提取 URL
  static void _extractUrlsFromDynamic(dynamic data, List<String> urls) {
    if (data is String) {
      if (_isImageUrl(data)) {
        urls.add(data);
      }
    } else if (data is Map) {
      for (final value in data.values) {
        _extractUrlsFromDynamic(value, urls);
      }
    } else if (data is List) {
      for (final item in data) {
        _extractUrlsFromDynamic(item, urls);
      }
    }
  }

  /// 判断字符串是否为图片 URL
  static bool _isImageUrl(String url) {
    if (url.isEmpty) return false;

    // 检查是否为 URL 格式
    if (!url.startsWith('http://') &&
        !url.startsWith('https://') &&
        !url.startsWith('//') &&
        !url.startsWith('data:')) {
      return false;
    }

    // 检查是否包含图片扩展名
    final lowerUrl = url.toLowerCase();
    final imageExtensions = ['.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp'];
    for (final ext in imageExtensions) {
      if (lowerUrl.contains(ext)) return true;
    }

    // 检查是否为 data:image 格式
    if (lowerUrl.startsWith('data:image/')) return true;

    return false;
  }

  /// 规范化 URL（相对路径→绝对路径）
  static String normalizeUrl(String url, String baseUrl) {
    if (url.isEmpty) return '';

    // 处理 data: URL
    if (url.startsWith('data:')) return url;

    // 处理协议相对 URL
    if (url.startsWith('//')) {
      final uri = Uri.tryParse(baseUrl);
      if (uri != null) {
        return '${uri.scheme}:$url';
      }
      return 'https:$url';
    }

    // 处理绝对 URL
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }

    // 处理相对 URL
    try {
      final base = Uri.parse(baseUrl);
      final resolved = base.resolve(url);
      return resolved.toString();
    } catch (e) {
      LogHelper.warning('[URL规范化] 失败: url=$url, baseUrl=$baseUrl');
      return url;
    }
  }
}
