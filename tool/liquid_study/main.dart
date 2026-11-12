import 'dart:io';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'study_app.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  // This entry point never calls the production main(), PathUtils, Providers,
  // SharedPreferences, DAO, networking, TTS or background update services.
  final fixtures =
      args
          .where((a) => a.startsWith('--fixtures='))
          .firstOrNull
          ?.substring(11) ??
      'tool/liquid_study/fixtures';
  final items = await loadStudyItems(fixtures);
  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(
    const WindowOptions(
      size: Size(1280, 870),
      minimumSize: Size(660, 680),
      center: true,
      title: 'Liquid · Codex 独立样板 · 非正式版',
      backgroundColor: Color(0xFFDAE9F2),
    ),
    () async {
      await windowManager.show();
      await windowManager.focus();
    },
  );
  final key = GlobalKey<StudyAppState>();
  runApp(StudyApp(key: key, items: items));
  if (args.contains('--capture-all')) {
    await Future<void>.delayed(const Duration(seconds: 2));
    for (final design in StudyDesign.values) {
      for (final dark in [false, true]) {
        key.currentState!.show(variant: design, night: dark);
        await Future<void>.delayed(const Duration(milliseconds: 450));
        await key.currentState!.capture(
          '${design.name}-${dark ? 'dark' : 'light'}-native',
        );
        key.currentState!.show(variant: design, night: dark, selection: true);
        await Future<void>.delayed(const Duration(milliseconds: 250));
        await key.currentState!.capture(
          '${design.name}-${dark ? 'dark' : 'light'}-selected-native',
        );
      }
    }
    key.currentState!.show(variant: StudyDesign.codex, night: false);
    stdout.writeln('LIQUID_STUDY_NATIVE_CAPTURE_COMPLETE');
  }
}
