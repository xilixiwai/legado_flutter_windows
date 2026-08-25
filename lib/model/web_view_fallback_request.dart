import '../loader/web_view_loader.dart';
import '../utils/logger.dart';

/// Fetches a page that a book source asked to render in a WebView, falling
/// back to a plain HTTP request when the headless WebView cannot deliver.
///
/// The desktop port runs WebView2 headless, so a site guarded by an
/// interactive security challenge (Cloudflare and friends) can never be
/// cleared there — nobody is around to click. Upstream Android does not need
/// this fallback because its WebView is a full visible browser. Meanwhile the
/// ordinary Dio path often does succeed on those sites, because it reuses the
/// `cf_clearance` cookie already stored for the host. Treating a failed
/// headless render as "no content" therefore throws away a working route.
class WebViewFallbackRequest {
  /// Runs [webViewAttempt] when the source asked for a WebView, and
  /// [plainAttempt] whenever the WebView route is unavailable or came back
  /// empty.
  ///
  /// [webViewAttempt] is skipped entirely while [url]'s host is known to
  /// defeat the headless challenge, so a book whose every chapter is behind
  /// the challenge stops paying the probe cost per chapter.
  static Future<String?> fetch({
    required bool useWebView,
    required String url,
    required Future<String?> Function() webViewAttempt,
    required Future<String?> Function() plainAttempt,
    String tag = 'Network',
  }) async {
    if (!useWebView) return plainAttempt();

    if (WebViewLoader.isChallengeBlocked(url)) {
      Logger.warning(
        'WebView 站点无法通过无头安全验证，直接改用普通请求: $url',
        tag: tag,
      );
      return plainAttempt();
    }

    final generation = WebViewLoader.loadGeneration;
    final webViewResponse = await webViewAttempt();
    if (webViewResponse != null && webViewResponse.isNotEmpty) {
      return webViewResponse;
    }

    // A cancelled load is not a failed one: the user left the page, so
    // retrying over HTTP would only resurrect work they abandoned.
    if (WebViewLoader.loadGeneration != generation) return webViewResponse;

    Logger.warning('WebView 未取到内容，回退普通请求: $url', tag: tag);
    return plainAttempt();
  }
}
