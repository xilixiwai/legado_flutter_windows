/// URL 工具类 - 统一处理 URL 补全和标准化
class UrlUtils {
  /// 将相对 URL 补全为绝对 URL
  ///
  /// [url] - 原始 URL（可能是相对路径）
  /// [baseUrl] - 基础 URL（用于补全相对路径）
  ///
  /// 示例：
  /// - absolute('/read/2904/', 'https://example.com/book/1') → 'https://example.com/read/2904/'
  /// - absolute('cover.jpg', 'https://example.com/book/1') → 'https://example.com/book/cover.jpg'
  /// - absolute('//cdn.example.com/img.jpg', 'https://example.com') → 'https://cdn.example.com/img.jpg'
  /// - absolute('https://example.com/img.jpg', ...) → 'https://example.com/img.jpg' (不变)
  static String absolute(String? url, String baseUrl) {
    if (url == null || url.isEmpty) return '';
    url = url.trim();

    // 已经是绝对 URL
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }

    // 协议相对 URL
    if (url.startsWith('//')) {
      return 'https:$url';
    }

    // 解析 baseUrl
    try {
      final baseUri = Uri.parse(baseUrl);

      // 绝对路径（从根目录开始）
      if (url.startsWith('/')) {
        return '${baseUri.scheme}://${baseUri.host}${baseUri.hasPort ? ':${baseUri.port}' : ''}$url';
      }

      // 相对路径
      return baseUri.resolve(url).toString();
    } catch (e) {
      // baseUrl 解析失败，返回原始 URL
      return url;
    }
  }

  /// 从 HTML 属性中提取并补全 URL
  ///
  /// [attrValue] - HTML 属性值
  /// [baseUrl] - 基础 URL
  ///
  /// 处理常见的 URL 格式问题：
  /// - 去除首尾空白
  /// - 处理 &amp; 实体
  /// - 补全相对路径
  static String fromAttribute(String? attrValue, String baseUrl) {
    if (attrValue == null || attrValue.isEmpty) return '';
    var url = attrValue.trim();

    // 处理 HTML 实体
    url = url.replaceAll('&amp;', '&');

    return absolute(url, baseUrl);
  }

  /// 提取 URL 中的域名
  static String? getHost(String url) {
    try {
      return Uri.parse(url).host;
    } catch (e) {
      return null;
    }
  }

  /// 判断是否是有效的 URL
  static bool isValidUrl(String? url) {
    if (url == null || url.isEmpty) return false;
    try {
      final uri = Uri.parse(url);
      return uri.hasScheme && uri.hasAuthority;
    } catch (e) {
      return false;
    }
  }
}
