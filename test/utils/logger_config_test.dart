import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LogConfig.isDebugMode = false;
    DebugFlags.resetDefaults();
  });

  test('DebugFlags defaults keep high-noise switches disabled', () {
    expect(DebugFlags.valueOf(DebugFlags.searchKey), isTrue);
    expect(DebugFlags.valueOf(DebugFlags.readerKey), isTrue);
    expect(DebugFlags.valueOf(DebugFlags.webHtmlKey), isFalse);
    expect(DebugFlags.valueOf(DebugFlags.contentHtmlKey), isFalse);
    expect(DebugFlags.valueOf(DebugFlags.loginKey), isFalse);
    expect(DebugFlags.valueOf(DebugFlags.pageFlipKey), isFalse);
  });

  test('LogConfig persists detailed debug switches', () async {
    await LogConfig.setDebugMode(true);
    await LogConfig.setDebugFlag(DebugFlags.webHtmlKey, true);
    await LogConfig.setDebugFlag(DebugFlags.loginKey, true);

    DebugFlags.resetDefaults();
    LogConfig.isDebugMode = false;

    await LogConfig.init();

    expect(LogConfig.isDebugMode, isTrue);
    expect(LogConfig.isDebugEnabled(DebugFlags.webHtmlKey), isTrue);
    expect(LogConfig.isDebugEnabled(DebugFlags.loginKey), isTrue);
    expect(LogConfig.isDebugEnabled(DebugFlags.contentHtmlKey), isFalse);
  });
}
