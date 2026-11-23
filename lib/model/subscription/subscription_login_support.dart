import '../../data/database/app_database.dart' hide BookSource;
import '../../data/entities/book_source.dart';

extension SubscriptionSourceLoginSupport on SubscriptionSource {
  /// Reuses the common source-login flow without changing subscription storage.
  BookSource toLoginBookSource() => BookSource(
    bookSourceUrl: sourceUrl,
    bookSourceName: sourceName,
    bookSourceGroup: sourceGroup,
    enabled: enabled,
    enabledCookieJar: enabledCookieJar,
    header: header,
    loginUrl: loginUrl,
    loginUi: loginUi,
    loginCheckJs: loginCheckJs,
    variable: variable,
    jsLib: jsLib,
  );
}
