import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/source_args_store.dart';

void main() {
  tearDown(() {
    SourceArgsStore.replaceAll({});
  });

  group('SourceArgsStore', () {
    test('parses JSON and Map args', () {
      expect(SourceArgsStore.parseArgs('{"token":"abc","page":2}'), {
        'token': 'abc',
        'page': '2',
      });

      expect(SourceArgsStore.parseArgs({'token': 'abc', 'empty': ''}), {
        'token': 'abc',
        'empty': '',
      });
    });

    test('returns args by source url and matching host', () {
      SourceArgsStore.saveInMemory('https://example.com', {
        'token': 'abc',
      }, persist: false);

      expect(SourceArgsStore.argsForSourceUrl('https://example.com'), {
        'token': 'abc',
      });
      expect(SourceArgsStore.argsForUrl('https://m.example.com/book'), {
        'token': 'abc',
      });
    });
  });
}
