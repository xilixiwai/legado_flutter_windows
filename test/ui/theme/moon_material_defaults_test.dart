import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';

Color textInk(WidgetTester tester, Finder text) => tester
    .widget<RichText>(
      find.descendant(of: text, matching: find.byType(RichText)),
    )
    .text
    .style!
    .color!;

void main() {
  for (final bright in [false, true]) {
    final scene = bright ? 'bright' : 'scene';
    Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
      MaterialApp(
        theme: bright
            ? AppTheme.light(profile: AppVisualProfile.moonHiddenSea)
            : AppTheme.dark(profile: AppVisualProfile.moonHiddenSea),
        builder: (_, child) =>
            MoonSceneScope(needsTextBacking: bright, child: child!),
        home: Scaffold(body: child),
      ),
    );

    testWidgets('$scene defaults cover every Material surface role', (
      tester,
    ) async {
      late ThemeData theme;
      await pump(
        tester,
        Builder(
          builder: (context) {
            theme = Theme.of(context);
            return const Text('page');
          },
        ),
      );
      for (final color in [
        theme.colorScheme.surface,
        theme.colorScheme.surfaceDim,
        theme.colorScheme.surfaceBright,
        theme.colorScheme.surfaceContainerLowest,
        theme.colorScheme.surfaceContainerLow,
        theme.colorScheme.surfaceContainer,
        theme.colorScheme.surfaceContainerHigh,
        theme.colorScheme.surfaceContainerHighest,
        theme.colorScheme.primaryContainer,
        theme.colorScheme.secondaryContainer,
        theme.colorScheme.tertiaryContainer,
        theme.cardColor,
        theme.cardTheme.color!,
        theme.canvasColor,
        theme.inputDecorationTheme.fillColor!,
        theme.dialogTheme.backgroundColor!,
        theme.bottomSheetTheme.backgroundColor!,
        theme.popupMenuTheme.color!,
        theme.menuTheme.style!.backgroundColor!.resolve({})!,
        theme.dropdownMenuTheme.menuStyle!.backgroundColor!.resolve({})!,
      ]) {
        expect(color.a, inExclusiveRange(0, 1));
      }
      expect(
        textInk(tester, find.text('page')),
        bright ? const Color(0xFF19365D) : Colors.white,
      );
      expect(
        theme.popupMenuTheme.labelTextStyle!.resolve({})!.color,
        Colors.white,
      );
      expect(
        theme.menuButtonTheme.style!.foregroundColor!.resolve({}),
        Colors.white,
      );
      expect(theme.colorScheme.surfaceTint, Colors.transparent);
    });

    for (final form in [false, true]) {
      testWidgets(
        '$scene ${form ? 'form' : 'button'} separates closed and menu ink',
        (tester) async {
          var value = 1;
          await pump(
            tester,
            StatefulBuilder(
              builder: (context, setState) {
                final items = [
                  AppDropdownMenuItem(value: 1, child: const Text('first')),
                  AppDropdownMenuItem(value: 2, child: const Text('second')),
                ];
                void change(int? next) => setState(() => value = next!);
                return SizedBox(
                  width: 240,
                  child: form
                      ? DropdownButtonFormField<int>(
                          initialValue: value,
                          items: items,
                          onChanged: change,
                        )
                      : DropdownButton<int>(
                          value: value,
                          items: items,
                          onChanged: change,
                        ),
                );
              },
            ),
          );
          final context = tester.element(find.byType(DropdownButton<int>));
          final closedInk = MoonThemeTokens.of(context).searchInk(context);
          expect(textInk(tester, find.text('first')), closedInk);
          await tester.tap(find.byType(DropdownButton<int>));
          await tester.pumpAndSettle();
          expect(textInk(tester, find.text('second').last), Colors.white);
          final backdrop = Color.alphaBlend(
            MoonReaderSettingsColors.menuSurface,
            bright ? Colors.white : const Color(0xFF142641),
          );
          expect(
            1.05 / (backdrop.computeLuminance() + .05),
            greaterThanOrEqualTo(4.5),
          );
          await tester.tap(find.text('second').last);
          await tester.pumpAndSettle();
          expect(value, 2);
          expect(textInk(tester, find.text('second')), closedInk);
          await tester.tap(find.byType(DropdownButton<int>));
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(value, 2);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('$scene popup content and bare dialog inherit correct roles', (
      tester,
    ) async {
      await pump(
        tester,
        Builder(
          builder: (context) => Column(
            children: [
              PopupMenuButton<int>(
                tooltip: 'menu',
                itemBuilder: (_) => appPopupMenuEntries([
                  const PopupMenuItem(value: 1, child: Text('option')),
                  const PopupMenuItem(
                    value: 2,
                    child: ListTile(
                      leading: Icon(Icons.info),
                      title: Text('tile option'),
                    ),
                  ),
                  const CheckedPopupMenuItem(
                    value: 3,
                    checked: true,
                    child: Text('checked option'),
                  ),
                ]),
              ),
              TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const AlertDialog(
                    title: Text('dialog'),
                    content: TextField(
                      decoration: InputDecoration(labelText: 'password'),
                    ),
                  ),
                ),
                child: const Text('open dialog'),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.byTooltip('menu'));
      await tester.pumpAndSettle();
      expect(textInk(tester, find.text('option')), Colors.white);
      expect(textInk(tester, find.text('tile option')), Colors.white);
      expect(textInk(tester, find.text('checked option')), Colors.white);
      for (final icon in [Icons.info, Icons.done]) {
        expect(
          IconTheme.of(tester.element(find.byIcon(icon))).color,
          Colors.white,
        );
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.text('open dialog'));
      await tester.pumpAndSettle();
      final dialogContext = tester.element(find.byType(AlertDialog));
      expect(
        Theme.of(dialogContext).dialogTheme.backgroundColor!.a,
        lessThan(1),
      );
      expect(
        textInk(tester, find.text('dialog')),
        bright ? const Color(0xFF19365D) : Colors.white,
      );
      await tester.enterText(find.byType(TextField), 'unchanged');
      expect(find.text('unchanged'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('profile and scene changes preserve the existing page state', (
    tester,
  ) async {
    Future<void> pump(AppVisualProfile profile, bool bright) =>
        tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(profile: profile),
            builder: (_, child) =>
                MoonSceneScope(needsTextBacking: bright, child: child!),
            home: const Scaffold(body: TextField()),
          ),
        );
    await pump(AppVisualProfile.quietLibrary, false);
    await tester.enterText(find.byType(TextField), 'retain input');
    await pump(AppVisualProfile.moonHiddenSea, true);
    await tester.pumpAndSettle();
    expect(find.text('retain input'), findsOneWidget);
    await pump(AppVisualProfile.moonHiddenSea, false);
    await pump(AppVisualProfile.quietLibrary, false);
    await tester.pumpAndSettle();
    expect(find.text('retain input'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
