import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/source_variable_utils.dart';

void main() {
  group('SourceVariableUtils', () {
    test('merges updates into source variable JSON', () {
      final merged = SourceVariableUtils.merge('{"token":"old","page":"1"}', {
        'token': 'new',
        'sid': 'abc',
      });

      expect(SourceVariableUtils.decode(merged), {
        'token': 'new',
        'page': '1',
        'sid': 'abc',
      });
    });

    test('keeps original raw value when updates are empty', () {
      expect(
        SourceVariableUtils.merge('{"token":"old"}', const {}),
        '{"token":"old"}',
      );
    });
  });
}
