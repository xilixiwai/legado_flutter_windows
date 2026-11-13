// Production app entry with explicit, development-only storage isolation.
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:path_provider_windows/path_provider_windows.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_windows/shared_preferences_windows.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/main.dart' as production;
import 'package:legado_windows/model/local_book/local_book_import_service.dart';
import 'package:legado_windows/utils/path_utils.dart';

class _Paths extends PathProviderWindows {
  final String root;
  _Paths(this.root);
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
  if (!File('$root/.epub-development-sandbox').existsSync()) {
    throw StateError('Use tool/epub_open/run_development.ps1');
  }
  for (final name in ['preferences', 'documents', 'temp', 'cache', 'data']) {
    Directory('$root/$name').createSync(recursive: true);
  }
  final paths = _Paths(root);
  PathProviderPlatform.instance = paths;
  SharedPreferencesStorePlatform.instance = SharedPreferencesWindows()
    ..pathProvider = paths;
  PathUtils.init(projectRoot: root);
  if (args.isNotEmpty) {
    // Registers a read-only source path; no book copying or pre-parsing.
    final db = AppDatabase.forTesting(
      NativeDatabase(File('$root/data/legado.db')),
    );
    try {
      await LocalBookImportService(db).addBookFromFile(File(args.single));
    } finally {
      await db.close();
    }
  }
  production.main();
}
