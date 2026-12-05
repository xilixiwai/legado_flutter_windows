import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/lyrics_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> waitForSavedStyle(bool expected, {double? fontSize}) async {
  final deadline = DateTime.now().add(const Duration(seconds: 3));
  while (DateTime.now().isBefore(deadline)) {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('lyrics_overlay_hide_text_background') == expected &&
        (fontSize == null ||
            prefs.getDouble('lyrics_overlay_font_size') == fontSize)) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('Native style was not persisted');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(<String, Object>{});
  test('原生操作栏进入离开相邻控件及隐藏失焦清理', () async {
    final executable = Platform.environment['LEGADO_NATIVE_OVERLAY_EXE'];
    if (!Platform.isWindows || executable == null || executable.isEmpty) {
      markTestSkipped('需要构建后的 Windows 原生伴生程序');
      return;
    }
    final result = await Process.run(executable, const ['--self-test-hover']);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });
  test('真实浮窗隐藏背景保留文字像素并可恢复及命中设置', () async {
    final executable = Platform.environment['LEGADO_NATIVE_OVERLAY_EXE'];
    if (!Platform.isWindows || executable == null || executable.isEmpty) return;
    final result = await Process.run(executable, const [
      '--self-test-background',
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    final styles = const LineSplitter()
        .convert(result.stdout.toString())
        .map((line) => jsonDecode(line) as Map<String, dynamic>)
        .where((event) => event['type'] == 'styleChanged')
        .toList();
    expect(
      styles.map((event) => (event['style'] as Map)['hideTextBackground']),
      [true, false, true, false],
    );
    // Exercise the actual native event serializer -> Dart persistence path.
    for (final event in styles) {
      LyricsOverlayService.handleNativeProcessLineForTest(jsonEncode(event));
      await LyricsOverlayService.hide();
      await waitForSavedStyle(
        (event['style'] as Map)['hideTextBackground'] as bool,
      );
      final restored = await LyricsOverlayPreferences.loadTextStyle();
      expect(
        restored.hideTextBackground,
        (event['style'] as Map)['hideTextBackground'],
      );
    }
  });

  for (final flag in [true, false, null]) {
    test('原生样式事件隐藏背景 $flag 保存与旧协议兼容', () async {
      SharedPreferences.setMockInitialValues({});
      LyricsOverlayService.handleNativeProcessLineForTest(
        jsonEncode({
          'type': 'styleChanged',
          'style': {
            'opacity': 0.7,
            'contentOpacity': 0.82,
            'backgroundOpacity': 0.58,
            'fontSize': 24,
            'lineHeight': 1.5,
            'bold': true,
            'italic': true,
            'textAlign': 2,
            'textColorMode': 3,
            'alwaysOnTop': false,
            'hideTextBackground': ?flag,
          },
        }),
      );
      await LyricsOverlayService.hide();
      await waitForSavedStyle(flag ?? false, fontSize: 24);
      final style = await LyricsOverlayPreferences.loadTextStyle();
      expect(style.hideTextBackground, flag ?? false);
      expect(style.backgroundOpacity, 0.58);
      expect(style.contentOpacity, 1.0);
      expect(style.isBold, isTrue);
      expect(style.isItalic, isTrue);
    });
  }

  for (final opacityFields in <Map<String, double>>[
    {'opacity': 0.0},
    {'contentOpacity': 0.86, 'backgroundOpacity': 0.0},
    {'opacity': 1.0, 'contentOpacity': 0.86, 'backgroundOpacity': 0.0},
  ]) {
    test('原生零背景事件 $opacityFields 不会降低正文透明度', () async {
      SharedPreferences.setMockInitialValues({});
      LyricsOverlayService.handleNativeProcessLineForTest(
        jsonEncode({
          'type': 'styleChanged',
          'style': {
            ...opacityFields,
            'fontSize': 24,
            'lineHeight': 1.5,
            'bold': false,
            'italic': false,
            'textAlign': 1,
            'alwaysOnTop': true,
          },
        }),
      );
      await LyricsOverlayService.hide();
      await waitForSavedStyle(false, fontSize: 24);

      final restored = await LyricsOverlayPreferences.loadTextStyle();

      expect(restored.backgroundOpacity, 0);
      expect(restored.opacity, 0);
      expect(restored.contentOpacity, 1.0);
      expect(restored.hideTextBackground, isFalse);
    });
  }
  test(
    'native overlay renders readable Chinese text with its palette',
    () async {
      final executable = Platform.environment['LEGADO_NATIVE_OVERLAY_EXE'];
      if (!Platform.isWindows || executable == null || executable.isEmpty) {
        return;
      }

      final result = await Process.run(executable, const [
        '--self-test-render',
      ]);
      expect(result.exitCode, 0, reason: result.stderr.toString());
    },
  );

  test('native overlay play and stop controls emit expected actions', () async {
    final executable = Platform.environment['LEGADO_NATIVE_OVERLAY_EXE'];
    if (!Platform.isWindows || executable == null || executable.isEmpty) {
      return;
    }

    final result = await Process.run(executable, const ['--self-test-actions']);
    expect(result.exitCode, 0, reason: result.stderr.toString());
    final events = const LineSplitter()
        .convert(result.stdout.toString())
        .map((line) => jsonDecode(line) as Map<String, dynamic>)
        .toList();
    final actions = events
        .where((event) => event['type'] == 'action')
        .map((event) => event['action'])
        .toList();
    expect(actions, <String>[
      'tts_previous',
      'tts_toggle',
      'tts_next',
      'tts_stop',
    ]);
    final styleEvents = events
        .where((event) => event['type'] == 'styleChanged')
        .toList();
    expect(styleEvents, isNotEmpty);
    expect(
      styleEvents.length,
      8,
      reason:
          '3 background releases and 5 style clicks; text opacity is read-only',
    );
    final sliderStyles = styleEvents
        .take(3)
        .map((event) => event['style'] as Map<String, dynamic>)
        .toList();
    expect(sliderStyles.map((style) => style['backgroundOpacity']), [
      1.0,
      0.0,
      1.0,
    ]);
    expect(sliderStyles.map((style) => style['contentOpacity']), [
      1.0,
      1.0,
      1.0,
    ]);
    final lastStyle = styleEvents.last['style'] as Map<String, dynamic>;
    expect(lastStyle['opacity'], closeTo(1.0, 0.01));
    expect(lastStyle['contentOpacity'], closeTo(1.0, 0.01));
    expect(lastStyle['backgroundOpacity'], closeTo(1.0, 0.01));
    expect(lastStyle['textColorMode'], 3);
  });

  test('0%背景时窗口与全部正文Alpha恒为255且文字像素不随背景变化', () async {
    final executable = Platform.environment['LEGADO_NATIVE_OVERLAY_EXE'];
    if (!Platform.isWindows || executable == null || executable.isEmpty) {
      markTestSkipped('需要构建后的 Windows 原生伴生程序');
      return;
    }
    final result = await Process.run(executable, const [
      '--self-test-text-alpha',
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    final metrics = const LineSplitter()
        .convert(result.stdout.toString())
        .map((line) => jsonDecode(line) as Map<String, dynamic>)
        .where((event) => event['type'] == 'textAlphaSelfTest')
        .toList();
    expect(metrics, hasLength(16));
    for (final metric in metrics) {
      expect(metric['windowAlpha'], 255);
      expect(metric['textAlpha'], 255);
      expect(
        metric['backgroundAlpha'],
        ((metric['background'] as num) * 255).toInt(),
      );
      expect(metric['solidTextPixels'], greaterThan(100));
      expect(metric['glyphPixels'], greaterThan(100));
      expect(metric['outlinePixels'], greaterThan(50));
      expect(metric['glyphPixelsOpaque'], isTrue);
      expect(metric['pixelsStable'], isTrue);
      expect(metric['passed'], isTrue);
    }
  });

  test(
    'native overlay survives rapid previous play next and stop clicks',
    () async {
      final executable = Platform.environment['LEGADO_NATIVE_OVERLAY_EXE'];
      if (!Platform.isWindows || executable == null || executable.isEmpty) {
        return;
      }

      final result = await Process.run(executable, const [
        '--self-test-stress',
      ]);
      expect(result.exitCode, 0, reason: result.stderr.toString());
      final actions = const LineSplitter()
          .convert(result.stdout.toString())
          .map((line) => jsonDecode(line) as Map<String, dynamic>)
          .where((event) => event['type'] == 'action')
          .map((event) => event['action'] as String)
          .toList();
      expect(actions, hasLength(1000));
      for (final action in const [
        'tts_previous',
        'tts_toggle',
        'tts_next',
        'tts_stop',
      ]) {
        expect(actions.where((value) => value == action), hasLength(250));
      }
    },
  );

  test('native overlay actions are serialized under rapid delivery', () async {
    var activeHandlers = 0;
    var maxActiveHandlers = 0;
    var completedHandlers = 0;
    LyricsOverlayService.setActionHandler((action) async {
      activeHandlers++;
      if (activeHandlers > maxActiveHandlers) {
        maxActiveHandlers = activeHandlers;
      }
      await Future<void>.delayed(const Duration(milliseconds: 1));
      completedHandlers++;
      activeHandlers--;
    });

    for (var index = 0; index < 200; index++) {
      LyricsOverlayService.handleNativeProcessLineForTest(
        jsonEncode({'type': 'action', 'action': 'tts_next'}),
      );
    }
    await LyricsOverlayService.drainNativeActionsForTest();
    LyricsOverlayService.setActionHandler(null);

    expect(completedHandlers, 200);
    expect(maxActiveHandlers, 1);
    expect(activeHandlers, 0);
  });

  test('duplicate playback and lyric updates are coalesced', () {
    final messages = <Map<String, Object>>[];
    final sentences = <String>['previous', 'current', 'next'];
    LyricsOverlayService.setSendObserverForTest(messages.add);
    LyricsOverlayService.setVisibleForTest(true);

    LyricsOverlayService.updateLyrics(sentences, 1);
    LyricsOverlayService.updateLyrics(sentences, 1);
    LyricsOverlayService.setPlaying(true);
    LyricsOverlayService.setPlaying(true);
    LyricsOverlayService.setPlaying(false);
    LyricsOverlayService.setPlaying(false);

    LyricsOverlayService.setVisibleForTest(false);
    LyricsOverlayService.setVisibleForTest(true);
    LyricsOverlayService.updateLyrics(sentences, 1);
    LyricsOverlayService.setPlaying(false);
    LyricsOverlayService.setVisibleForTest(false);
    LyricsOverlayService.setSendObserverForTest(null);

    expect(messages.map((message) => message['type']), <Object?>[
      'lyrics',
      'playback',
      'playback',
      'lyrics',
      'playback',
    ]);
  });

  test('native close event clears and notifies reader visibility', () {
    final visibilityChanges = <bool>[];
    void listener() {
      visibilityChanges.add(LyricsOverlayService.visibilityListenable.value);
    }

    LyricsOverlayService.visibilityListenable.addListener(listener);
    LyricsOverlayService.setVisibleForTest(true);
    LyricsOverlayService.handleNativeProcessLineForTest(
      jsonEncode({'type': 'closed', 'reason': 'user'}),
    );
    LyricsOverlayService.visibilityListenable.removeListener(listener);

    expect(visibilityChanges, <bool>[true, false]);
    expect(LyricsOverlayService.isVisible, isFalse);
  });

  test('正式原生悬浮窗可由阅读器服务启动并关闭', () async {
    final executable = Platform.environment['LEGADO_NATIVE_OVERLAY_EXE'];
    if (!Platform.isWindows || executable == null || executable.isEmpty) {
      return;
    }

    SharedPreferences.setMockInitialValues({
      'lyrics_overlay_hide_text_background': true,
    });
    final messages = <Map<String, Object>>[];
    LyricsOverlayService.setSendObserverForTest(messages.add);
    addTearDown(() => LyricsOverlayService.setSendObserverForTest(null));
    await LyricsOverlayService.show();
    expect(LyricsOverlayService.isVisible, isTrue);
    expect(
      (messages.lastWhere((m) => m['type'] == 'style')['style']
          as Map)['hideTextBackground'],
      isTrue,
    );

    LyricsOverlayService.updateLyrics(const <String>[
      '上一句上下文',
      '当前高亮句',
      '下一句上下文',
    ], 1);
    LyricsOverlayService.setPlaying(true);
    await Future<void>.delayed(const Duration(milliseconds: 150));

    final closeWatch = Stopwatch()..start();
    await LyricsOverlayService.hide();
    closeWatch.stop();
    expect(LyricsOverlayService.isVisible, isFalse);
    expect(
      closeWatch.elapsed,
      lessThan(const Duration(milliseconds: 200)),
      reason: 'closing the overlay must not block the reader UI',
    );

    // Reopening immediately waits only for background child cleanup and must
    // not connect to the old fixed-name pipe or leave the service unavailable.
    await LyricsOverlayService.show();
    expect(LyricsOverlayService.isVisible, isTrue);
    expect(
      (messages.lastWhere((m) => m['type'] == 'style')['style']
          as Map)['hideTextBackground'],
      isTrue,
    );
    await LyricsOverlayService.hide();
    expect(LyricsOverlayService.isVisible, isFalse);
    await LyricsOverlayPreferences.saveTextStyle(
      (await LyricsOverlayPreferences.loadTextStyle()).copyWith(
        hideTextBackground: false,
      ),
    );
    await LyricsOverlayService.show();
    expect(LyricsOverlayService.isVisible, isTrue);
    expect(
      (messages.lastWhere((m) => m['type'] == 'style')['style']
          as Map)['hideTextBackground'],
      isFalse,
    );
    await LyricsOverlayService.hide();
  });
}
