import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/subscription/subscription_login_support.dart';

void main() {
  test('adapts subscription login fields to the common login flow', () {
    const source = SubscriptionSource(
      sourceUrl: 'https://example.com/feed',
      sourceName: 'Subscription',
      enabled: true,
      lastUpdateTime: 0,
      customOrder: 0,
      singleUrl: false,
      enableJs: false,
      enabledCookieJar: true,
      loadWithBaseUrl: false,
      cacheFirst: false,
      preload: false,
      showWebLog: false,
      articleStyle: 0,
      loginUrl: '/login',
      loginUi: '[{"name":"账号","type":"text"}]',
      loginCheckJs: 'return true;',
    );

    final loginSource = source.toLoginBookSource();

    expect(loginSource.bookSourceUrl, source.sourceUrl);
    expect(loginSource.loginUrl, '/login');
    expect(loginSource.loginUi, contains('账号'));
    expect(loginSource.loginCheckJs, 'return true;');
    expect(loginSource.enabledCookieJar, isTrue);
  });
}
