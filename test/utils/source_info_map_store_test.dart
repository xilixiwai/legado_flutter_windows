import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/source_info_map_store.dart';

void main() {
  tearDown(() {
    SourceInfoMapStore.replaceAll({});
  });

  group('SourceInfoMapStore', () {
    test('parses JSON and Map values', () {
      expect(SourceInfoMapStore.parseInfoMap('{"token":"abc","page":2}'), {
        'token': 'abc',
        'page': '2',
      });

      expect(SourceInfoMapStore.parseInfoMap({'token': 'abc', 'empty': ''}), {
        'token': 'abc',
        'empty': '',
      });
    });

    test('returns infoMap by source url and matching host', () {
      SourceInfoMapStore.saveInMemory('https://example.com', {
        'token': 'abc',
      }, persist: false);

      expect(SourceInfoMapStore.infoMapForSourceUrl('https://example.com'), {
        'token': 'abc',
      });
      expect(SourceInfoMapStore.infoMapForUrl('https://m.example.com/book'), {
        'token': 'abc',
      });
    });
  });
}
