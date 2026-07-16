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
  });
}
