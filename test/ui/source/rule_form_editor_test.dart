import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/source/rule_form_editor.dart';

void main() {
  testWidgets('preserves unlisted fields while editing a form field', (
    tester,
  ) async {
    final value = ValueNotifier(
      jsonEncode({'content': '#old', 'sourceRegex': 'https://example.com'}),
    );
    addTearDown(value.dispose);

    await tester.pumpWidget(_EditorHost(value: value));

    await tester.enterText(find.byType(TextField), '#new');

    final decoded = jsonDecode(value.value) as Map<String, dynamic>;
    expect(decoded['content'], '#new');
    expect(decoded['sourceRegex'], 'https://example.com');
  });

  testWidgets('keeps non-JSON source content editable in JSON mode', (
    tester,
  ) async {
    final value = ValueNotifier('@js:return result.trim();');
    addTearDown(value.dispose);

    await tester.pumpWidget(_EditorHost(value: value));

    final editor = tester.widget<EditableText>(find.byType(EditableText));
    expect(editor.controller.text, '@js:return result.trim();');
  });

  testWidgets('does not erase an incomplete JSON edit', (tester) async {
    final value = ValueNotifier(jsonEncode({'content': '#old'}));
    addTearDown(value.dispose);

    await tester.pumpWidget(_EditorHost(value: value));
    await tester.tap(find.text('JSON'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '{');
    await tester.pump();

    final editor = tester.widget<EditableText>(find.byType(EditableText));
    expect(editor.controller.text, '{');
    expect(value.value, '{');
  });
}

class _EditorHost extends StatelessWidget {
  final ValueNotifier<String> value;

  const _EditorHost({required this.value});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: ValueListenableBuilder<String>(
          valueListenable: value,
          builder: (context, json, _) {
            return RuleFormEditor(
              title: 'Rule',
              jsonString: json,
              fields: const [RuleFieldDef(key: 'content', label: 'Content')],
              onChanged: (next) => value.value = next,
            );
          },
        ),
      ),
    );
  }
}
