import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../data/dao/http_tts_dao.dart';
import '../data/database/app_database.dart';
import '../utils/logger.dart';

/// 在线合成失败的原因分类。
///
/// 分类存在的目的是让「点了朗读却什么都没有」变成一句能看懂的提示：
/// 调用方拿到 [OnlineTtsFailureKind.edgeForbidden] 就知道重试同一请求没有
/// 意义，必须换引擎或换通道；拿到 [OnlineTtsFailureKind.network] 才知道是
/// 链路问题。此前所有失败都被压成 `null`，上层只能数「连续失败几次」，既
/// 说不清原因，也无法判断该不该继续重试。
enum OnlineTtsFailureKind {
  /// 微软 Edge 直连服务拒绝（403）。同一个请求重试不会变好。
  edgeForbidden,

  /// 连接、握手或读取超时等链路层异常。
  network,

  /// 服务返回了非 200 状态码。
  httpStatus,

  /// 拿到了音频数据但不是可播放的 MP3。
  invalidAudio,

  /// 请求成功但没有音频数据。
  emptyAudio,
}

/// 一次在线合成的失败描述。
///
/// [detail] 只给日志和技术诊断用，不含 Cookie、令牌或用户文本。
class OnlineTtsFailure {
  const OnlineTtsFailure(this.kind, this.detail);

  final OnlineTtsFailureKind kind;
  final String detail;

  @override
  String toString() => '${kind.name}: $detail';
}

/// 在线合成结果：成功时带音频字节，失败时带分类原因。
class OnlineTtsResult {
  const OnlineTtsResult.success(this.audio) : failure = null;

  const OnlineTtsResult.failed(this.failure) : audio = null;

  final List<int>? audio;
  final OnlineTtsFailure? failure;

  bool get isSuccess => audio != null && audio!.isNotEmpty;
}

class OnlineTtsEngine {
  final String name;
  final String url;
  final String protocol;
  final String method;
  final Map<String, String> headers;
  final String bodyTemplate;
  final String? audioPath;
  final String? voice;

  const OnlineTtsEngine({
    required this.name,
    required this.url,
    this.protocol = 'http',
    this.method = 'POST',
    this.headers = const {},
    this.bodyTemplate = '',
    this.audioPath,
    this.voice,
  });

  bool get isEdgeBuiltin =>
      protocol == 'edge' || url == OnlineTtsService.edgeBuiltinUrl;

  OnlineTtsEngine copyWith({
    String? name,
    String? url,
    String? protocol,
    String? method,
    Map<String, String>? headers,
    String? bodyTemplate,
    String? audioPath,
    String? voice,
  }) {
    return OnlineTtsEngine(
      name: name ?? this.name,
      url: url ?? this.url,
      protocol: protocol ?? this.protocol,
      method: method ?? this.method,
      headers: headers ?? this.headers,
      bodyTemplate: bodyTemplate ?? this.bodyTemplate,
      audioPath: audioPath ?? this.audioPath,
      voice: voice ?? this.voice,
    );
  }

  factory OnlineTtsEngine.fromJson(Map<String, dynamic> json) {
    return OnlineTtsEngine(
      name: json['name'] ?? '',
      url: json['url'] ?? '',
      protocol: json['protocol'] ?? 'http',
      method: json['method'] ?? 'POST',
      headers: Map<String, String>.from(json['headers'] ?? {}),
      bodyTemplate: json['bodyTemplate'] ?? '',
      audioPath: json['audioPath'],
      voice: json['voice'],
    );
  }

  factory OnlineTtsEngine.fromDb(HttpTtsData data) {
    final variable = _decodeVariable(data.variable);
    final headers = Map<String, String>.from(
      variable['headers'] as Map? ?? const {},
    );
    final contentType = data.contentType;
    if (contentType != null &&
        contentType.isNotEmpty &&
        !_containsHeader(headers, 'content-type')) {
      headers['Content-Type'] = contentType;
    }

    return OnlineTtsEngine(
      name: data.name,
      url: data.url,
      protocol: variable['protocol']?.toString() ?? 'http',
      method: variable['method']?.toString() ?? 'POST',
      headers: headers,
      bodyTemplate: data.body ?? '',
      audioPath: variable['audioPath']?.toString(),
      voice: variable['voice']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'url': url,
      'protocol': protocol,
      'method': method,
      'headers': headers,
      'bodyTemplate': bodyTemplate,
      'audioPath': audioPath,
      'voice': voice,
    };
  }

  HttpTTSCompanion toDbCompanion() {
    return HttpTTSCompanion.insert(
      name: name,
      url: Value(url),
      contentType: Value(_getHeader(headers, 'content-type')),
      body: Value(bodyTemplate.isEmpty ? null : bodyTemplate),
      enabled: const Value(true),
      variable: Value(
        jsonEncode({
          'protocol': protocol,
          'method': method,
          'headers': headers,
          'audioPath': audioPath,
          'voice': voice,
        }),
      ),
    );
  }
}

class OnlineTtsService {
  static const edgeBuiltinUrl = 'edge://speech';
  static const _edgeTrustedClientToken = '6A5AA1D4EAFF4E9FB37E23D68491D6F4';
  static const _edgeChromiumFullVersion = '143.0.3650.75';
  static final String _edgeChromiumMajorVersion = _edgeChromiumFullVersion
      .split('.')
      .first;
  // 2026-10 起服务端要求 v2 令牌方案：版本串前缀为 `2-`，令牌为 CS64+SHA256
  // 双摘要。仍沿用同一个 Chromium 版本号，不无故升级浏览器标识。
  static const _edgeSecMsGecVersion = '2-$_edgeChromiumFullVersion';
  static const _edgeVoiceListPath =
      '/consumer/speech/synthesize/readaloud/voices/list';
  static Duration _edgeClockSkew = Duration.zero;
  static Future<bool>? _edgeClockSyncInFlight;

