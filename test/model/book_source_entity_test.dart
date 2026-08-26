import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/entities/book_source.dart';

void main() {
  group('BookSource entity', () {
    test('preserves source variable during JSON round trip', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'variable source',
        variable: '{"token":"abc","page":"2"}',
      );

      final decoded = BookSource.fromJson(source.toJson());

      expect(decoded.variable, '{"token":"abc","page":"2"}');
    });

    group('copyWith 可空字段', () {
      const source = BookSource(
        bookSourceUrl: 'https://example.com',
        bookSourceName: 'named source',
        loginUrl: 'https://example.com/login',
        bookSourceGroup: '分组',
        ruleContent: '{"content":"#nr"}',
        charset: 'utf-8',
      );

      test('显式传 null 会清空字段', () {
        final cleared = source.copyWith(loginUrl: null);
        expect(cleared.loginUrl, isNull);
      });

      test('不传该参数时保留原值', () {
        final untouched = source.copyWith(bookSourceName: '改名');
        expect(untouched.loginUrl, 'https://example.com/login');
        expect(untouched.bookSourceGroup, '分组');
        expect(untouched.charset, 'utf-8');
      });

      test('传新值时正常覆盖', () {
        final updated = source.copyWith(loginUrl: 'https://other/login');
        expect(updated.loginUrl, 'https://other/login');
      });

      test('可同时清空多个字段', () {
        final cleared = source.copyWith(
          loginUrl: null,
          bookSourceGroup: null,
          charset: null,
        );
        expect(cleared.loginUrl, isNull);
        expect(cleared.bookSourceGroup, isNull);
        expect(cleared.charset, isNull);
        // 未涉及的字段不受影响
        expect(cleared.ruleContent, '{"content":"#nr"}');
        expect(cleared.bookSourceName, 'named source');
      });
    });
  });
}
