// Development-only entry. Production widgets run with the existing dual storage
// redirect in liquid_integration/native_main.dart; never ship this entrypoint.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/main.dart' as production;
import 'package:legado_windows/model/local_book/local_book_import_service.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/theme/app_background_config.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import '../optical_business/native_main.dart' as business;

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = Directory.current.absolute.path;
  if (!File('$root/.liquid-integration-sandbox').existsSync()) {
    throw StateError('Use tool/moon_hidden_sea/run_development.ps1.');
  }
  final sample = File('$root/fixtures/山海试读-验收样本.epub');
  if (!sample.existsSync()) {
    throw StateError('Generate the small sandbox reading fixture first.');
  }
  PathUtils.init(projectRoot: root);
  Directory('$root/data').createSync(recursive: true);
  final db = AppDatabase.forTesting(
    NativeDatabase(File('$root/data/legado.db')),
  );
  try {
    final book = await LocalBookImportService(db).addBookFromFile(sample);
    if (book == null || await BookDao(db).getBookByUrl(book.bookUrl) == null) {
      throw StateError('The sandbox EPUB was not registered in its database.');
    }
  } finally {
    await db.close();
  }
  await business.main(args);
  if (args.contains('--desktop-check')) {
    // Bound the exclusive test window's lifetime without a host process kill.
    Timer(const Duration(seconds: 40), () async {
      await windowManager.close();
    });
  }
  if (args.contains('--verify-moon-save') ||
      args.contains('--verify-moon-restore') ||
      args.contains('--verify-moon-window')) {
    await _verify(
      root,
      restore: args.contains('--verify-moon-restore'),
      windowChecks: args.contains('--verify-moon-window'),
    );
  }
}