  /// 测试用：替换真实的 Edge WebSocket 合成。
  ///
  /// 测试必须能在完全不联网的前提下复现「服务拒绝」「返回空数据」这些分支，
  /// 否则回归测试会变成对微软服务的可用性探测。
  @visibleForTesting
  static Future<OnlineTtsResult> Function({
    required String text,
    required String voice,
    required double speed,
    required double pitch,
  })?
  edgeSynthesisOverride;

  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 45),
    ),
  );
  static final List<OnlineTtsEngine> _engines = [];

  static List<OnlineTtsEngine> get engines => List.unmodifiable(_engines);

  static void addEngine(OnlineTtsEngine engine) {
    _engines.removeWhere((e) => e.name == engine.name);
    _engines.add(engine);
    LogHelper.info('[OnlineTTS] Added engine: ${engine.name}');
  }

  static void removeEngine(String name) {
    _engines.removeWhere((e) => e.name == name);
    LogHelper.info('[OnlineTTS] Removed engine: $name');
  }

  static void clearEngines() {
    _engines.clear();
    LogHelper.info('[OnlineTTS] Cleared engines');
  }

  static Future<void> loadFromDatabase(HttpTtsDao dao) async {
    final rows = await dao.getEnabledHttpTts();
    _engines
      ..clear()
      ..addAll(rows.map(OnlineTtsEngine.fromDb));
    LogHelper.info('[OnlineTTS] Loaded ${_engines.length} engines');
  }

  static Future<void> saveToDatabase(
    HttpTtsDao dao,
    OnlineTtsEngine engine,
  ) async {
    await dao.importHttpTts([engine.toDbCompanion()]);
    addEngine(engine);
  }

  static Future<void> deleteFromDatabase(HttpTtsDao dao, String name) async {
    await dao.deleteHttpTts(name);
    removeEngine(name);
  }

  /// 合成一段文本的音频。
  ///
  /// 保留旧的 `List<int>?` 签名；需要区分失败原因时用 [synthesizeDetailed]。
  static Future<List<int>?> synthesize({
    required String text,
    required String engineName,
    double speed = 1.0,
    double pitch = 1.0,
  }) async {
    final result = await synthesizeDetailed(
      text: text,
      engineName: engineName,
      speed: speed,
      pitch: pitch,
    );
    return result.isSuccess ? result.audio : null;
  }

  static Future<OnlineTtsResult> synthesizeDetailed({
    required String text,
    required String engineName,
    double speed = 1.0,
    double pitch = 1.0,
  }) async {
    final engine = _engines.firstWhere(
      (e) => e.name == engineName,
      orElse: () => throw Exception('Online TTS engine not found: $engineName'),
    );

    LogHelper.info(
      '[OnlineTTS] Start synthesize: engine=$engineName, text=${text.length}',
    );

    try {
      if (engine.isEdgeBuiltin) {
        return _synthesizeEdgeWithRetries(
          engine: engine,
          text: text,
          speed: speed,
          pitch: pitch,
        );
      }

      final body = _buildRequestBody(engine, text, speed, pitch);
      final response = await _dio.request(
        engine.url,
        data: body,
        options: Options(
          method: engine.method,
          headers: engine.headers,
          responseType: engine.audioPath == null
              ? ResponseType.bytes
              : ResponseType.json,
        ),
      );

      if (response.statusCode == 200) {
        final audioData = _extractAudioData(response.data, engine.audioPath);
        LogHelper.info(
          '[OnlineTTS] Synthesize success: ${audioData?.length ?? 0} bytes',
        );
        if (audioData == null || audioData.isEmpty) {
          return const OnlineTtsResult.failed(
            OnlineTtsFailure(
              OnlineTtsFailureKind.emptyAudio,
              '响应里没有音频数据',
            ),
          );
        }
        return OnlineTtsResult.success(audioData);
      }

      LogHelper.warning(
        '[OnlineTTS] Synthesize failed: status=${response.statusCode}',
      );
      return OnlineTtsResult.failed(
        OnlineTtsFailure(
          OnlineTtsFailureKind.httpStatus,
          'HTTP ${response.statusCode}',
        ),
      );
    } catch (e) {
      LogHelper.error('[OnlineTTS] Synthesize error', error: e);
      return OnlineTtsResult.failed(
        OnlineTtsFailure(OnlineTtsFailureKind.network, e.toString()),
      );
    }
  }

  /// Edge 直连的重试策略。
  ///
  /// 403 只在首次通过服务器 Date 头校正一次时钟后重试一次，之后直接判定为
  /// [OnlineTtsFailureKind.edgeForbidden] 返回——这类拒绝是账号/通道层面的，
  /// 继续重试只会把整章的句子都白白请求一遍。
  static Future<OnlineTtsResult> _synthesizeEdgeWithRetries({
    required OnlineTtsEngine engine,
    required String text,
    required double speed,
    required double pitch,
  }) async {
    final edgeVoice = engine.voice ?? 'zh-CN-YunxiNeural';
    final override = edgeSynthesisOverride;
    if (override != null) {
      return override(text: text, voice: edgeVoice, speed: speed, pitch: pitch);
    }

    Object? lastError;
    OnlineTtsFailure? lastFailure;
    var retriedAfterClockSync = false;

    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        final result = await _synthesizeWithEdge(
          text: text,
          voice: edgeVoice,
          speed: speed,
          pitch: pitch,
        );
        if (result.isSuccess) {
          if (_isLikelyEdgeMp3Audio(result.audio!)) return result;
          lastFailure = OnlineTtsFailure(
            OnlineTtsFailureKind.invalidAudio,
            'MP3 数据不完整（${result.audio!.length} 字节）',
          );
          LogHelper.warning(
            '[OnlineTTS] Edge returned incomplete audio; retrying: ${result.audio!.length} bytes',
          );
        } else {
          lastFailure = result.failure;
        }
      } on EdgeTtsDirectForbiddenException catch (e) {
        if (!retriedAfterClockSync) {
          retriedAfterClockSync = true;
          if (await _synchronizeEdgeClock(e.serverDate)) {
            LogHelper.info('[OnlineTTS] Edge clock synchronized, retrying');
            continue;
          }
        }
        LogHelper.warning('[OnlineTTS] ${e.message}');
        return OnlineTtsResult.failed(
          OnlineTtsFailure(OnlineTtsFailureKind.edgeForbidden, e.message),
        );
      } catch (e) {
        lastError = e;
        lastFailure = OnlineTtsFailure(
          OnlineTtsFailureKind.network,
          e.toString(),
        );
      }
      if (attempt < 3) {
        LogHelper.warning('[OnlineTTS] Edge retry: $attempt/3');
        await Future.delayed(Duration(milliseconds: 200 * attempt));
      }
    }

    if (lastError != null) {
      LogHelper.error(
        '[OnlineTTS] Edge synthesize failed after retries',
        error: lastError,
      );
    }
    return OnlineTtsResult.failed(
      lastFailure ??
          const OnlineTtsFailure(
            OnlineTtsFailureKind.emptyAudio,
            'Edge 没有返回音频',
          ),
    );
  }

  static dynamic _buildRequestBody(
    OnlineTtsEngine engine,
    String text,
    double speed,
    double pitch,
  ) {
    if (engine.bodyTemplate.isEmpty) {
      return {'text': text, 'speed': speed, 'pitch': pitch};
    }

    var body = engine.bodyTemplate;
    body = body.replaceAll('{{textJson}}', jsonEncode(text));
    body = body.replaceAll('{{textRaw}}', text);
    body = body.replaceAll('{{text}}', _escapeJsonStringContent(text));
    body = body.replaceAll('{{speed}}', speed.toString());
    body = body.replaceAll('{{pitch}}', pitch.toString());
    body = body.replaceAll('{{voiceJson}}', jsonEncode(engine.voice ?? ''));
    body = body.replaceAll(
      '{{voice}}',
      _escapeJsonStringContent(engine.voice ?? ''),
    );

    try {
      return json.decode(body);
    } catch (_) {
      return body;
    }
  }

  static dynamic buildRequestBodyForTesting(
    OnlineTtsEngine engine,
    String text,
    double speed,
    double pitch,
  ) {
    return _buildRequestBody(engine, text, speed, pitch);
  }

  static Uri buildEdgeUriForTesting(String connectionId, String secMsGec) {
    return _buildEdgeUri(connectionId, secMsGec);
  }

  static bool isLikelyEdgeMp3AudioForTesting(List<int> bytes) {
    return _isLikelyEdgeMp3Audio(bytes);
  }

  static String generateEdgeSecMsGecForTesting(
    DateTime now, {
    Duration clockSkew = Duration.zero,
  }) {
    return _generateSecMsGec(now: now, clockSkew: clockSkew);
  }

  /// 只暴露「改造版 SHA-256」这一层，便于用参考实现的固定向量逐层比对。
  static String edgeTokenDigestForTesting(List<int> input) {
    final digest = _sha256DigestV2(input);
    return digest
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();
  }

  /// 只暴露 CS64 这一层，返回 16 位十六进制（小端序列化的两个 32 位字）。
  static String edgeTokenCs64ForTesting(List<int> input) {
    final digest = _sha256DigestV2(input);
    final cs64 = _cs64Digest(input, digest);
    return '${_hexLittleEndian32(cs64[0])}${_hexLittleEndian32(cs64[1])}';
  }

  /// 只暴露自定义 SHA-256 初始状态，便于定位「填充/初始状态」与「轮函数」的差异。
  static List<int> edgeTokenInitStateForTesting(List<int> first7) {
    return _sha256InitV2(first7);
  }

  /// 只暴露 32 位乘法，用于验证 16 位拆分实现与真实乘积一致。
  static int edgeMul32ForTesting(int a, int b) => _mul32(a, b);

  static List<int>? _extractAudioData(dynamic data, String? audioPath) {
    if (data is List<int>) {
      return data;
    }

    if (data is List) {
      return List<int>.from(data);
    }

    if (data is Map && audioPath != null) {
      final pathParts = audioPath.split('.');
      dynamic current = data;

      for (final part in pathParts) {
        if (current is Map && current.containsKey(part)) {
          current = current[part];
        } else {
          return null;
        }
      }

      if (current is String) {
        return base64.decode(current);
      }
      if (current is List) {
        return List<int>.from(current);
      }
    }

    return null;
  }

  static List<OnlineTtsEngine> createEdgeTtsPresets([
    String baseUrl = edgeBuiltinUrl,
  ]) {
    return [
      OnlineTtsEngine(
        name: 'Edge TTS - 晓晓（女）',
        url: baseUrl,
        protocol: baseUrl == edgeBuiltinUrl ? 'edge' : 'http',
        method: baseUrl == edgeBuiltinUrl ? 'GET' : 'POST',
        headers: baseUrl == edgeBuiltinUrl
            ? const {}
            : const {'Content-Type': 'application/json'},
        bodyTemplate: baseUrl == edgeBuiltinUrl
            ? ''
            : '{"input":{{textJson}},"text":{{textJson}},"voice":{{voiceJson}},"speed":{{speed}},"rate":{{speed}},"pitch":{{pitch}}}',
        voice: 'zh-CN-XiaoxiaoNeural',
      ),
      OnlineTtsEngine(
        name: 'Edge TTS - 云希（男）',
        url: baseUrl,
        protocol: baseUrl == edgeBuiltinUrl ? 'edge' : 'http',
        method: baseUrl == edgeBuiltinUrl ? 'GET' : 'POST',
        headers: baseUrl == edgeBuiltinUrl
            ? const {}
            : const {'Content-Type': 'application/json'},
        bodyTemplate: baseUrl == edgeBuiltinUrl
            ? ''
            : '{"input":{{textJson}},"text":{{textJson}},"voice":{{voiceJson}},"speed":{{speed}},"rate":{{speed}},"pitch":{{pitch}}}',
        voice: 'zh-CN-YunxiNeural',
      ),
      OnlineTtsEngine(
        name: 'Edge TTS - 云扬（男）',
        url: baseUrl,
        protocol: baseUrl == edgeBuiltinUrl ? 'edge' : 'http',
        method: baseUrl == edgeBuiltinUrl ? 'GET' : 'POST',
        headers: baseUrl == edgeBuiltinUrl
            ? const {}
            : const {'Content-Type': 'application/json'},
        bodyTemplate: baseUrl == edgeBuiltinUrl
            ? ''
            : '{"input":{{textJson}},"text":{{textJson}},"voice":{{voiceJson}},"speed":{{speed}},"rate":{{speed}},"pitch":{{pitch}}}',
        voice: 'zh-CN-YunyangNeural',
      ),
      OnlineTtsEngine(
        name: 'Edge TTS - 晓涵（女）',
        url: baseUrl,
        protocol: baseUrl == edgeBuiltinUrl ? 'edge' : 'http',
        method: baseUrl == edgeBuiltinUrl ? 'GET' : 'POST',
        headers: baseUrl == edgeBuiltinUrl
            ? const {}
            : const {'Content-Type': 'application/json'},
        bodyTemplate: baseUrl == edgeBuiltinUrl
            ? ''
            : '{"input":{{textJson}},"text":{{textJson}},"voice":{{voiceJson}},"speed":{{speed}},"rate":{{speed}},"pitch":{{pitch}}}',
        voice: 'zh-CN-XiaohanNeural',
      ),
    ];
  }

  static Future<OnlineTtsResult> _synthesizeWithEdge({
    required String text,
    required String voice,
    required double speed,
    required double pitch,
  }) async {
    final connectionId = _randomConnectionId();
    final secMsGec = _generateSecMsGec();
    final uri = _buildEdgeUri(connectionId, secMsGec);
    final muid = _randomConnectionId().toUpperCase();

    WebSocket? socket;
    try {
      socket = await _connectEdgeWebSocket(uri, muid);

      final timestamp = HttpDate.format(DateTime.now().toUtc());
      socket.add(
        _edgeMessage(
          path: 'speech.config',
          contentType: 'application/json; charset=utf-8',
          timestamp: timestamp,
          body: jsonEncode({
            'context': {
              'synthesis': {
                'audio': {
                  'metadataoptions': {
                    'sentenceBoundaryEnabled': false,
                    'wordBoundaryEnabled': false,
                  },
                  'outputFormat': 'audio-24khz-48kbitrate-mono-mp3',
                },
              },
            },
          }),
        ),
      );
      socket.add(
        _edgeMessage(
          path: 'ssml',
          requestId: connectionId,
          contentType: 'application/ssml+xml',
          timestamp: timestamp,
          body: _buildEdgeSsml(text, voice, speed, pitch),
        ),
      );

      final bytes = <int>[];
      await for (final message in socket.timeout(const Duration(seconds: 45))) {
        if (message is String) {
          if (message.contains('Path:turn.end')) break;
          if (message.contains('Path:response') && message.contains('error')) {
            LogHelper.warning('[OnlineTTS] Edge response: $message');
          }
          continue;
        }

        if (message is List<int>) {
          final audio = _extractEdgeAudioFrame(message);
          if (audio.isNotEmpty) bytes.addAll(audio);
        }
      }

      LogHelper.info(
        '[OnlineTTS] Edge synthesize success: ${bytes.length} bytes',
      );
      if (bytes.isEmpty) {
        return const OnlineTtsResult.failed(
          OnlineTtsFailure(OnlineTtsFailureKind.emptyAudio, 'Edge 返回 0 字节音频'),
        );
      }
      return OnlineTtsResult.success(bytes);
    } on TimeoutException catch (e) {
      LogHelper.error('[OnlineTTS] Edge synthesize timeout', error: e);
      return const OnlineTtsResult.failed(
        OnlineTtsFailure(OnlineTtsFailureKind.network, '等待 Edge 音频超时'),
      );
    } on EdgeTtsDirectForbiddenException {
      rethrow;
    } catch (e) {
      if (_isEdgeForbiddenError(e)) {
        throw const EdgeTtsDirectForbiddenException();
      }
      LogHelper.error('[OnlineTTS] Edge synthesize error', error: e);
      return OnlineTtsResult.failed(
        OnlineTtsFailure(OnlineTtsFailureKind.network, e.toString()),
      );
    } finally {
      await socket?.close();
    }
  }

  static bool _isLikelyEdgeMp3Audio(List<int> bytes) {
    // Edge is configured for 24 kHz / 48 kbps MP3. A valid Layer III frame is
    // at least 144 bytes, so tiny payloads are protocol fragments rather than
    // playable audio. Never pass such payloads to the Windows Media Foundation
    // byte-stream decoder because it can terminate the process natively.
    if (bytes.length < 144) return false;
    final scanEnd = (bytes.length - 3).clamp(0, 4096).toInt();
    for (var index = 0; index < scanEnd; index++) {
      if (bytes[index] != 0xff) continue;
      final second = bytes[index + 1];
      final third = bytes[index + 2];
      final hasFrameSync = (second & 0xe0) == 0xe0;
      final versionBits = (second >> 3) & 0x03;
      final layerBits = (second >> 1) & 0x03;
      final bitrateIndex = (third >> 4) & 0x0f;
      final sampleRateIndex = (third >> 2) & 0x03;
      if (hasFrameSync &&
          versionBits != 0x01 &&
          layerBits != 0 &&
          bitrateIndex != 0 &&
          bitrateIndex != 0x0f &&
          sampleRateIndex != 0x03) {
        return true;
      }
    }
    return false;
  }

  static Future<WebSocket> _connectEdgeWebSocket(Uri uri, String muid) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..userAgent = _edgeUserAgent;
    try {
      final requestUri = uri.replace(scheme: 'https');
      final request = await client
          .openUrl('GET', requestUri)
          .timeout(const Duration(seconds: 15));
      request.headers
        ..set(HttpHeaders.hostHeader, uri.host)
        ..set(HttpHeaders.upgradeHeader, 'websocket')
        ..set(HttpHeaders.connectionHeader, 'Upgrade')
        ..set('Sec-WebSocket-Key', _randomWebSocketKey())
        ..set('Sec-WebSocket-Version', '13')
        ..set(
          'Sec-WebSocket-Extensions',
          'permessage-deflate; client_max_window_bits',
        )
        ..set('Pragma', 'no-cache')
        ..set(HttpHeaders.cacheControlHeader, 'no-cache')
        ..set('Origin', 'chrome-extension://jdiccldimpdaibmpdkjnbmckianbfold')
        ..set(HttpHeaders.acceptHeader, '*/*')
        ..set(HttpHeaders.acceptEncodingHeader, 'gzip, deflate, br, zstd')
        ..set(HttpHeaders.acceptLanguageHeader, 'en-US,en;q=0.9')
        ..set(HttpHeaders.cookieHeader, 'muid=$muid;')
        ..set(HttpHeaders.userAgentHeader, _edgeUserAgent);

      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      if (response.statusCode != HttpStatus.switchingProtocols) {
        final serverDate = response.headers.date;
        await response.drain<void>().timeout(const Duration(seconds: 10));
        if (response.statusCode == HttpStatus.forbidden) {
          throw EdgeTtsDirectForbiddenException(serverDate: serverDate);
        }
        throw WebSocketException(
          'Edge websocket upgrade failed',
          response.statusCode,
        );
      }

      final upgradedSocket = await response.detachSocket().timeout(
        const Duration(seconds: 15),
      );
      return WebSocket.fromUpgradedSocket(
        upgradedSocket,
        serverSide: false,
        compression: CompressionOptions.compressionDefault,
      );
    } finally {
      client.close(force: true);
    }
  }

  static Future<bool> _synchronizeEdgeClock([DateTime? serverDate]) {
    if (serverDate != null) {
      _edgeClockSkew = serverDate.toUtc().difference(DateTime.now().toUtc());
      LogHelper.info(
        '[OnlineTTS] Edge clock skew: ${_edgeClockSkew.inMilliseconds}ms',
      );
      return Future.value(true);
    }
    return _edgeClockSyncInFlight ??= _fetchEdgeClockSkew().whenComplete(() {
      _edgeClockSyncInFlight = null;
    });
  }

  static Future<bool> _fetchEdgeClockSkew() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final uri = Uri.https('speech.platform.bing.com', _edgeVoiceListPath, {
        'trustedclienttoken': _edgeTrustedClientToken,
      });
      final request = await client.getUrl(uri);
      request.headers
        ..set(HttpHeaders.userAgentHeader, _edgeUserAgent)
        ..set(HttpHeaders.acceptHeader, '*/*')
        ..set('Sec-CH-UA', _edgeSecChUa)
        ..set('Sec-CH-UA-Mobile', '?0')
        ..set('Sec-Fetch-Site', 'none')
        ..set('Sec-Fetch-Mode', 'cors')
        ..set('Sec-Fetch-Dest', 'empty');
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      final serverDate = response.headers.date;
      await response.drain<void>().timeout(const Duration(seconds: 10));
      if (serverDate == null) {
        LogHelper.warning('[OnlineTTS] Edge clock sync missing Date header');
        return false;
      }

      _edgeClockSkew = serverDate.toUtc().difference(DateTime.now().toUtc());
      LogHelper.info(
        '[OnlineTTS] Edge clock skew: ${_edgeClockSkew.inMilliseconds}ms',
      );
      return true;
    } catch (e) {
      LogHelper.warning('[OnlineTTS] Edge clock sync failed', error: e);
      return false;
    } finally {
      client.close(force: true);
    }
  }

  static String get _edgeUserAgent =>
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
      'AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/$_edgeChromiumMajorVersion.0.0.0 Safari/537.36 '
      'Edg/$_edgeChromiumMajorVersion.0.0.0';

  static String get _edgeSecChUa =>
      '" Not;A Brand";v="99", '
      '"Microsoft Edge";v="$_edgeChromiumMajorVersion", '
      '"Chromium";v="$_edgeChromiumMajorVersion"';
}

