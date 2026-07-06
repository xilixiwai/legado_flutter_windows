import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/source_login_ui.dart';

void main() {
  group('SourceLoginUiItem', () {
    test('parses text password and button rows', () {
      final items = SourceLoginUiItem.parseList('''
[
  {"name":"账号","type":"text"},
  {"name":"密码","type":"password"},
  {"name":"登录","type":"button","action":"login()"}
]
''');

      expect(items, hasLength(3));
      expect(items[0].name, '账号');
      expect(items[0].type, SourceLoginUiType.text);
      expect(items[1].type, SourceLoginUiType.password);
      expect(items[2].type, SourceLoginUiType.button);
      expect(items[2].action, 'login()');
    });

    test('ignores invalid loginUi JSON', () {
      expect(SourceLoginUiItem.parseList('not-json'), isEmpty);
      expect(SourceLoginUiItem.parseList(null), isEmpty);
    });
  });
}
