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
    expect(actions, <String>['tts_toggle', 'tts_stop']);
    final styleEvents = events
        .where((event) => event['type'] == 'styleChanged')
        .toList();
    expect(styleEvents, isNotEmpty);
    final lastStyle = styleEvents.last['style'] as Map<String, dynamic>;
    expect(lastStyle['opacity'], closeTo(1.0, 0.01));
  });

  test('正式原生悬浮窗可由阅读器服务启动并关闭', () async {
    final executable = Platform.environment['LEGADO_NATIVE_OVERLAY_EXE'];
    if (!Platform.isWindows || executable == null || executable.isEmpty) {
      return;
    }

    await LyricsOverlayService.show();
    expect(LyricsOverlayService.isVisible, isTrue);

    await LyricsOverlayService.updateLyrics(const <String>[
      '上一句上下文',
      '当前高亮句',
      '下一句上下文',
    ], 1);
    await LyricsOverlayService.setPlaying(true);
    await Future<void>.delayed(const Duration(milliseconds: 150));

    await LyricsOverlayService.hide();
    expect(LyricsOverlayService.isVisible, isFalse);
  });
}
