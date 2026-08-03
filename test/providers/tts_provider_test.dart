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
}
