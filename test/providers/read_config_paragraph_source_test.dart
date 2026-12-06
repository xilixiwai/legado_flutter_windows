import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const auto = ParagraphStyleSource.automatic;
  const user = ParagraphStyleSource.user;
  const unknown = ParagraphStyleSource.legacyUnknown;
  List<ParagraphStyleSource> sources(ReadConfig c) => [
    c.indentSource,
    c.lineHeightSource,
    c.paragraphSpacingSource,
  ];
  Future<ReadConfigProvider> load() async {
    final p = ReadConfigProvider();
    addTearDown(p.dispose);
    await p.load();
    return p;
  }

  for (final old in [
    <String, Object>{},
    <String, Object>{
      'config_enable_indent': true,
      'config_line_height': 1.8,
      'config_paragraph_spacing': .5,
    },
    <String, Object>{
      'config_line_height': 2.2,
      'config_indent_source': 'unrecognized',
    },
  ]) {
    test('legacy provenance remains unknown without inference: $old', () async {
      SharedPreferences.setMockInitialValues(old);
      final p = await load();
      final prefs = await SharedPreferences.getInstance();
      expect(sources(p.globalConfig), [unknown, unknown, unknown]);
      expect(
        {for (final key in prefs.getKeys()) key: prefs.get(key)},
        {...old, 'app_visual_profile': 'moonHiddenSea'},
        reason:
            'Load only canonicalizes the theme; legacy values stay unchanged',
      );
      await p.toggleNightMode();
      await p.setNightMode(false);
      await p.updateGlobalConfig(p.globalConfig.copyWith(fontSize: 23));
      expect(sources((await load()).globalConfig), [unknown, unknown, unknown]);
    });
  }
  test(
    'explicit defaults retain user source and each field persists independently',
    () async {
      SharedPreferences.setMockInitialValues({});
      final p = await load();
      final defaults = const ReadConfig();
      await p.updateGlobalConfig(
        defaults.copyWith(
          indentSource: user,
          lineHeightSource: auto,
          paragraphSpacingSource: unknown,
        ),
      );
      await p.toggleNightMode();
      final c = (await load()).globalConfig;
      expect(sources(c), [user, auto, unknown]);
      expect(c.enableIndent, defaults.enableIndent);
      expect(c.lineHeight, defaults.lineHeight);
      expect(c.paragraphSpacing, defaults.paragraphSpacing);
    },
  );
  test(
    'book and global scopes, unrelated changes and night mode preserve sources',
    () async {
      SharedPreferences.setMockInitialValues({});
      final p = await load();
      await p.updateGlobalConfig(
        const ReadConfig(
          indentSource: auto,
          lineHeightSource: auto,
          paragraphSpacingSource: auto,
        ),
      );
      await p.updateBookConfig(
        'book:a',
        const ReadConfig(
          indentSource: user,
          lineHeightSource: unknown,
          paragraphSpacingSource: auto,
        ),
      );
      await p.toggleUseGlobalConfig();
      await p.toggleNightMode();
      final book = await p.getBookConfig('book:a');
      await p.updateBookConfig(
        'book:a',
        book.copyWith(pagePaddingHorizontal: 42),
      );
      final q = await load();
      expect(sources(q.globalConfig), [auto, auto, auto]);
      expect(sources(await q.getBookConfig('book:a')), [user, unknown, auto]);
      expect(sources(await q.getBookConfig('book:b')), [
        unknown,
        unknown,
        unknown,
      ]);
    },
  );
  test(
    'old book keys do not imply intent; presets explicitly set all and only three sources',
    () async {
      final prefix = 'book_cfg_${'book:a'.hashCode.toRadixString(36)}_';
      SharedPreferences.setMockInitialValues({
        '${prefix}lineHeight': 1.8,
        '${prefix}paraSpacing': .5,
        '${prefix}indent': true,
      });
      final p = await load();
      final old = await p.getBookConfig('book:a');
      expect(sources(old), [unknown, unknown, unknown]);
      for (final preset in ReadThemePreset.presets) {
        await p.applyGlobalThemePreset(preset);
        expect(sources((await load()).globalConfig), [user, user, user]);
        final themed = preset.applyTo(old);
        await p.updateBookConfig('book:a', themed);
        expect(sources(await p.getBookConfig('book:a')), [user, user, user]);
        expect(themed.lineHeight, preset.lineHeight);
        expect(themed.paragraphSpacing, preset.paragraphSpacing);
        expect(themed.enableIndent, isTrue);
      }
    },
  );
}
