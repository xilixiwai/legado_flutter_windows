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

  testWidgets('leaves a missing rule field blank', (tester) async {
    final value = ValueNotifier(jsonEncode(<String, String>{}));
    addTearDown(value.dispose);

    await tester.pumpWidget(
      _EditorHost(
        value: value,
        fields: const [RuleFieldDef(key: 'lastChapter', label: 'Last chapter')],
      ),
    );

    final editor = tester.widget<EditableText>(find.byType(EditableText));
    expect(editor.controller.text, isEmpty);
    expect(find.text(r'$.lastChapter'), findsNothing);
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

  testWidgets('edits search author and kind without dropping either value', (
    tester,
  ) async {
    final value = ValueNotifier(
      jsonEncode({'author': '#old-author', 'kind': '#old-kind'}),
    );
    addTearDown(value.dispose);

    await tester.pumpWidget(
      _EditorHost(value: value, fields: searchRuleFields),
    );

    await tester.enterText(find.byType(TextField).at(2), '#new-author');
    await tester.enterText(find.byType(TextField).at(6), '#new-kind');

    final decoded = jsonDecode(value.value) as Map<String, dynamic>;
    expect(decoded['author'], '#new-author');
    expect(decoded['kind'], '#new-kind');
  });

  testWidgets('edits BookInfo init while retaining its other rule fields', (
    tester,
  ) async {
    final value = ValueNotifier(
      jsonEncode({'init': '.old-detail', 'name': 'h1@text'}),
    );
    addTearDown(value.dispose);

    await tester.pumpWidget(
      _EditorHost(value: value, fields: bookInfoRuleFields),
    );

    await tester.enterText(find.byType(TextField).at(0), '.detail');

    final decoded = jsonDecode(value.value) as Map<String, dynamic>;
    expect(decoded['init'], '.detail');
    expect(decoded['name'], 'h1@text');
  });

  testWidgets('keeps a focused field editable when the host rebuilds', (
    tester,
  ) async {
    final value = ValueNotifier(jsonEncode({'lastChapter': r'$.lastChapter'}));
    addTearDown(value.dispose);

    await tester.pumpWidget(
      _EditorHost(
        value: value,
        fields: const [RuleFieldDef(key: 'lastChapter', label: 'Last chapter')],
      ),
    );

    await tester.tap(find.byType(TextField));
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: r'$.lastChapterx',
        selection: TextSelection.collapsed(offset: 14),
      ),
    );
    await tester.pump();

    final editor = tester.widget<EditableText>(find.byType(EditableText));
    expect(editor.controller.text, r'$.lastChapterx');
    expect(value.value, jsonEncode({'lastChapter': r'$.lastChapterx'}));
  });

  test('exposes every modeled rule field in its matching editor', () {
    expect(
      _fieldKeys(searchRuleFields),
      containsAll(<String>[
        'bookList',
        'name',
        'author',
        'bookUrl',
        'coverUrl',
        'intro',
        'kind',
        'wordCount',
        'lastChapter',
        'tocUrl',
        'tag',
        'bookSourceUrl',
      ]),
    );
    expect(
      _fieldKeys(exploreRuleFields),
      containsAll(<String>[
        'bookList',
        'name',
        'author',
        'bookUrl',
        'coverUrl',
        'intro',
        'kind',
        'wordCount',
        'lastChapter',
        'tag',
      ]),
    );
    expect(
      _fieldKeys(bookInfoRuleFields),
      containsAll(<String>[
        'init',
        'canReName',
        'downloadUrls',
        'tag',
        'canUpdate',
      ]),
    );
    expect(
      _fieldKeys(tocRuleFields),
      containsAll(<String>[
        'preUpdateJs',
        'formatJs',
        'isVolume',
        'isVip',
        'isPay',
        'tag',
      ]),
    );
    expect(
      _fieldKeys(contentRuleFields),
      containsAll(<String>[
        'image',
        'imageStyle',
        'imageDecode',
        'payAction',
        'sourceRegex',
        'webJs',
      ]),
    );
  });
}

Set<String> _fieldKeys(List<RuleFieldDef> fields) =>
    fields.map((field) => field.key).toSet();

class _EditorHost extends StatelessWidget {
  final ValueNotifier<String> value;
  final List<RuleFieldDef> fields;

  const _EditorHost({
    required this.value,
    this.fields = const [RuleFieldDef(key: 'content', label: 'Content')],
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ValueListenableBuilder<String>(
            valueListenable: value,
            builder: (context, json, _) {
              return RuleFormEditor(
                title: 'Rule',
                jsonString: json,
                fields: fields,
                onChanged: (next) => value.value = next,
              );
            },
          ),
        ),
      ),
    );
  }
}
