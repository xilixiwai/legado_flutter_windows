import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart';

import '../data/dao/http_tts_dao.dart';
import '../data/database/app_database.dart';
import '../utils/logger.dart';

class OnlineTtsEngine {
  final String name;
  final String url;
  final String method;
  final Map<String, String> headers;
  final String bodyTemplate;
  final String? audioPath;

  const OnlineTtsEngine({
    required this.name,
    required this.url,
    this.method = 'POST',
    this.headers = const {},
    this.bodyTemplate = '',
    this.audioPath,
  });

  factory OnlineTtsEngine.fromJson(Map<String, dynamic> json) {
    return OnlineTtsEngine(
      name: json['name'] ?? '',
      url: json['url'] ?? '',
      method: json['method'] ?? 'POST',
      headers: Map<String, String>.from(json['headers'] ?? {}),
      bodyTemplate: json['bodyTemplate'] ?? '',
      audioPath: json['audioPath'],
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
      method: variable['method']?.toString() ?? 'POST',
      headers: headers,
      bodyTemplate: data.body ?? '',
      audioPath: variable['audioPath']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'url': url,
      'method': method,
      'headers': headers,
      'bodyTemplate': bodyTemplate,
      'audioPath': audioPath,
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
          'method': method,
          'headers': headers,
          'audioPath': audioPath,
        }),
      ),
    );
  }
}

class OnlineTtsService {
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

  static Future<List<int>?> synthesize({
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
        return audioData;
      }

      LogHelper.warning(
        '[OnlineTTS] Synthesize failed: status=${response.statusCode}',
      );
      return null;
    } catch (e) {
      LogHelper.error('[OnlineTTS] Synthesize error', error: e);
      return null;
    }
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
    body = body.replaceAll('{{voice}}', '');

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

  static List<OnlineTtsEngine> createEdgeTtsPresets(String baseUrl) {
    return [
      OnlineTtsEngine(
        name: 'Edge TTS - 晓晓（女）',
        url: baseUrl,
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        bodyTemplate:
            '{"text":{{textJson}},"voice":"zh-CN-XiaoxiaoNeural","rate":{{speed}},"pitch":{{pitch}}}',
      ),
      OnlineTtsEngine(
        name: 'Edge TTS - 云希（男）',
        url: baseUrl,
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        bodyTemplate:
            '{"text":{{textJson}},"voice":"zh-CN-YunxiNeural","rate":{{speed}},"pitch":{{pitch}}}',
      ),
      OnlineTtsEngine(
        name: 'Edge TTS - 云扬（男）',
        url: baseUrl,
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        bodyTemplate:
            '{"text":{{textJson}},"voice":"zh-CN-YunyangNeural","rate":{{speed}},"pitch":{{pitch}}}',
      ),
      OnlineTtsEngine(
        name: 'Edge TTS - 晓涵（女）',
        url: baseUrl,
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        bodyTemplate:
            '{"text":{{textJson}},"voice":"zh-CN-XiaohanNeural","rate":{{speed}},"pitch":{{pitch}}}',
      ),
    ];
  }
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
