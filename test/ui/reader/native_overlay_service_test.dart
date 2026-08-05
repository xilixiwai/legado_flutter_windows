import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/lyrics_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(<String, Object>{});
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
      lessThanOrEqualTo(6),
      reason:
          'slider drag should emit style changes on release, not every move',
    );
    final lastStyle = styleEvents.last['style'] as Map<String, dynamic>;
    expect(lastStyle['opacity'], closeTo(1.0, 0.01));
    expect(lastStyle['contentOpacity'], closeTo(1.0, 0.01));
    expect(lastStyle['backgroundOpacity'], closeTo(1.0, 0.01));
    expect(lastStyle['textColorMode'], 3);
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

    await LyricsOverlayService.show();
    expect(LyricsOverlayService.isVisible, isTrue);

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
    await LyricsOverlayService.hide();
    expect(LyricsOverlayService.isVisible, isFalse);
  });
}
