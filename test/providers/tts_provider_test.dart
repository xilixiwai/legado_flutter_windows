import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/providers/tts_provider.dart';

void main() {
  test('Windows local HQ engine uses the safe reader fallback', () {
    expect(
      TtsProvider.shouldFallbackLocalHqOnWindows(
        engineMode: TtsEngineMode.localHq,
        isWindows: true,
      ),
      isTrue,
    );
    expect(
      TtsProvider.shouldFallbackLocalHqOnWindows(
        engineMode: TtsEngineMode.localHq,
        isWindows: false,
      ),
      isFalse,
    );
  });

  test('Windows online TTS uses file-backed audio sources', () {
    expect(
      TtsProvider.shouldUseFileSourceForOnlineTts(isWindows: true),
      isTrue,
    );
    expect(
      TtsProvider.shouldUseFileSourceForOnlineTts(isWindows: false),
      isFalse,
    );
  });

  test('system and online engines do not use the Windows HQ fallback', () {
    for (final mode in [TtsEngineMode.local, TtsEngineMode.online]) {
      expect(
        TtsProvider.shouldFallbackLocalHqOnWindows(
          engineMode: mode,
          isWindows: true,
        ),
        isFalse,
      );
    }
  });

  test(
    'native audio operations stay serialized under rapid scheduling',
    () async {
      final queue = TtsSerializedOperationQueue();
      var active = 0;
      var maxActive = 0;
      var completed = 0;

      final operations = List<Future<void>>.generate(200, (_) {
        return queue.run(() async {
          active++;
          if (active > maxActive) maxActive = active;
          await Future<void>.delayed(const Duration(milliseconds: 1));
          completed++;
          active--;
        });
      });

      await Future.wait(operations);
      await queue.drained;
      expect(completed, 200);
      expect(maxActive, 1);
      expect(active, 0);
    },
  );

  test(
    'sentence seek interrupts stale synthesis without waiting for it',
    () async {
      final signal = TtsSentenceNavigationSignal();
      final synthesis = Completer<String>();
      final revision = signal.revision;
      final stopwatch = Stopwatch()..start();

      final waiting = signal.waitFor<String>(
        synthesis.future,
        revision: revision,
      );
      signal.interrupt();
      final result = await waiting;
      stopwatch.stop();

      expect(result.interrupted, isTrue);
      expect(result.value, isNull);
      expect(stopwatch.elapsed, lessThan(const Duration(milliseconds: 100)));

      // The abandoned synthesis may still finish in the background, but it must
      // no longer be selected for playback.
      synthesis.complete('stale sentence audio');
      await Future<void>.delayed(Duration.zero);
    },
  );

  test('sentence synthesis result is preserved when no seek occurs', () async {
    final signal = TtsSentenceNavigationSignal();
    final result = await signal.waitFor<String>(
      Future<String>.value('current sentence audio'),
      revision: signal.revision,
    );

    expect(result.interrupted, isFalse);
    expect(result.value, 'current sentence audio');
  });

  test(
    'engine switch resumes from the current sentence instead of the start',
    () {
      final remaining = TtsProvider.buildEngineSwitchResumeText(
        sentences: const [
          'first sentence.',
          'current sentence.',
          'next sentence.',
        ],
        currentSentenceIndex: 1,
        fallbackText: 'full original text',
      );

      expect(remaining, 'current sentence.\nnext sentence.');
      expect(remaining, isNot(contains('first sentence.')));
    },
  );

  test('engine switch clamps a completed index to the final sentence', () {
    final remaining = TtsProvider.buildEngineSwitchResumeText(
      sentences: const ['first', 'final'],
      currentSentenceIndex: 99,
      fallbackText: 'fallback',
    );

    expect(remaining, 'final');
  });

  test('engine switch uses original text before sentence parsing is ready', () {
    final remaining = TtsProvider.buildEngineSwitchResumeText(
      sentences: const [],
      currentSentenceIndex: 0,
      fallbackText: '  original text  ',
    );

    expect(remaining, 'original text');
  });
}