class EdgeTtsDirectForbiddenException implements Exception {
  final DateTime? serverDate;

  const EdgeTtsDirectForbiddenException({this.serverDate});

  String get message => 'Edge TTS 直连被微软接口拒绝（403），请改用 Edge TTS 代理预设';

  @override
  String toString() => message;
}

Uri _buildEdgeUri(String connectionId, String secMsGec) {
  final query = <String, String>{
    'TrustedClientToken': OnlineTtsService._edgeTrustedClientToken,
    'ConnectionId': connectionId,
    'Sec-MS-GEC': secMsGec,
    'Sec-MS-GEC-Version': OnlineTtsService._edgeSecMsGecVersion,
  };
  return Uri(
    scheme: 'wss',
    host: 'speech.platform.bing.com',
    path: '/consumer/speech/synthesize/readaloud/edge/v1',
    queryParameters: query,
  );
}

Map<String, dynamic> _decodeVariable(String? variable) {
  if (variable == null || variable.isEmpty) return {};
  try {
    final decoded = jsonDecode(variable);
    return decoded is Map<String, dynamic> ? decoded : {};
  } catch (_) {
    return {};
  }
}

bool _containsHeader(Map<String, String> headers, String name) {
  final normalized = name.toLowerCase();
  return headers.keys.any((key) => key.toLowerCase() == normalized);
}

