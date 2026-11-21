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

    test('declared defaults preserve empty text and choice values', () {
      final text = SourceLoginUiItem.fromMap({
        'name': '密码',
        'type': 'password',
        'default': ' a ',
      });
      expect(text.initialValue({}), ' a ');
      expect(text.initialValue({'密码': ''}), '');
      expect(text.initialValue({'密码': ' b '}), ' b ');
      final choice = SourceLoginUiItem.fromMap({
        'name': '线路',
        'type': 'select',
        'chars': [null, '甲', '甲', '乙'],
      });
      expect(choice.chars, ['甲', '乙']);
      expect(choice.initialValue({}), '甲');
      expect(choice.initialValue({'线路': '旧值'}), '旧值');
      expect(
        SourceLoginUiItem.fromMap({
          'name': '无选项',
          'type': 'toggle',
        }).initialValue({}),
        '',
      );
    });
  });
}
