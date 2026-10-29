import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:crypto/crypto.dart';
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
  static const _edgeSecMsGecVersion = '1-$_edgeChromiumFullVersion';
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

String _generateSecMsGec({DateTime? now, Duration? clockSkew}) {
  const windowsEpochOffsetSeconds = 11644473600;
  final currentTime = (now ?? DateTime.now().toUtc()).toUtc().add(
    clockSkew ?? OnlineTtsService._edgeClockSkew,
  );
  final unixSeconds = currentTime.millisecondsSinceEpoch ~/ 1000;
  final roundedSeconds = unixSeconds - unixSeconds % 300;
  final ticks = (roundedSeconds + windowsEpochOffsetSeconds) * 10000000;
  final input = '$ticks${OnlineTtsService._edgeTrustedClientToken}';
  return sha256.convert(ascii.encode(input)).toString().toUpperCase();
}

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
