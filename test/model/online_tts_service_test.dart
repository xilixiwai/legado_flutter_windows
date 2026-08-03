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

    test('keeps configured voice placeholders', () {
      const engine = OnlineTtsEngine(
        name: 'test',
        url: 'https://example.com/tts',
        voice: 'zh-CN-YunxiNeural',
        bodyTemplate:
            '{"voice":{{voiceJson}},"text":"{{text}}","speaker":"{{voice}}"}',
      );

      final body = OnlineTtsService.buildRequestBodyForTesting(
        engine,
        '云希',
        0.5,
        1.0,
      );

      expect(body, isA<Map>());
      expect(body['voice'], 'zh-CN-YunxiNeural');
      expect(body['speaker'], 'zh-CN-YunxiNeural');
    });
  });

  group('OnlineTtsService Edge audio validation', () {
    test('rejects tiny payloads before Media Foundation playback', () {
      expect(
        OnlineTtsService.isLikelyEdgeMp3AudioForTesting(
          List<int>.filled(105, 0),
        ),
        isFalse,
      );
    });

    test('accepts a complete MP3 frame header', () {
      final bytes = List<int>.filled(144, 0);
      bytes[0] = 0xff;
      bytes[1] = 0xf3;
      bytes[2] = 0x84;
      bytes[3] = 0x00;

      expect(OnlineTtsService.isLikelyEdgeMp3AudioForTesting(bytes), isTrue);
    });
  });

  group('OnlineTtsService Edge presets', () {
    test('creates built-in Yunxi preset without external endpoint', () {
      final presets = OnlineTtsService.createEdgeTtsPresets();
      final yunxi = presets.firstWhere((e) => e.voice == 'zh-CN-YunxiNeural');

      expect(yunxi.name, 'Edge TTS - 云希（男）');
      expect(yunxi.url, OnlineTtsService.edgeBuiltinUrl);
      expect(yunxi.protocol, 'edge');
      expect(yunxi.isEdgeBuiltin, isTrue);
    });

    test('creates proxy presets as HTTP engines', () {
      final presets = OnlineTtsService.createEdgeTtsPresets(
        'https://example.com/tts/edge',
      );
      final yunxi = presets.firstWhere((e) => e.voice == 'zh-CN-YunxiNeural');

      expect(yunxi.url, 'https://example.com/tts/edge');
      expect(yunxi.protocol, 'http');
      expect(yunxi.method, 'POST');
      expect(yunxi.bodyTemplate, contains('{{voiceJson}}'));
      expect(yunxi.bodyTemplate, contains('"input"'));
      expect(yunxi.bodyTemplate, contains('"speed"'));
    });

    test('puts Edge handshake values in websocket query', () {
      final uri = OnlineTtsService.buildEdgeUriForTesting(
        'abcdef',
        'SEC_VALUE',
      );

      expect(uri.scheme, 'wss');
      expect(uri.host, 'speech.platform.bing.com');
      expect(uri.queryParameters['ConnectionId'], 'abcdef');
      expect(uri.queryParameters['TrustedClientToken'], isNotEmpty);
      expect(uri.queryParameters['Sec-MS-GEC'], 'SEC_VALUE');
      expect(uri.queryParameters['Sec-MS-GEC-Version'], startsWith('1-'));
    });

    test('regenerates Edge token with synchronized server clock', () {
      final beforeBoundary = DateTime.utc(2026, 7, 24, 2, 4, 59);
      final localToken = OnlineTtsService.generateEdgeSecMsGecForTesting(
        beforeBoundary,
      );
      final synchronizedToken = OnlineTtsService.generateEdgeSecMsGecForTesting(
        beforeBoundary,
        clockSkew: const Duration(seconds: 2),
      );

      expect(synchronizedToken, isNot(localToken));
      expect(synchronizedToken, hasLength(64));
    });
  });
}
