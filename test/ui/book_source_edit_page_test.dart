import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legado_windows/data/entities/book_source.dart';
import 'package:legado_windows/ui/source/book_source_edit_page.dart';

void main() {
  testWidgets('未知书源类型打开编辑页时安全回退为默认类型', (tester) async {
    const source = BookSource(
      bookSourceUrl: 'https://example.com',
      bookSourceName: '兼容测试书源',
      bookSourceType: 4,
    );

    await tester.pumpWidget(
      const MaterialApp(home: BookSourceEditPage(source: source)),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final typeSelector = tester.widget<DropdownButtonFormField<int>>(
      find.byType(DropdownButtonFormField<int>),
    );
    expect(typeSelector.initialValue, 0);
    expect(find.text('默认'), findsOneWidget);
  });
}
