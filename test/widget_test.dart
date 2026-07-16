import 'package:flutter_test/flutter_test.dart';

import 'package:legado_windows/main.dart';

void main() {
  test('main widgets can be constructed', () {
    expect(const LegadoApp(), isA<LegadoApp>());
    expect(const MainPage(), isA<MainPage>());
  });
}
