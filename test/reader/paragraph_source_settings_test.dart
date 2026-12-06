import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/read_page.dart';

void main() {
  testWidgets(
    'settings opening preserves unknown; explicit source and default values are user actions',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final provider = ReadConfigProvider();
      addTearDown(provider.dispose);
      ReadConfig? preview, saved;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            home: Scaffold(
              body: readerSettingsPanelForTest(
                config: const ReadConfig(),
                onPreview: (c) => preview = c,
                onSaved: (c) => saved = c,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('排版'));
      await tester.pumpAndSettle();
      expect(preview, isNull);
      final source = find.byKey(const ValueKey('paragraph-source-spacing'));
      await tester.ensureVisible(source);
      await tester.tap(source);
      await tester.pumpAndSettle();
      await tester.tap(find.text('使用原书段落样式').last);
      await tester.pumpAndSettle();
      expect(preview!.lineHeightSource, ParagraphStyleSource.automatic);
      expect(preview!.paragraphSpacingSource, ParagraphStyleSource.automatic);
      expect(preview!.indentSource, ParagraphStyleSource.legacyUnknown);
      final slider = find.byWidgetPredicate(
        (w) => w is Slider && w.min == 1 && w.max == 3,
      );
      await tester.ensureVisible(slider);
      await tester.pumpAndSettle();
      final bounds = tester.getRect(slider);
      // Drag the line-height slider; paragraph spacing keeps its source choice.
      await tester.dragFrom(
        Offset(bounds.left + 24 + (bounds.width - 48) * .4, bounds.center.dy),
        const Offset(24, 0),
      );
      await tester.pumpAndSettle();
      expect(preview!.lineHeightSource, ParagraphStyleSource.user);
      expect(preview!.paragraphSpacingSource, ParagraphStyleSource.automatic);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(saved!.lineHeightSource, ParagraphStyleSource.user);
      expect(saved!.paragraphSpacingSource, ParagraphStyleSource.automatic);
      expect(saved!.indentSource, ParagraphStyleSource.legacyUnknown);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'opening then closing never upgrades old settings, including narrow dark display',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final provider = ReadConfigProvider();
      addTearDown(provider.dispose);
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      ReadConfig? saved;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(
              body: readerSettingsPanelForTest(
                config: const ReadConfig(showNightModeColors: true),
                onPreview: (_) {},
                onSaved: (c) => saved = c,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('排版'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(saved!.lineHeightSource, ParagraphStyleSource.legacyUnknown);
      expect(saved!.paragraphSpacingSource, ParagraphStyleSource.legacyUnknown);
      expect(saved!.indentSource, ParagraphStyleSource.legacyUnknown);
    },
  );
}
