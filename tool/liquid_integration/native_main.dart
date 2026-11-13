// Development-only wrapper. Calls the production main and real Providers/DAO.
// Both preferences and plugin caches are redirected through the Windows plugin's
// supported path-provider seam. A marker prevents launching in a real workspace.
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/main.dart' as production;
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:path_provider_windows/path_provider_windows.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_windows/shared_preferences_windows.dart';

class _SandboxPaths extends PathProviderWindows {
  _SandboxPaths(this.root);
  final String root;
  @override
  Future<String> getApplicationSupportPath() async => '$root/preferences';
  @override
  Future<String> getApplicationDocumentsPath() async => '$root/documents';
  @override
  Future<String> getTemporaryPath() async => '$root/temp';
  @override
  Future<String> getApplicationCachePath() async => '$root/cache';
}

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = Directory.current.absolute.path;
  if (!File('$root/.liquid-integration-sandbox').existsSync()) {
    throw StateError(
      'Use run_development.ps1: isolated runtime marker missing.',
    );
  }
  for (final path in ['preferences', 'documents', 'temp', 'cache', 'data']) {
    Directory('$root/$path').createSync(recursive: true);
  }
  final paths = _SandboxPaths(root);
  PathProviderPlatform.instance = paths;
  SharedPreferencesStorePlatform.instance = SharedPreferencesWindows()
    ..pathProvider = paths;
  // Real covers are served only on loopback, never downloaded from source sites.
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final name = request.uri.pathSegments.lastOrNull ?? '';
    final file = File('$root/fixtures/$name');
    if (!RegExp(r'^cover-\d+\.(jpg|jpeg)$').hasMatch(name) ||
        !await file.exists()) {
      request.response.statusCode = 404;
    } else {
      request.response.headers.contentType = ContentType('image', 'jpeg');
      await request.response.addStream(file.openRead());
    }
    await request.response.close();
  });
  final manifest =
      jsonDecode(await File('$root/fixtures/manifest.json').readAsString())
          as Map<String, dynamic>;
  final db = AppDatabase.forTesting(
    NativeDatabase(File('$root/data/legado.db')),
  );
  final rows = manifest['books'] as List;
  // Only these explicitly synthetic identities are seeded in this sandbox DB.
  for (var i = 0; i < rows.length; i++) {
    final row = rows[i];
    await BookDao(db).insertOrUpdateEntity(
      Book(
        bookUrl: row['isOnline']
            ? 'https://integration.invalid/book-$i'
            : 'local://integration-$i',
        origin: row['isOnline'] ? 'https://integration.invalid' : 'loc_book',
        name: row['title'],
        author: row['author'],
        coverUrl: 'http://127.0.0.1:${server.port}/${row['cover']}',
        latestChapterTitle: row['status'],
        totalChapterNum: row['totalChapters'],
        type: row['type'],
        order: i,
      ),
    );
  }
  await db.close();
  production.main();
  if (args.contains('--verify-save') || args.contains('--verify-restore')) {
    await _verifyNative(root, restore: args.contains('--verify-restore'));
  }
}

Future<void> _verifyNative(String root, {required bool restore}) async {
  final mode = restore ? 'restore' : 'save';
  final evidence = Directory('$root/evidence')..createSync(recursive: true);
  try {
    Element? main;
    void locate(Element e) {
      if (e.widget is production.MainPage) {
        main = e;
        return;
      }
      e.visitChildren(locate);
    }

    for (var i = 0; i < 100 && main == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      WidgetsBinding.instance.rootElement?.visitChildren(locate);
    }
    if (main == null) throw StateError('Production MainPage did not mount.');
    await Future<void>.delayed(const Duration(seconds: 2));
    final config = main!.read<ReadConfigProvider>();
    List<Object?> reader() {
      final c = config.globalConfig;
      return [
        c.fontSize,
        c.lineHeight,
        c.paragraphSpacing,
        c.letterSpacing,
        c.fontFamily,
        c.backgroundColor.toARGB32(),
        c.textColor.toARGB32(),
        c.pagePaddingHorizontal,
        c.pagePaddingVertical,
        c.enableJustify,
        c.enableIndent,
        c.rememberPosition,
        c.showNightModeColors,
        c.backgroundImagePath,
        c.backgroundImageOpacity,
        c.flipStyle.name,
        c.progressDisplay.name,
        c.enableTextStyles,
        c.fontBold,
        c.fontItalic,
        c.preloadCount,
        c.indentSource.name,
        c.lineHeightSource.name,
        c.paragraphSpacingSource.name,
      ];
    }

    final initialReader = reader();
    final captures = <Map<String, dynamic>>[];
    Future<void> capture(String label) async {
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      WidgetsBinding.instance.scheduleFrame();
      await WidgetsBinding.instance.endOfFrame;
      RenderObject? render = main!.findRenderObject();
      while (render != null && render is! RenderRepaintBoundary) {
        render = render.parent;
      }
      if (render is! RenderRepaintBoundary) {
        throw StateError('No production repaint boundary');
      }
      final dpr = View.of(main!).devicePixelRatio;
      final picture = await render.toImage(pixelRatio: dpr);
      final bytes = (await picture.toByteData(
        format: ui.ImageByteFormat.png,
      ))!.buffer.asUint8List();
      await File('${evidence.path}/$label.png').writeAsBytes(bytes);
      captures.add({
        'label': label,
        'logicalWidth': render.size.width,
        'logicalHeight': render.size.height,
        'dpr': dpr,
        'physicalWidth': picture.width,
        'physicalHeight': picture.height,
      });
      picture.dispose();
    }

    if (restore) {
      final saved = jsonDecode(
        await File('${evidence.path}/save.json').readAsString(),
      );
      if (config.appVisualProfile != AppVisualProfile.optical ||
          !config.isAppDarkMode ||
          reader().toString() != saved['reader'].toString() ||
          ReadConfigProvider.preloadedProfile != AppVisualProfile.optical ||
          ReadConfigProvider.preloadedIsAppDarkMode != true) {
        throw StateError(
          'Native process did not restore the saved appearance/config',
        );
      }
      await capture('optical-dark-restarted');
    } else {
      await capture('optical-light-native');
      await config.setAppVisualProfile(AppVisualProfile.quietLibrary);
      await capture('quiet-light-native');
      await config.setAppDarkMode(true);
      await capture('quiet-dark-native');
      await config.setAppVisualProfile(AppVisualProfile.optical);
      await capture('optical-dark-native');
      if (reader().toString() != initialReader.toString()) {
        throw StateError(
          'Reader configuration changed during appearance switching',
        );
      }
    }
    await File('${evidence.path}/$mode.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'passed': true,
        'renderer':
            'Flutter Windows Release, production main + Providers + DAO',
        'profile': config.appVisualProfile.name,
        'dark': config.isAppDarkMode,
        'reader': reader(),
        'captures': captures,
        'desktopInputVerified': false,
      }),
    );
  } catch (error, stack) {
    await File(
      '${evidence.path}/$mode-error.txt',
    ).writeAsString('$error\n$stack');
  } finally {
    // Same close guard as the title-bar close, including persistence waits.
    await windowManager.close();
  }
}
