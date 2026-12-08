import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../database/tables/cookies_table.dart';
import '../../utils/source_cookie_store.dart';

part 'cookie_dao.g.dart';

@DriftAccessor(tables: [Cookies])
class CookieDao extends DatabaseAccessor<AppDatabase> with _$CookieDaoMixin {
  CookieDao(super.db) : _cookieAccess = SourceCookieStore.forOwner(db);

  final CookieAccess? _cookieAccess;

  Future<List<Cooky>> getAllCookies() => select(cookies).get();

  Stream<List<Cooky>> watchAllCookies() => select(cookies).watch();

  Future<Cooky?> getCookieByHost(String host) =>
      (select(cookies)..where((t) => t.host.equals(host))).getSingleOrNull();

  Future<int> insertCookie(CookiesCompanion cookie) =>
      into(cookies).insert(cookie);

  Future<bool> updateCookie(CookiesCompanion cookie) =>
      update(cookies).replace(cookie);

  Future<int> deleteCookie(String host) {
    _cookieAccess?.remove(host, persist: false);
    return (delete(cookies)..where((t) => t.host.equals(host))).go();
  }

  Future<void> saveCookie(String host, String cookieStr) async {
    _cookieAccess?.save(host, cookieStr, persist: false);
    final existing = await getCookieByHost(host);
    if (existing != null) {
      await (update(cookies)..where((t) => t.host.equals(host))).write(
        CookiesCompanion(cookie: Value(cookieStr)),
      );
    } else {
      await into(
        cookies,
      ).insert(CookiesCompanion.insert(host: host, cookie: Value(cookieStr)));
    }
  }

  Future<void> deleteAllCookies() {
    _cookieAccess?.replaceAll({});
    return delete(cookies).go();
  }

  Future<List<Cooky>> getCookiesByDomain(String domain) =>
      (select(cookies)..where((t) => t.host.like('%$domain%'))).get();
}
