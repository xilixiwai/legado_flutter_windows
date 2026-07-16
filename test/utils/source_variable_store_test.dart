import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/source_variable_store.dart';

void main() {
  tearDown(() {
    SourceVariableStore.replaceAll({});
  });

  group('SourceVariableStore', () {
    test('normalizes and returns variables by source url and host', () {
      SourceVariableStore.saveInMemory(
        'https://example.com',
        '{"token":"abc"}',
      );

      expect(
        SourceVariableStore.variableForSourceUrl('https://example.com'),
        '{"token":"abc"}',
      );
      expect(
        SourceVariableStore.variableForUrl('https://m.example.com/book'),
        '{"token":"abc"}',
      );
    });

    test('merges updates into existing variables', () {
      SourceVariableStore.saveInMemory(
        'https://example.com',
        '{"token":"old"}',
      );

      final merged = SourceVariableStore.mergeInMemory('https://example.com', {
        'token': 'new',
        'page': '2',
      }, persist: false);

      expect(merged, '{"token":"new","page":"2"}');
      expect(
        SourceVariableStore.variableForSourceUrl('https://example.com'),
        merged,
      );
    });
  });
}
