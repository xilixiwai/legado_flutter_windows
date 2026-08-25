import 'dart:io';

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

  test('悬浮窗日志归入听书悬浮窗开关而非阅读器开关', () async {
    await LogConfig.setDebugMode(true);

    // 阅读器开关默认开启，悬浮窗开关默认关闭；
    // 悬浮窗日志必须受后者控制，否则听书时会逐句刷屏。
    expect(DebugFlags.valueOf(DebugFlags.readerKey), isTrue);
    expect(DebugFlags.valueOf(DebugFlags.overlayKey), isFalse);

    LogBuffer.clear();
    LogHelper.debug('[悬浮窗] TTS播放中: idx=1, sentences=10');
    expect(LogBuffer.logs, isEmpty);

    await LogConfig.setDebugFlag(DebugFlags.overlayKey, true);
    LogHelper.debug('[悬浮窗] TTS播放中: idx=1, sentences=10');
    expect(LogBuffer.logs.join('\n'), contains('[悬浮窗] TTS播放中'));

    // 阅读器日志不受悬浮窗开关影响
    await LogConfig.setDebugFlag(DebugFlags.overlayKey, false);
    LogBuffer.clear();
    LogHelper.debug('[Reader] dispose 开始');
    expect(LogBuffer.logs.join('\n'), contains('[Reader] dispose 开始'));
  });

  test(
    'persistent runtime log keeps only one bounded previous generation',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'legado-log-rotation-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final current = File(
        '${directory.path}${Platform.pathSeparator}legado-runtime.log',
      );
      final archive = File(
        '${directory.path}${Platform.pathSeparator}legado-runtime.previous.log',
      );
      await current.writeAsString('12345678');
      await archive.writeAsString('old archive');

      final rotated = await Logger.rotatePersistentLogFileForTesting(
        currentFile: current,
        archiveFile: archive,
        incomingBytes: 2,
        maxBytes: 10,
      );

      expect(rotated, isTrue);
      expect(await current.exists(), isFalse);
      expect(await archive.readAsString(), '12345678');
    },
  );

  test('persistent runtime log is not rotated below its size limit', () async {
    final directory = await Directory.systemTemp.createTemp(
      'legado-log-no-rotation-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final current = File(
      '${directory.path}${Platform.pathSeparator}legado-runtime.log',
    );
    final archive = File(
      '${directory.path}${Platform.pathSeparator}legado-runtime.previous.log',
    );
    await current.writeAsString('1234');

    final rotated = await Logger.rotatePersistentLogFileForTesting(
      currentFile: current,
      archiveFile: archive,
      incomingBytes: 2,
      maxBytes: 10,
    );

    expect(rotated, isFalse);
    expect(await current.readAsString(), '1234');
    expect(await archive.exists(), isFalse);
  });
}
