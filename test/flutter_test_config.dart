import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:legado_windows/analyzer/js_runtime.dart';

const _quickJsDllName = 'quickjs_c_bridge.dll';
const _sqlite3DllName = 'sqlite3.dll';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  JsRuntime.configureForTesting(enableFetchPolyfill: false);
  if (Platform.isWindows) {
    final dll = await _findQuickJsDll();
    if (dll == null) {
      throw StateError(
        'Unable to locate $_quickJsDllName from the flutter_js package. '
        'Run flutter pub get before running tests.',
      );
    }
    DynamicLibrary.open(dll.path);

    final sqliteDll = await _findSqlite3Dll();
    if (sqliteDll == null) {
      throw StateError(
        'Unable to locate $_sqlite3DllName from the Windows runner. '
        'Run flutter pub get or restore windows/runner/$_sqlite3DllName.',
      );
    }
    DynamicLibrary.open(sqliteDll.path);
  }
  await testMain();
}

Future<File?> _findQuickJsDll() async {
  final packageConfig = File('.dart_tool/package_config.json');
  if (await packageConfig.exists()) {
    final decoded = jsonDecode(await packageConfig.readAsString()) as Map;
    final packages = decoded['packages'];
    if (packages is List) {
      for (final package in packages.whereType<Map>()) {
        if (package['name']?.toString() != 'flutter_js') continue;
        final rootUri = package['rootUri']?.toString();
        if (rootUri == null || rootUri.isEmpty) continue;
        final root = packageConfig.absolute.uri.resolve(rootUri);
        final resolved = root.path.endsWith('/')
            ? root
            : root.replace(path: '${root.path}/');
        final candidate = File.fromUri(
          resolved.resolve('windows/shared/$_quickJsDllName'),
        );
        if (await candidate.exists()) return candidate;
      }
    }
  }

  final buildCandidate = File(
    'build/windows/x64/runner/Debug/$_quickJsDllName',
  );
  return await buildCandidate.exists() ? buildCandidate : null;
}

Future<File?> _findSqlite3Dll() async {
  final candidates = [
    File('windows/runner/$_sqlite3DllName'),
    File('build/windows/x64/runner/Debug/$_sqlite3DllName'),
  ];
  for (final candidate in candidates) {
    if (await candidate.exists()) return candidate;
  }
  return null;
}
