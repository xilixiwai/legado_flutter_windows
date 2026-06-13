import 'dart:convert';
import 'package:dio/dio.dart';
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
}

class OnlineTtsService {
  static final Dio _dio = Dio();
  static final List<OnlineTtsEngine> _engines = [];

  static List<OnlineTtsEngine> get engines => List.unmodifiable(_engines);

  static void addEngine(OnlineTtsEngine engine) {
    _engines.add(engine);
    LogHelper.info('[在线TTS] 添加引擎: ${engine.name}');
  }

  static void removeEngine(String name) {
    _engines.removeWhere((e) => e.name == name);
    LogHelper.info('[在线TTS] 移除引擎: $name');
  }

  static void clearEngines() {
    _engines.clear();
    LogHelper.info('[在线TTS] 清空引擎');
  }

  static Future<List<int>?> synthesize({
    required String text,
    required String engineName,
    double speed = 1.0,
    double pitch = 1.0,
  }) async {
    final engine = _engines.firstWhere(
      (e) => e.name == engineName,
      orElse: () => throw Exception('引擎不存在: $engineName'),
    );

    LogHelper.info('[在线TTS] 开始合成: engine=$engineName, text=${text.length}字符');

    try {
      final body = _buildRequestBody(engine, text, speed, pitch);
      final options = Options(
        method: engine.method,
        headers: engine.headers,
        responseType: ResponseType.bytes,
      );

      final response = await _dio.request(
        engine.url,
        data: body,
        options: options,
      );

      if (response.statusCode == 200) {
        final audioData = _extractAudioData(response.data, engine.audioPath);
        LogHelper.info('[在线TTS] 合成成功: ${audioData?.length ?? 0} 字节');
        return audioData;
      }

      LogHelper.warning('[在线TTS] 合成失败: status=${response.statusCode}');
      return null;
    } catch (e) {
      LogHelper.error('[在线TTS] 合成异常', error: e);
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
    body = body.replaceAll('{{text}}', text);
    body = body.replaceAll('{{speed}}', speed.toString());
    body = body.replaceAll('{{pitch}}', pitch.toString());
    body = body.replaceAll('{{voice}}', '');

    try {
      return json.decode(body);
    } catch (e) {
      return body;
    }
  }

  static List<int>? _extractAudioData(dynamic data, String? audioPath) {
    if (data is List<int>) {
      return data;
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

  /// 创建 Edge TTS 预设引擎列表
  static List<OnlineTtsEngine> createEdgeTtsPresets(String baseUrl) {
    return [
      OnlineTtsEngine(
        name: 'Edge TTS - 晓晓（女）',
        url: baseUrl,
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        bodyTemplate: '{"text":"{{text}}","voice":"zh-CN-XiaoxiaoNeural","rate":{{speed}},"pitch":{{pitch}}}',
      ),
      OnlineTtsEngine(
        name: 'Edge TTS - 云希（男）',
        url: baseUrl,
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        bodyTemplate: '{"text":"{{text}}","voice":"zh-CN-YunxiNeural","rate":{{speed}},"pitch":{{pitch}}}',
      ),
      OnlineTtsEngine(
        name: 'Edge TTS - 云扬（男）',
        url: baseUrl,
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        bodyTemplate: '{"text":"{{text}}","voice":"zh-CN-YunyangNeural","rate":{{speed}},"pitch":{{pitch}}}',
      ),
      OnlineTtsEngine(
        name: 'Edge TTS - 晓涵（女）',
        url: baseUrl,
        method: 'POST',
        headers: {'Content-Type': 'application/json'},
        bodyTemplate: '{"text":"{{text}}","voice":"zh-CN-XiaohanNeural","rate":{{speed}},"pitch":{{pitch}}}',
      ),
    ];
  }
}
