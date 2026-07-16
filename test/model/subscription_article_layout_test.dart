import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/subscription/subscription_article_layout.dart';

void main() {
  test('maps source-project article styles to supported layouts', () {
    expect(subscriptionArticleLayoutFor(0), SubscriptionArticleLayout.compact);
    expect(subscriptionArticleLayoutFor(1), SubscriptionArticleLayout.featured);
    expect(subscriptionArticleLayoutFor(2), SubscriptionArticleLayout.grid);
  });

  test('falls back to compact layout for unknown article styles', () {
    expect(subscriptionArticleLayoutFor(-1), SubscriptionArticleLayout.compact);
    expect(subscriptionArticleLayoutFor(3), SubscriptionArticleLayout.compact);
  });
}
