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
      expect(uri.queryParameters['Sec-MS-GEC-Version'], '2-143.0.3650.75');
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
      expect(synchronizedToken, hasLength(81));
    });
  });

  group('OnlineTtsService 合成失败分类', () {
    const engineName = '契约测试 Edge 引擎';

    setUp(() {
      OnlineTtsService.clearEngines();
      OnlineTtsService.addEngine(
        const OnlineTtsEngine(
          name: engineName,
          url: OnlineTtsService.edgeBuiltinUrl,
          protocol: 'edge',
          voice: 'zh-CN-YunxiNeural',
        ),
      );
    });

    tearDown(() {
      OnlineTtsService.edgeSynthesisOverride = null;
      OnlineTtsService.clearEngines();
    });

    test('403 被归为 edgeForbidden 而不是静默返回空', () async {
      OnlineTtsService.edgeSynthesisOverride =
          ({
            required String text,
            required String voice,
            required double speed,
            required double pitch,
          }) async => const OnlineTtsResult.failed(
            OnlineTtsFailure(OnlineTtsFailureKind.edgeForbidden, 'HTTP 403'),
          );

      final result = await OnlineTtsService.synthesizeDetailed(
        text: '测试一句话。',
        engineName: engineName,
      );

      expect(result.isSuccess, isFalse);
      expect(result.failure?.kind, OnlineTtsFailureKind.edgeForbidden);

      // 旧签名仍然只返回 null，但底层原因已经可查。
      expect(
        await OnlineTtsService.synthesize(
          text: '测试一句话。',
          engineName: engineName,
        ),
        isNull,
      );
    });

    test('没有任何音频时归为 emptyAudio', () async {
      OnlineTtsService.edgeSynthesisOverride =
          ({
            required String text,
            required String voice,
            required double speed,
            required double pitch,
          }) async => const OnlineTtsResult.failed(
            OnlineTtsFailure(OnlineTtsFailureKind.emptyAudio, '0 字节'),
          );

      final result = await OnlineTtsService.synthesizeDetailed(
        text: '测试一句话。',
        engineName: engineName,
      );

      expect(result.failure?.kind, OnlineTtsFailureKind.emptyAudio);
    });

    test('拿到音频时返回成功结果', () async {
      final audio = List<int>.filled(1024, 7);
      OnlineTtsService.edgeSynthesisOverride =
          ({
            required String text,
            required String voice,
            required double speed,
            required double pitch,
          }) async => OnlineTtsResult.success(audio);

      final result = await OnlineTtsService.synthesizeDetailed(
        text: '测试一句话。',
        engineName: engineName,
      );

      expect(result.isSuccess, isTrue);
      expect(result.audio, hasLength(1024));
      expect(result.failure, isNull);
    });
  });
}
