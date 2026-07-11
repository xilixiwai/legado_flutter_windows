import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/subscription_article_dao.dart';

void main() {
  group('SubscriptionArticleDao refresh merge', () {
    test('keeps fetched content when the refreshed feed has no body', () {
      expect(
        SubscriptionArticleDao.shouldKeepExistingContentForRefresh(
          const Value.absent(),
        ),
        isTrue,
      );
      expect(
        SubscriptionArticleDao.shouldKeepExistingContentForRefresh(
          const Value(null),
        ),
        isTrue,
      );
      expect(
        SubscriptionArticleDao.shouldKeepExistingContentForRefresh(
          const Value('  \n  '),
        ),
        isTrue,
      );
    });

    test('uses a non-empty body returned by a refreshed feed', () {
      expect(
        SubscriptionArticleDao.shouldKeepExistingContentForRefresh(
          const Value('Updated article body'),
        ),
        isFalse,
      );
    });
  });
}