bool _isEdgeForbiddenError(Object error) {
  final message = error.toString();
  return message.contains('HTTP status code: 403') ||
      message.contains('status code: 403') ||
      message.contains(' 403');
}

String? _getHeader(Map<String, String> headers, String name) {
  final normalized = name.toLowerCase();
  for (final entry in headers.entries) {
    if (entry.key.toLowerCase() == normalized) {
      return entry.value;
    }
  }
  return null;
}

String _escapeJsonStringContent(String value) {
  final encoded = jsonEncode(value);
  return encoded.substring(1, encoded.length - 1);
}

String _randomConnectionId() {
  final random = Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

String _randomWebSocketKey() {
  final random = Random.secure();
  return base64Encode(List<int>.generate(16, (_) => random.nextInt(256)));
}

/// 生成 Edge 合成端点需要的 `Sec-MS-GEC` 令牌（v2 方案）。
///
/// 令牌结构为 `<16 位十六进制 CS64>-<64 位十六进制 SHA-256>`，输入是
/// 「Windows 时间刻（已按 300 秒取整）+ TrustedClientToken」的 ASCII 字节串。
///
/// 时间窗口与服务器时间校正沿用旧实现：仍以 300 秒为窗口，仍允许把
/// `_edgeClockSkew` 叠加到当前时间上。Windows 纪元偏移 11644473600 秒本身是
/// 300 的整数倍，因此「先加纪元再取整」与旧实现「先取整再加纪元」落在同一
/// 窗口内，令牌不会因为顺序调整而漂移。
String _generateSecMsGec({DateTime? now, Duration? clockSkew}) {
  const windowsEpochOffsetSeconds = 11644473600;
  final currentTime = (now ?? DateTime.now().toUtc()).toUtc().add(
    clockSkew ?? OnlineTtsService._edgeClockSkew,
  );
  final unixSeconds = currentTime.millisecondsSinceEpoch ~/ 1000;
  var ticks = unixSeconds + windowsEpochOffsetSeconds;
  ticks -= ticks % 300;
  ticks *= 10000000;
  final input = ascii.encode('$ticks${OnlineTtsService._edgeTrustedClientToken}');
  final digest = _sha256DigestV2(input);
  final cs64 = _cs64Digest(input, digest);
  final cs64Hex =
      '${_hexLittleEndian32(cs64[0])}${_hexLittleEndian32(cs64[1])}';
  final digestHex = digest
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join()
      .toUpperCase();
  return '$cs64Hex-$digestHex';
}

// ===========================================================================
// Sec-MS-GEC v2 的摘要算法
//
// 移植自 rany2/edge-tts 7.3.0 的 `src/edge_tts/drm.py`（LGPL-3.0，声明见
// THIRD_PARTY_NOTICES.md）。它不是标准 SHA-256：初始状态、第 14 轮常量、
// σ 调整值、填充长度都被改动过，还要再和 CS64 混合摘要拼起来。**不要**把它
// 替换成 `package:crypto` 的标准实现，服务端只认这一套。
//
// 移植只做语言转换：所有中间量显式截断到 32 位，乘法走 [_mul32]（Dart 的
// int 是 64 位有符号，两个 32 位数的乘积会溢出），常量与运算顺序逐条对应。
// 参考实现里用「乘以 2^32+1 再右移」模拟循环右移的技巧，这里直接写成
// [_rotr32]，两者低 32 位等价。
// ===========================================================================
const int _u32Mask = 0xFFFFFFFF;

/// 32 位无符号乘法。
int _mul32(int a, int b) {
  final aLow = a & 0xFFFF;
  final aHigh = (a >> 16) & 0xFFFF;
  final bLow = b & 0xFFFF;
  final bHigh = (b >> 16) & 0xFFFF;
  final low = aLow * bLow;
  final cross = (aLow * bHigh + aHigh * bLow) & 0xFFFF;
  return (low + (cross << 16)) & _u32Mask;
}

int _rotl16(int value) {
  final masked = value & _u32Mask;
  return ((masked << 16) | (masked >> 16)) & _u32Mask;
}

int _rotr32(int value, int bits) {
  final masked = value & _u32Mask;
  return ((masked >> bits) | (masked << (32 - bits))) & _u32Mask;
}

int _sigma0(int value) =>
    ((value >> 7) ^
        (value << 25) ^
        (value >> 18) ^
        (value << 14) ^
        (value >> 3)) &
    _u32Mask;

int _sigma1(int value) =>
    ((value >> 17) ^
        (value << 15) ^
        (value >> 19) ^
        (value << 13) ^
        (value >> 10)) &
    _u32Mask;

int _readBigEndian32(List<int> data, int offset) =>
    (data[offset] << 24) |
    (data[offset + 1] << 16) |
    (data[offset + 2] << 8) |
    data[offset + 3];

int _readLittleEndian32(List<int> data, int offset) =>
    data[offset] |
    (data[offset + 1] << 8) |
    (data[offset + 2] << 16) |
    (data[offset + 3] << 24);

String _hexLittleEndian32(int value) {
  final buffer = StringBuffer();
  for (var index = 0; index < 4; index++) {
    buffer.write(
      ((value >> (8 * index)) & 0xFF).toRadixString(16).padLeft(2, '0'),
    );
  }
  return buffer.toString().toUpperCase();
}

/// 拆成小端 32 位字，长度补齐到偶数个（与参考实现的 `_words_le4_even` 一致）。
List<int> _wordsLe4Even(List<int> data) {
  final words = <int>[];
  for (var index = 0; index + 4 <= data.length; index += 4) {
    words.add(_readLittleEndian32(data, index));
  }
  final remainder = data.length % 4;
  if (remainder != 0) {
    final tail = List<int>.filled(4, 0);
    for (var index = 0; index < remainder; index++) {
      tail[index] = data[data.length - remainder + index];
    }
    words.add(_readLittleEndian32(tail, 0));
  }
  if (words.length.isOdd) words.add(0);
  return words;
}

void _expandSha256Schedule(List<int> words, [int firstWord = 16]) {
  for (var index = firstWord; index < 64; index++) {
    final x = words[index - 2];
    final y = words[index - 15];
    final bigSigma1 =
        (x >> 17) ^ (x << 15) ^ (x >> 19) ^ (x << 13) ^ (x >> 10);
    final bigSigma0 = (y >> 7) ^ (y << 25) ^ (y >> 18) ^ (y << 14) ^ (y >> 3);
    words.add(
      (bigSigma1 + words[index - 7] + bigSigma0 + words[index - 16]) &
          _u32Mask,
    );
  }
}

List<int> _sha256Rounds(
  List<int> state,
  List<int> words, {
  int firstRound = 0,
  bool useBlockConstants = false,
}) {
  var a = state[0];
  var b = state[1];
  var c = state[2];
  var d = state[3];
  var e = state[4];
  var f = state[5];
  var g = state[6];
  var h = state[7];
  final constants = useBlockConstants
      ? _edgeV2Sha256BlockConstants
      : _edgeV2Sha256RoundConstants;
  for (var index = firstRound; index < 64; index++) {
    final sigma1 =
        _rotr32(e, 6) ^ _rotr32(e, 11) ^ _rotr32(e, 25);
    final choose = g ^ (e & (f ^ g));
    final t1 = (h + sigma1 + choose + constants[index] + words[index]) & _u32Mask;
    final sigma0 =
        _rotr32(a, 2) ^ _rotr32(a, 13) ^ _rotr32(a, 22);
    final majority = (a & b) | (c & (a | b));
    final t2 = (sigma0 + majority) & _u32Mask;
    h = g;
    g = f;
    f = e;
    e = (d + t1) & _u32Mask;
    d = c;
    c = b;
    b = a;
    a = (t1 + t2) & _u32Mask;
  }
  return [a, b, c, d, e, f, g, h];
}

/// 由令牌前 7 字节推导自定义初始状态（参考实现的 `_sha256_init`）。
List<int> _sha256InitV2(List<int> first7) {
  final words = <int>[
    ...List<int>.filled(14, 0),
    (first7[0] << 16) | (first7[1] << 8) | first7[2],
    (first7[3] << 24) |
        (first7[4] << 16) |
        (first7[5] << 8) |
        first7[6],
  ];
  for (var index = 16; index <= 29; index++) {
    var value = _edgeV2Sha256Schedule[index - 16];
    if (index - 2 >= 14) {
      value += index == 16
          ? (_sigma1(words[index - 2]) ^ _edgeV2Sha256Sigma1Adjustment)
          : _sigma1(words[index - 2]);
    }
    if (index - 7 >= 14) {
      value += words[index - 7];
    }
    if (index - 15 >= 14) {
      value += index == 29
          ? (_sigma0(words[index - 15]) ^ _edgeV2Sha256Sigma0Adjustment)
          : _sigma0(words[index - 15]);
    }
    words.add(value & _u32Mask);
  }
  words.add(
    (_sigma1(words[28]) +
            words[23] +
            _sigma0(words[15]) +
            words[14] +
            _edgeV2Sha256RoundAdjustment -
            _edgeV2Sha256RoundConstants[14]) &
        _u32Mask,
  );
  _expandSha256Schedule(words, 31);
  final working = _sha256Rounds(
    _edgeV2Sha256State,
    words,
    firstRound: 14,
    useBlockConstants: true,
  );
  return [
    for (var index = 0; index < 8; index++)
      (_edgeV2Sha256Initial[index] + working[index]) & _u32Mask,
  ];
}

/// 改造版 SHA-256 摘要（32 字节）。
List<int> _sha256DigestV2(List<int> data) {
  if (data.length < 7) {
    throw ArgumentError.value(data.length, 'data', '令牌盐至少需要 7 字节');
  }
  const preHashedBytes = 7;
  final totalLength = 57 + data.length;
  final padded = <int>[...data.sublist(preHashedBytes), 0x80];
  padded.addAll(List<int>.filled((55 - totalLength) % 64, 0));
  final bitLength = totalLength * 8;
  for (var shift = 7; shift >= 0; shift--) {
    padded.add((bitLength >> (8 * shift)) & 0xFF);
  }
  var state = _sha256InitV2(data.sublist(0, preHashedBytes));
  for (var offset = 0; offset < padded.length; offset += 64) {
    final words = <int>[
      for (var index = 0; index < 16; index++)
        _readBigEndian32(padded, offset + index * 4),
    ];
    _expandSha256Schedule(words);
    final working = _sha256Rounds(state, words);
    state = [
      for (var index = 0; index < 8; index++)
        (state[index] + working[index]) & _u32Mask,
    ];
  }
  return [
    for (final word in state)
      for (var shift = 3; shift >= 0; shift--) (word >> (8 * shift)) & 0xFF,
  ];
}

/// CS64 双字摘要（参考实现的 `_cs64_digest`）。
List<int> _cs64Digest(List<int> data, List<int> digest) {
  final keyA = _readLittleEndian32(digest, 0) | 1;
  final keyB = _readLittleEndian32(digest, 4) | 1;
  final factors = [
    _mul32(keyA, _edgeV2Cs64Factor),
    _mul32(keyB, _edgeV2Cs64Factor),
  ];
  final terms = <int>[
    for (var index = 0; index < _edgeV2Cs64Coefficients.length; index++)
      _mul32(_edgeV2Cs64Coefficients[index][0], factors[index % 2]),
  ];
  final offsets = <int>[
    for (final coefficient in _edgeV2Cs64Coefficients) coefficient[1],
  ];

  final words = _wordsLe4Even(<int>[0, ...data]);
  for (var index = 0; index < words.length; index++) {
    final word = words[index];
    var term = _mul32(word, index.isEven ? keyA : keyB);
    var offset = _mul32(
      _rotl16(word),
      index.isEven ? 0xEF0569FB : 0xC31713DB,
    );
    if (index == 0) {
      term = (term + _mul32(_edgeV2Cs64Adjustment0, factors[0])) & _u32Mask;
      offset = (offset + _edgeV2Cs64Adjustment1) & _u32Mask;
    }
    terms.add(term & _u32Mask);
    offsets.add(offset & _u32Mask);
  }

  var swapAcc = 0;
  var swapLast = 0;
  var state = 0;
  var acc = 0;
  for (var index = 0; index < terms.length; index += 2) {
    final x = terms[index];
    final y = terms[index + 1];

    var t = _rotl16((offsets[index] + x) & _u32Mask);
    var q = _mul32(t, 0x76F50F34);
    swapAcc =
        (swapAcc + ((_mul32(_rotl16(q), 0xC3EFEA97) + q) & _u32Mask)) &
        _u32Mask;

    t = _rotl16((offsets[index + 1] + y) & _u32Mask);
    q = _mul32(t, 0x1881CE3C);
    swapLast = (_mul32(_rotl16(q), 0x35BD1EC9) + q) & _u32Mask;
    swapAcc = (swapAcc + swapLast) & _u32Mask;

    state = _mul32(state, keyA);
    state = (state + x) & _u32Mask;
    state = _mul32(_rotl16(state), 0xCF98B111);
    state = _mul32(_rotl16(state), 0x87085B9F);
    state = _mul32(_rotl16(state), 0x12CEB96D);
    state = _mul32(_rotl16(state), 0x257E1D83);
    acc = (acc + state) & _u32Mask;

    t = _mul32(state, keyB);
    t = (t + y) & _u32Mask;
    t = _mul32(_rotl16(t), 0xA27416F5);
    t = _mul32(_rotl16(t), 0xD38396FF);
    state = _mul32(_rotl16(_mul32(_rotl16(t), 0x7C932B89)), 0xBFA49F69);
    acc = (acc + state) & _u32Mask;
  }
  return [swapLast ^ state, swapAcc ^ acc];
}

const List<int> _edgeV2Sha256Initial = [
  0x6A09E667,
  0xBB67AE85,
  0x3C6EF372,
  0xA54FF53A,
  0x510E527F,
  0x9B05688C,
  0x1F83D9AB,
  0x5BE0CD19,
];

const List<int> _edgeV2Sha256State = [
  0xFD9FBEA2,
  0x91243CE7,
  0xBE499094,
  0xCD2E1E0A,
  0x6C006F49,
  0x04BD35AB,
  0xFEB0A7E4,
  0x03EFFBD2,
];

const List<int> _edgeV2Sha256Schedule = [
  0xEB24BF9E,
  0x1558691F,
  0xA0C09EE2,
  0x0CFA32BA,
  0xA622EE8C,
  0xD1DD9491,
  0xC0DD25A0,
  0xF9E70AB6,
  0xF0C31573,
  0x7058CE4E,
  0x7188E606,
  0x00E5AB33,
  0xD258B060,
  0x72766564,
];

const List<int> _edgeV2Sha256RoundConstants = [
  0x428A2F98,
  0x71374491,
  0xB5C0FBCF,
  0xE9B5DBA5,
  0x3956C25B,
  0x59F111F1,
  0x923F82A4,
  0xAB1C5ED5,
  0xD807AA98,
  0x12835B01,
  0x243185BE,
  0x550C7DC3,
  0x72BE5D74,
  0x80DEB1FE,
  0x9BDC06A7,
  0xC19BF174,
  0xE49B69C1,
  0xEFBE4786,
  0x0FC19DC6,
  0x240CA1CC,
  0x2DE92C6F,
  0x4A7484AA,
  0x5CB0A9DC,
  0x76F988DA,
  0x983E5152,
  0xA831C66D,
  0xB00327C8,
  0xBF597FC7,
  0xC6E00BF3,
  0xD5A79147,
  0x06CA6351,
  0x14292967,
  0x27B70A85,
  0x2E1B2138,
  0x4D2C6DFC,
  0x53380D13,
  0x650A7354,
  0x766A0ABB,
  0x81C2C92E,
  0x92722C85,
  0xA2BFE8A1,
  0xA81A664B,
  0xC24B8B70,
  0xC76C51A3,
  0xD192E819,
  0xD6990624,
  0xF40E3585,
  0x106AA070,
  0x19A4C116,
  0x1E376C08,
  0x2748774C,
  0x34B0BCB5,
  0x391C0CB3,
  0x4ED8AA4A,
  0x5B9CCA4F,
  0x682E6FF3,
  0x748F82EE,
  0x78A5636F,
  0x84C87814,
  0x8CC70208,
  0x90BEFFFA,
  0xA4506CEB,
  0xBEF9A3F7,
  0xC67178F2,
];

const int _edgeV2Sha256RoundAdjustment = 0xC9DC06A7;

final List<int> _edgeV2Sha256BlockConstants = [
  ..._edgeV2Sha256RoundConstants.sublist(0, 14),
  _edgeV2Sha256RoundAdjustment,
  ..._edgeV2Sha256RoundConstants.sublist(15),
];

const int _edgeV2Sha256Sigma0Adjustment = 0x059C0B80;
const int _edgeV2Sha256Sigma1Adjustment = 0x000B92C0;

const List<List<int>> _edgeV2Cs64Coefficients = [
  [0xE82E91B1, 0xB32700D0],
  [0x44DE24C6, 0x88DFF51D],
  [0x3BEB65BC, 0x29514038],
  [0xC89C5933, 0xB328CBDF],
  [0x8D1EC211, 0xD405B4D5],
  [0x314EF5D5, 0x26E55F3C],
  [0xE92491B1, 0x607801C6],
  [0xF0A5B9D5, 0x82B2C1FB],
  [0x06064CF3, 0xFA51A3DA],
  [0xDA79FA60, 0x207CC464],
  [0xBED20560, 0x3C3C74F3],
  [0x89F9C9F8, 0xD2D14B61],
  [0x35FA38C6, 0xBB04A2C1],
  [0xCB49E3C6, 0xC5626167],
];

const int _edgeV2Cs64Factor = 0x82893933;
const int _edgeV2Cs64Adjustment0 = 0xF2F90B1A;
const int _edgeV2Cs64Adjustment1 = 0x0B1A0000;

String _edgeMessage({
  required String path,
  required String contentType,
  required String timestamp,
  required String body,
  String? requestId,
}) {
  final headers = <String>[
    'X-Timestamp:$timestamp',
    if (requestId != null) 'X-RequestId:$requestId',
    'Content-Type:$contentType',
    'Path:$path',
  ].join('\r\n');
  return '$headers\r\n\r\n$body';
}

String _buildEdgeSsml(String text, String voice, double speed, double pitch) {
  final rate = ((speed - 0.5) * 200).round().clamp(-100, 100);
  final pitchHz = ((pitch - 1.0) * 50).round().clamp(-50, 50);
  final rateText = rate >= 0 ? '+$rate%' : '$rate%';
  final pitchText = pitchHz >= 0 ? '+${pitchHz}Hz' : '${pitchHz}Hz';
  return '<speak version="1.0" xmlns="http://www.w3.org/2001/10/synthesis" '
      'xmlns:mstts="https://www.w3.org/2001/mstts" xml:lang="zh-CN">'
      '<voice name="${_escapeXml(voice)}">'
      '<prosody rate="$rateText" pitch="$pitchText">'
      '${_escapeXml(text)}'
      '</prosody>'
      '</voice>'
      '</speak>';
}

String _escapeXml(String value) {
  return value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}

List<int> _extractEdgeAudioFrame(List<int> frame) {
  if (frame.length <= 2) return frame;
  final headerLength = (frame[0] << 8) + frame[1];
  final audioStart = headerLength + 2;
  if (headerLength <= 0 || audioStart >= frame.length) return frame;
  final header = utf8.decode(
    frame.sublist(2, audioStart),
    allowMalformed: true,
  );
  if (!header.contains('Path:audio')) return const [];
  return frame.sublist(audioStart);
}
