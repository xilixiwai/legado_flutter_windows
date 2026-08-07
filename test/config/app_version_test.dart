import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/config/app_version.dart';

void main() {
  test('界面版本与 pubspec 打包版本保持一致', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();

    expect(pubspec, contains('version: ${AppVersion.fullVersion}'));
    expect(AppVersion.releaseChannel, isNotEmpty);
    expect(AppVersion.releaseChannel, 'Stable');
    expect(AppVersion.displayVersion, '${AppVersion.fullVersion} (Stable)');
  });
}
