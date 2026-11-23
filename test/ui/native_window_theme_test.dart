import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/book_source_provider.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/search_provider.dart';
import 'package:legado_windows/providers/subscription_provider.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:provider/provider.dart';
import '../../tool/optical_business/fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('legado/window_theme');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late BusinessFixture f;
  late List<MethodCall> calls;
  setUp(() async {
    calls = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    f = BusinessFixture();
    await f.initialize(AppVisualProfile.optical, false);
    await f.sources.loadSources();
    await f.subscriptions.loadSources();
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    await f.dispose();
    ReadConfigProvider.clearAppearancePreload();
  });
  Widget app() => MultiProvider(
    providers: [
      Provider<AppDatabase>.value(value: f.db),
      ChangeNotifierProvider<PrivacyModeProvider>.value(value: f.privacy),
      ChangeNotifierProvider<ReadConfigProvider>.value(value: f.config),
      ChangeNotifierProvider<BookSourceProvider>.value(value: f.sources),
      ChangeNotifierProvider<BookshelfProvider>.value(value: f.shelf),
      ChangeNotifierProvider<SearchProvider>.value(value: f.search),
      ChangeNotifierProvider<SubscriptionProvider>.value(
        value: f.subscriptions,
      ),
    ],
    child: const LegadoApp(),
  );

  testWidgets(
    'actual app sends native colors for startup, profile and app darkness without frame spam',
    (tester) async {
      Future<void> settle() async {
        for (var i = 0; i < 8; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await tester.pumpWidget(app());
      await settle();
      expect(calls, hasLength(1));
      expect(calls.single.method, 'setTheme');
      expect(calls.single.arguments['dark'], false);
      final initial = calls.single.arguments['caption'];
      await f.config.setAppDarkMode(true);
      await settle();
      expect(calls, hasLength(2));
      expect(calls.last.arguments['dark'], true);
      expect(calls.last.arguments['caption'], isNot(initial));
      await f.config.setAppVisualProfile(AppVisualProfile.quietLibrary);
      await settle();
      expect(calls, hasLength(3));
      final quiet = AppTheme.dark(profile: AppVisualProfile.quietLibrary);
      expect(
        calls.last.arguments['caption'],
        quiet.scaffoldBackgroundColor.toARGB32() & 0xffffff,
      );
      await tester.pumpWidget(app());
      await settle();
      expect(calls, hasLength(3));
      await f.config.setNightMode(!f.config.isNightMode);
      await settle();
      expect(calls, hasLength(3));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
