@Skip('DAO 测试依赖 sqlite3 native assets，当前 flutter test 环境无法加载 sqlite3。')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/data/dao/cookie_dao.dart';

void main() {
  late AppDatabase db;
  late CookieDao dao;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    dao = CookieDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('CookieDao', () {
    test('insertCookie and getCookieByHost', () async {
      await dao.insertCookie(CookiesCompanion.insert(
        host: 'example.com',
        cookie: const Value('session=abc123'),
      ));

      final result = await dao.getCookieByHost('example.com');
      expect(result, isNotNull);
      expect(result!.cookie, 'session=abc123');
    });

    test('getAllCookies returns all cookies', () async {
      await dao.insertCookie(CookiesCompanion.insert(
        host: 'a.com',
        cookie: const Value('cookie_a'),
      ));
      await dao.insertCookie(CookiesCompanion.insert(
        host: 'b.com',
        cookie: const Value('cookie_b'),
      ));

      final cookies = await dao.getAllCookies();
      expect(cookies.length, 2);
    });

    test('deleteCookie removes cookie by host', () async {
      await dao.insertCookie(CookiesCompanion.insert(host: 'a.com'));
      await dao.insertCookie(CookiesCompanion.insert(host: 'b.com'));

      await dao.deleteCookie('a.com');

      final remaining = await dao.getAllCookies();
      expect(remaining.length, 1);
      expect(remaining.first.host, 'b.com');
    });

    test('saveCookie inserts new or updates existing', () async {
      await dao.saveCookie('example.com', 'old_cookie');

      var result = await dao.getCookieByHost('example.com');
      expect(result!.cookie, 'old_cookie');

      await dao.saveCookie('example.com', 'new_cookie');

      result = await dao.getCookieByHost('example.com');
      expect(result!.cookie, 'new_cookie');

      final all = await dao.getAllCookies();
      expect(all.length, 1);
    });

    test('getCookiesByDomain finds cookies matching domain', () async {
      await dao.insertCookie(CookiesCompanion.insert(
        host: 'www.example.com',
        cookie: const Value('cookie1'),
      ));
      await dao.insertCookie(CookiesCompanion.insert(
        host: 'api.example.com',
        cookie: const Value('cookie2'),
      ));
      await dao.insertCookie(CookiesCompanion.insert(
        host: 'other.com',
        cookie: const Value('cookie3'),
      ));

      final exampleCookies = await dao.getCookiesByDomain('example.com');
      expect(exampleCookies.length, 2);
    });

    test('deleteAllCookies removes everything', () async {
      await dao.insertCookie(CookiesCompanion.insert(host: 'a.com'));
      await dao.insertCookie(CookiesCompanion.insert(host: 'b.com'));

      await dao.deleteAllCookies();

      final all = await dao.getAllCookies();
      expect(all.isEmpty, true);
    });
  });
}