Future<void> _verify(
  String root, {
  required bool restore,
  bool windowChecks = false,
}) async {
  final output = Directory('$root/evidence/moon')..createSync(recursive: true);
  final mode = windowChecks
      ? 'window'
      : restore
      ? 'restore'
      : 'save';
  final watch = Stopwatch()..start();
  final checks = <String>[];
  final timeline = <Map<String, Object>>[];
  // Small release-mode sample during this existing bounded window check. This
  // is diagnostic evidence, not a benchmark or proof of desktop input quality.
  final frames = <FrameTiming>[];
  void collectFrames(List<FrameTiming> values) => frames.addAll(values);
  if (windowChecks) {
    WidgetsBinding.instance.addTimingsCallback(collectFrames);
  }
  IconButton captionButton(String label) {
    IconButton? result;
    void locate(Element element) {
      final widget = element.widget;
      if (widget is IconButton && widget.tooltip == label) result = widget;
      element.visitChildren(locate);
    }

    WidgetsBinding.instance.rootElement!.visitChildren(locate);
    return result ?? (throw StateError('Missing caption button: $label'));
  }

  Future<void> waitFor(Future<bool> Function() condition, String label) async {
    for (var i = 0; i < 30; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (await condition()) {
        checks.add(label);
        timeline.add({'check': label, 'at': DateTime.now().toIso8601String()});
        // Let the bounded external geometry probe observe stable native states.
        if (windowChecks) {
          await Future<void>.delayed(const Duration(milliseconds: 350));
        }
        return;
      }
    }
    throw StateError('Native window condition failed: $label');
  }

  try {
    Element? mainPage;
    void locate(Element element) {
      if (element.widget is production.MainPage) {
        mainPage = element;
      } else {
        element.visitChildren(locate);
      }
    }

    while (mainPage == null && watch.elapsed.inSeconds < 20) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      WidgetsBinding.instance.rootElement?.visitChildren(locate);
    }
    if (mainPage == null) {
      throw StateError('Production MainPage did not mount.');
    }
    await Future<void>.delayed(const Duration(seconds: 2));
    final provider = mainPage!.read<ReadConfigProvider>();
    List<Object?> reader() {
      final c = provider.globalConfig;
      return [
        c.fontSize,
        c.lineHeight,
        c.paragraphSpacing,
        c.letterSpacing,
        c.fontFamily,
        c.textColor.toARGB32(),
        c.backgroundColor.toARGB32(),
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

    final readerBefore = jsonEncode(reader());
    if (!restore) {
      await provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
      await provider.setAppBackground(
        provider.appBackground.copyWith(
          fit: AppBackgroundFit.contain,
          dim: .25,
          userImagePath: null,
        ),
      );
      await File(
        '${output.path}/reader-before.json',
      ).writeAsString(readerBefore);
    }
    if (provider.appVisualProfile != AppVisualProfile.moonHiddenSea ||
        provider.appBackground.fit != AppBackgroundFit.contain ||
        provider.appBackground.dim != .25 ||
        provider.appBackground.userImagePath != null ||
        jsonEncode(reader()) != readerBefore ||
        (restore &&
            (ReadConfigProvider.preloadedProfile !=
                    AppVisualProfile.moonHiddenSea ||
                await File(
                      '${output.path}/reader-before.json',
                    ).readAsString() !=
                    readerBefore))) {
      throw StateError(
        'Theme/background restore or independent reader settings failed.',
      );
    }
    if (windowChecks) {
      captionButton('最小化').onPressed!();
      await waitFor(windowManager.isMinimized, 'minimize');
      await windowManager.restore();
      await waitFor(() async => !await windowManager.isMinimized(), 'restore');
      captionButton('最大化').onPressed!();
      await waitFor(windowManager.isMaximized, 'maximize');
      captionButton('还原窗口').onPressed!();
      await waitFor(
        () async => !await windowManager.isMaximized(),
        'unmaximize',
      );
      await windowManager.setFullScreen(true);
      await waitFor(
        () async => !captionButton('关闭窗口').focusNode!.canRequestFocus,
        'fullscreen-hides-caption-focus',
      );
      await windowManager.setFullScreen(false);
      await waitFor(
        () async => captionButton('关闭窗口').focusNode!.canRequestFocus,
        'leave-fullscreen-restores-caption-focus',
      );
      await windowManager.maximize();
      await waitFor(windowManager.isMaximized, 'maximize-before-fullscreen');
      await windowManager.setFullScreen(true);
      await waitFor(windowManager.isFullScreen, 'maximized-fullscreen');
      await windowManager.setFullScreen(false);
      await waitFor(
        () async =>
            !await windowManager.isFullScreen() &&
            await windowManager.isMaximized(),
        'leave-fullscreen-restores-maximized',
      );
      await windowManager.unmaximize();
      await waitFor(
        () async => !await windowManager.isMaximized(),
        'restore-ordinary',
      );
      final appearanceBefore = provider.isAppDarkMode;
      await provider.setAppDarkMode(!appearanceBefore);
      await waitFor(
        () async => captionButton('关闭窗口').focusNode!.canRequestFocus,
        'moon-other-appearance',
      );
      await provider.setAppDarkMode(appearanceBefore);
      await provider.setAppVisualProfile(AppVisualProfile.quietLibrary);
      await waitFor(
        () async => !captionButton('关闭窗口').focusNode!.canRequestFocus,
        'old-profile',
      );
      await provider.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
      await waitFor(
        () async => captionButton('关闭窗口').focusNode!.canRequestFocus,
        'moon-profile-restored',
      );
    }
    await File('${output.path}/$mode.json').writeAsString(
      jsonEncode({
        'passed': true,
        'profile': provider.appVisualProfile.name,
        'background': provider.appBackground.toJson(),
        'seconds': watch.elapsedMilliseconds / 1000,
        'readerUnchanged': true,
        'currentRss': ProcessInfo.currentRss,
        'desktopInputVerified': false,
        if (windowChecks) 'nativeWindowChecks': checks,
        if (windowChecks) 'nativeWindowTimeline': timeline,
        if (windowChecks)
          'frameSample': {
            'scope':
                'startup and native window state transitions; not a benchmark',
            'count': frames.length,
            'buildMicros': frames
                .map((f) => f.buildDuration.inMicroseconds)
                .toList(),
            'rasterMicros': frames
                .map((f) => f.rasterDuration.inMicroseconds)
                .toList(),
          },
      }),
    );
  } catch (error, stack) {
    await File(
      '${output.path}/$mode-error.txt',
    ).writeAsString('$error\n$stack');
  } finally {
    if (windowChecks) {
      WidgetsBinding.instance.removeTimingsCallback(collectFrames);
    }
    if (windowChecks) {
      // Exercise the actual caption callback and its existing close guard.
      try {
        captionButton('关闭窗口').onPressed!();
      } catch (_) {
        await windowManager.close();
      }
    } else {
      await windowManager.close();
    }
  }
}
