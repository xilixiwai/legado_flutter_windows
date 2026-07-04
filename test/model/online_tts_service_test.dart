import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/online_tts_service.dart';

void main() {
  group('OnlineTtsService request body templates', () {
    test('escapes legacy text placeholder inside JSON strings', () {
      const engine = OnlineTtsEngine(
        name: 'test',
        url: 'https://example.com/tts',
        bodyTemplate: '{"text":"{{text}}","speed":{{speed}}}',
      );

      final body = OnlineTtsService.buildRequestBodyForTesting(
        engine,
        'quote " newline\nslash \\',
        0.75,
        1.0,
      );

      expect(body, isA<Map>());
      expect(body['text'], 'quote " newline\nslash \\');
      expect(body['speed'], 0.75);
    });

    test('supports textJson placeholder as a full JSON value', () {
      const engine = OnlineTtsEngine(
        name: 'test',
        url: 'https://example.com/tts',
        bodyTemplate: '{"text":{{textJson}},"pitch":{{pitch}}}',
      );

      final body = OnlineTtsService.buildRequestBodyForTesting(
        engine,
        'hello "tts"',
        1.0,
        1.25,
      );

      expect(body, isA<Map>());
      expect(body['text'], 'hello "tts"');
      expect(body['pitch'], 1.25);
    });
  });
}
