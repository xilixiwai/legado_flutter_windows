import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/settings/log_viewer_page.dart';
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
    expect(DebugFlags.valueOf(DebugFlags.bookInfoKey), isFalse);
    expect(DebugFlags.valueOf(DebugFlags.tocKey), isFalse);
    expect(DebugFlags.valueOf(DebugFlags.webHtmlKey), isFalse);
    expect(DebugFlags.valueOf(DebugFlags.contentHtmlKey), isFalse);
    expect(DebugFlags.valueOf(DebugFlags.webViewKey), isFalse);
    expect(DebugFlags.valueOf(DebugFlags.loginKey), isFalse);
    expect(DebugFlags.valueOf(DebugFlags.pageFlipKey), isFalse);
  });

  test('LogConfig persists detailed debug switches', () async {
    await LogConfig.setDebugMode(true);
    await LogConfig.setDebugFlag(DebugFlags.webHtmlKey, true);
    await LogConfig.setDebugFlag(DebugFlags.loginKey, true);
    await LogConfig.setDebugFlag(DebugFlags.tocKey, true);

    DebugFlags.resetDefaults();
    LogConfig.isDebugMode = false;

    await LogConfig.init();

    expect(LogConfig.isDebugMode, isTrue);
    expect(LogConfig.isDebugEnabled(DebugFlags.webHtmlKey), isTrue);
    expect(LogConfig.isDebugEnabled(DebugFlags.loginKey), isTrue);
    expect(LogConfig.isDebugEnabled(DebugFlags.tocKey), isTrue);
    expect(LogConfig.isDebugEnabled(DebugFlags.contentHtmlKey), isFalse);
  });

  test('DebugFlags options have unique keys and visible tips', () {
    final keys = <String>{};

    for (final option in DebugFlags.options) {
      expect(option.key.trim(), isNotEmpty);
      expect(option.title.trim(), isNotEmpty);
      expect(option.tip.trim(), isNotEmpty);
      expect(option.category.trim(), isNotEmpty);
      expect(keys.add(option.key), isTrue, reason: 'duplicate ${option.key}');
      expect(DebugFlags.values(), contains(option.key));
    }
  });

  test('LogHelper routes inferred modules through detailed switches', () async {
    await LogConfig.setDebugMode(true);

    LogBuffer.clear();
    LogHelper.debug('[目录] chapterList rule');
    expect(LogBuffer.logs, isEmpty);

    await LogConfig.setDebugFlag(DebugFlags.tocKey, true);
    LogHelper.debug('[目录] chapterList rule');
    expect(LogBuffer.logs.join('\n'), contains('[目录] chapterList rule'));
  });
}
