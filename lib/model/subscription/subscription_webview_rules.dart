import '../../analyzer/analyze_rule.dart';
import '../../data/database/app_database.dart';
import '../../utils/logger.dart';

class SubscriptionUrlInterceptionResult {
  final bool intercepted;
  final List<JsStartBrowserRequest> startBrowserRequests;

  const SubscriptionUrlInterceptionResult({
    required this.intercepted,
    this.startBrowserRequests = const [],
  });
}

class SubscriptionWebViewRules {
  SubscriptionWebViewRules._();

  static SubscriptionUrlInterceptionResult evaluateUrlInterceptor({
    required SubscriptionSource source,
    required String url,
  }) {
    final script = source.jsUrlInterceptor?.trim() ?? '';
    if (script.isEmpty || url.trim().isEmpty) {
      return const SubscriptionUrlInterceptionResult(intercepted: false);
    }

    try {
      final rule = AnalyzeRule(baseUrl: url)
        ..setContent(url)
        ..setSource(_sourceContext(source))
        ..put('url', url);
      final result = rule.evalJS(script, content: url, result: url).trim();
      return SubscriptionUrlInterceptionResult(
        intercepted: _isTrue(result),
        startBrowserRequests: rule.startBrowserRequests,
      );
    } catch (e, stackTrace) {
      LogHelper.warning(
        '[订阅源] URL 拦截 JS 执行失败: $url',
        error: e,
        stackTrace: stackTrace,
      );
      return const SubscriptionUrlInterceptionResult(intercepted: false);
    }
  }

  static Map<String, String> _sourceContext(SubscriptionSource source) => {
    'sourceUrl': source.sourceUrl,
    'sourceName': source.sourceName,
    'sourceGroup': source.sourceGroup ?? '',
    'header': source.header ?? '',
    'variable': source.variable ?? '',
    'loginUrl': source.loginUrl ?? '',
    'injectJs': source.injectJs ?? '',
    'jsUrlInterceptor': source.jsUrlInterceptor ?? '',
  };

  static bool _isTrue(String value) {
    switch (value.trim().toLowerCase()) {
      case 'true':
      case '1':
      case 'yes':
        return true;
      default:
        return false;
    }
  }
}
