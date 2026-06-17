import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../model/online_tts_service.dart';
import '../utils/logger.dart';

/// 将 Float32 PCM 数据包装为 WAV 格式（16-bit 单声道）
/// 顶级函数，可在 Isolate 中调用
Uint8List samplesToWav(Float32List samples, int sampleRate) {
  const numChannels = 1;
  const bitsPerSample = 16;
  final blockAlign = numChannels * bitsPerSample ~/ 8;
  final byteRate = sampleRate * blockAlign;
  final dataSize = samples.length * (bitsPerSample ~/ 8);
  final headerSize = 44;

  final buffer = ByteData(headerSize + dataSize);
  int offset = 0;

  void writeString(String s) {
    for (var i = 0; i < s.length; i++) {
      buffer.setUint8(offset++, s.codeUnitAt(i));
    }
  }

  void writeInt32(int v) {
    buffer.setInt32(offset, v, Endian.little);
    offset += 4;
  }

  void writeInt16(int v) {
    buffer.setInt16(offset, v, Endian.little);
    offset += 2;
  }

  writeString('RIFF');
  writeInt32(36 + dataSize);
  writeString('WAVE');
  writeString('fmt ');
  writeInt32(16);
  writeInt16(1);
  writeInt16(numChannels);
  writeInt32(sampleRate);
  writeInt32(byteRate);
  writeInt16(blockAlign);
  writeInt16(bitsPerSample);
  writeString('data');
  writeInt32(dataSize);
  for (final sample in samples) {
    final clamped = sample.clamp(-1.0, 1.0);
    final intVal = (clamped * 32767).round().clamp(-32768, 32767);
    writeInt16(intVal);
  }

  return buffer.buffer.asUint8List();
}

/// Isolate 入口：在独立 Isolate 中合成一批音频
/// 每次调用会创建短生命周期的 OfflineTts 实例（加载模型约 2s）
Future<List<Uint8List>?> generateBatchInIsolate(Map<String, dynamic> params) async {
  initBindings();

  final modelDir = params['modelDir'] as String;
  final sid = params['sid'] as int;
  final texts = (params['texts'] as List<dynamic>).cast<String>();

  String modelFile;
  if (File('$modelDir/model.int8.onnx').existsSync()) {
    modelFile = '$modelDir/model.int8.onnx';
  } else if (File('$modelDir/model.onnx').existsSync()) {
    modelFile = '$modelDir/model.onnx';
  } else {
    LogHelper.error('[TTS-Isolate] 未找到 ONNX 模型文件');
    return null;
  }

  try {
    final config = OfflineTtsConfig(
      model: OfflineTtsModelConfig(
        kokoro: OfflineTtsKokoroModelConfig(
          model: modelFile,
          voices: '$modelDir/voices.bin',
          tokens: '$modelDir/tokens.txt',
          lexicon: '$modelDir/lexicon-us-en.txt,$modelDir/lexicon-zh.txt',
          dataDir: '$modelDir/espeak-ng-data',
          dictDir: '$modelDir/dict',
        ),
        numThreads: 2,
        debug: false,
        provider: 'cpu',
      ),
    );
    final tts = OfflineTts(config);

    final results = <Uint8List>[];
    for (int i = 0; i < texts.length; i++) {
      final audio = tts.generate(
        text: texts[i],
        sid: sid,
        speed: 1.0,
      );
      if (audio.samples.isNotEmpty) {
        results.add(samplesToWav(audio.samples, audio.sampleRate));
      }
    }
    LogHelper.info('[TTS-Isolate] 批合成完成: ${results.length}/${texts.length} 个音频');
    return results;
  } catch (e) {
    LogHelper.error('[TTS-Isolate] 批合成异常: $e');
    return null;
  }
}

/// 流式合成 Isolate 入口：长驻进程，模型只加载一次
/// 通过 SendPort 接收合成请求，逐句合成后立即回传 WAV
Future<void> streamingSynthEntry(SendPort mainSendPort) async {
  initBindings();

  // 等待主线程发来配置参数
  final initPort = ReceivePort();
  mainSendPort.send(initPort.sendPort);
  final initMsg = await initPort.first as Map<String, dynamic>;

  final modelDir = initMsg['modelDir'] as String;
  final sid = initMsg['sid'] as int;
  final texts = (initMsg['texts'] as List<dynamic>).cast<String>();
  final startIndex = initMsg['startIndex'] as int;

  // 模型配置（同 generateBatchInIsolate）
  String modelFile;
  if (File('$modelDir/model.int8.onnx').existsSync()) {
    modelFile = '$modelDir/model.int8.onnx';
  } else if (File('$modelDir/model.onnx').existsSync()) {
    modelFile = '$modelDir/model.onnx';
  } else {
    mainSendPort.send({'type': 'error', 'message': '模型文件不存在'});
    return;
  }

  try {
    final config = OfflineTtsConfig(
      model: OfflineTtsModelConfig(
        kokoro: OfflineTtsKokoroModelConfig(
          model: modelFile,
          voices: '$modelDir/voices.bin',
          tokens: '$modelDir/tokens.txt',
          lexicon: '$modelDir/lexicon-us-en.txt,$modelDir/lexicon-zh.txt',
          dataDir: '$modelDir/espeak-ng-data',
          dictDir: '$modelDir/dict',
        ),
        numThreads: 2,
        debug: false,
        provider: 'cpu',
      ),
    );
    final tts = OfflineTts(config);

    // 通知主线程模型已加载完毕
    mainSendPort.send({'type': 'ready'});

    // 逐句合成，每句合成立即回传
    for (int i = 0; i < texts.length; i++) {
      final audio = tts.generate(
        text: texts[i],
        sid: sid,
        speed: 1.0,
      );
      if (audio.samples.isNotEmpty) {
        final wav = samplesToWav(audio.samples, audio.sampleRate);
        mainSendPort.send({
          'type': 'wav',
          'data': wav,
          'index': startIndex + i,
        });
      }
    }
    mainSendPort.send({'type': 'done'});
  } catch (e) {
    mainSendPort.send({'type': 'error', 'message': e.toString()});
  }
}

enum TtsEngineMode { local, localHq, online }

enum TtsState { playing, paused, stopped }

class TtsProvider extends ChangeNotifier {
  static const _kPrefModelPath = 'tts_offline_hq_model_path';
  static const _kPrefSid = 'tts_offline_hq_sid';

  final FlutterTts _tts = FlutterTts();

  static bool _sherpaOnnxInitialized = false;

  TtsState _state = TtsState.stopped;
  double _speechRate = 0.5;
  double _pitch = 1.0;
  double _volume = 1.0;
  String _language = 'zh-CN';
  List<String> _availableLanguages = [];
  List<Map<String, dynamic>> _availableVoices = [];
  Map<String, dynamic>? _selectedVoice;
  bool _voicesLoaded = false;

  // === 在线模式 ===
  TtsEngineMode _engineMode = TtsEngineMode.local;
  String? _currentOnlineEngine;
  OnlineTtsEngine? _currentOnlineEngineConfig;
  AudioPlayer? _audioPlayer;

  // === 本地高质模式 (sherpa_onnx) ===
  bool _offlineHqReady = false;
  String? _offlineHqModelPath;
  int _selectedOfflineSid = 0;
  int _speakGeneration = 0;
  Completer<void>? _sentenceCompleter;
  Completer<void>? _pauseCompleter;

  int _currentSentenceIndex = 0;
  int _validSentenceCount = 0; // 有效句子数量（过滤空行后）
  int _validIndicesLength = 0; // validIndices 长度，用于 skipPrevious clamp
  List<String> _sentences = [];
  List<Uint8List?> _preGeneratedWavs = [];
  bool _ttsCompletedNaturally = false;
  bool _isPreparing = false;
  bool _isSpeaking = false;
  String? _lastSpokenText;
  DateTime? _lastSpeakTime;
  StreamSubscription? _playerCompleteSub;
  Isolate? _synthIsolate;

  TtsState get state => _state;
  double get speechRate => _speechRate;
  double get pitch => _pitch;
  double get volume => _volume;
  String get language => _language;
  List<String> get availableLanguages => _availableLanguages;
  List<Map<String, dynamic>> get availableVoices => _availableVoices;
  Map<String, dynamic>? get selectedVoice => _selectedVoice;
  int get currentSentenceIndex => _currentSentenceIndex;
  List<String> get sentences => _sentences;
  bool get isPlaying => _state == TtsState.playing;
  bool get isPaused => _state == TtsState.paused;

  TtsEngineMode get engineMode => _engineMode;
  String? get currentOnlineEngine => _currentOnlineEngine;

  bool get offlineHqReady => _offlineHqReady;
  String? get offlineHqModelPath => _offlineHqModelPath;
  int get selectedOfflineSid => _selectedOfflineSid;

  set selectedOfflineSid(int sid) {
    if (_selectedOfflineSid == sid) return;
    _selectedOfflineSid = sid;
    // 持久化 SID，下次启动自动恢复
    SharedPreferences.getInstance().then((prefs) {
      prefs.setInt(_kPrefSid, sid);
    });
    // 正在播放时自动以新语音重新开始
    if (_engineMode == TtsEngineMode.localHq && _state == TtsState.playing) {
      _ttsCompletedNaturally = false;
      _isPreparing = false;
      // 打断当前合成/播放循环
      if (_sentenceCompleter != null && !_sentenceCompleter!.isCompleted) {
        _sentenceCompleter!.complete();
      }
      if (_pauseCompleter != null && !_pauseCompleter!.isCompleted) {
        _pauseCompleter!.complete();
      }
      // 用新语音重新朗读当前内容
      if (_lastSpokenText != null && _lastSpokenText!.isNotEmpty) {
        Future.delayed(const Duration(milliseconds: 100), () {
          speakText(_lastSpokenText!);
        });
      }
    }
    notifyListeners();
  }

  bool get ttsCompletedNaturally => _ttsCompletedNaturally;
  bool get isPreparing => _isPreparing;

  bool get hasVoicesLoaded => _voicesLoaded;

  TtsProvider() {
    LogHelper.info('[TTS] TtsProvider 创建');
    _initTts();
    _loadPersistedModelPath();
    _loadPersistedSid();
  }

  Future<void> _loadPersistedModelPath() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedPath = prefs.getString(_kPrefModelPath);
      if (savedPath != null && savedPath.isNotEmpty) {
        LogHelper.info('[TTS] 自动加载持久化模型路径: $savedPath');
        await initOfflineHqTts(savedPath);
      }
    } catch (e) {
      LogHelper.warning('[TTS] 加载持久化路径失败: $e');
    }
  }

  Future<void> _loadPersistedSid() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedSid = prefs.getInt(_kPrefSid);
      if (savedSid != null) {
        _selectedOfflineSid = savedSid;
        LogHelper.info('[TTS] 恢复持久化 SID: $savedSid');
      }
    } catch (e) {
      LogHelper.warning('[TTS] 加载持久化 SID 失败: $e');
    }
  }

  Future<void> _initTts() async {
    LogHelper.info('[TTS] 开始初始化...');
    try {
      _tts.setStartHandler(() {
        LogHelper.debug('[TTS] 开始播放回调');
        _state = TtsState.playing;
        notifyListeners();
      });

      _tts.setCompletionHandler(() {
        // 非系统语音模式下不推进，防止污染 localHq/online 的循环变量
        if (_engineMode != TtsEngineMode.local) return;

        final duration = _lastSpeakTime != null
            ? DateTime.now().difference(_lastSpeakTime!).inMilliseconds
            : 0;
        LogHelper.debug('[TTS] 播放完成回调, 耗时: ${duration}ms, 当前索引: $_currentSentenceIndex');

        _currentSentenceIndex++;
        if (_currentSentenceIndex < _sentences.length) {
          LogHelper.debug('[TTS] 继续播放下一句: $_currentSentenceIndex/${_sentences.length}');
          _speakCurrentSentence();
        } else {
          LogHelper.info('[TTS] 所有句子播放完毕');
          _state = TtsState.stopped;
          notifyListeners();
        }
      });

      _tts.setPauseHandler(() {
        LogHelper.debug('[TTS] 暂停回调');
        _state = TtsState.paused;
        notifyListeners();
      });

      _tts.setContinueHandler(() {
        LogHelper.debug('[TTS] 继续播放回调');
        _state = TtsState.playing;
        notifyListeners();
      });

      _tts.setErrorHandler((msg) {
        LogHelper.error('[TTS] 错误回调: $msg');
        LogHelper.error('[TTS] 当前状态: state=$_state, index=$_currentSentenceIndex, sentences=${_sentences.length}');
        _state = TtsState.stopped;
        notifyListeners();
      });

      _tts.setCancelHandler(() {
        LogHelper.debug('[TTS] 取消回调');
        _state = TtsState.stopped;
        notifyListeners();
      });

      LogHelper.debug('[TTS] 获取可用语言...');
      _availableLanguages = ((await _tts.getLanguages) as List)
          .map((e) => e.toString())
          .toList();
      LogHelper.debug('[TTS] 可用语言: ${_availableLanguages.length} 个');

      LogHelper.debug('[TTS] 设置语言: $_language');
      await _tts.setLanguage(_language);

      LogHelper.debug('[TTS] 设置语速: $_speechRate');
      await _tts.setSpeechRate(_speechRate);

      LogHelper.debug('[TTS] 设置音调: $_pitch');
      await _tts.setPitch(_pitch);

      LogHelper.debug('[TTS] 设置音量: $_volume');
      await _tts.setVolume(_volume);

      LogHelper.info('[TTS] 初始化完成');

      // 加载可用语音
      await loadVoices();
      // 如果有可用语音，默认选中第一个
      if (_availableVoices.isNotEmpty) {
        await setVoice(_availableVoices.first);
      }
    } catch (e, stackTrace) {
      LogHelper.error('[TTS] 初始化失败', error: e, stackTrace: stackTrace);
    }
  }

  /// 切换 TTS 引擎模式
  Future<void> setEngineMode(TtsEngineMode mode, {String? engineName}) async {
    LogHelper.info('[TTS] setEngineMode: ${mode.toString()}');
    _ttsCompletedNaturally = false;

    // 记录切换前的播放状态，用于自动重启
    final wasPlaying = _state == TtsState.playing || _state == TtsState.paused;
    final lastText = _lastSpokenText;

    // 安全停止 AudioPlayer（不与 flutter_tts 交互，不会 native 崩溃）
    if (_audioPlayer != null) {
      try {
        await _audioPlayer!.stop();
      } catch (_) {}
    }

    // 不再清空 _sentences，仅设状态为 stopped
    // flutter_tts 的完成回调仍会触发，但 _speakCurrentSentence 中会检查状态后提前返回
    if (_sentenceCompleter != null && !_sentenceCompleter!.isCompleted) {
      _sentenceCompleter!.complete(); // 打断本地高质播放循环
    }
    // 如果 _speakLocalHq 处于暂停等待中，也打断
    if (_pauseCompleter != null && !_pauseCompleter!.isCompleted) {
      _pauseCompleter!.complete();
    }
    _state = TtsState.stopped;

    _engineMode = mode;
    if (mode == TtsEngineMode.online && engineName != null) {
      _currentOnlineEngine = engineName;
      try {
        _currentOnlineEngineConfig = OnlineTtsService.engines.firstWhere(
          (e) => e.name == engineName,
        );
      } catch (_) {
        _currentOnlineEngineConfig = null;
      }
    } else if (mode == TtsEngineMode.localHq) {
      if (!_offlineHqReady) {
        LogHelper.warning('[TTS] 本地高质引擎未初始化');
      }
    }
    notifyListeners();

    // 自动重启：切换前正在播放则用新引擎继续
    if (wasPlaying && lastText != null && lastText.isNotEmpty) {
      await Future.delayed(const Duration(milliseconds: 100));
      LogHelper.info('[TTS] 引擎切换后自动重启朗读');
      speakText(lastText); // 异步，不 await
    }
  }

  /// 获取可用在线引擎列表
  List<String> getAvailableOnlineEngines() {
    return OnlineTtsService.engines.map((e) => e.name).toList();
  }

  /// 初始化本地高质 TTS (sherpa_onnx + Kokoro)
  Future<void> initOfflineHqTts(String modelDir) async {
    LogHelper.info('[TTS] 初始化 sherpa_onnx KOKORO, 模型目录: $modelDir');

    // 初始化原生库（仅首次调用有效）
    if (!TtsProvider._sherpaOnnxInitialized) {
      initBindings();
      TtsProvider._sherpaOnnxInitialized = true;
      LogHelper.debug('[TTS] sherpa_onnx 原生库已初始化');
    }

    // 检查所有必需文件
    final requiredFiles = [
      '$modelDir/voices.bin',
      '$modelDir/tokens.txt',
      '$modelDir/lexicon-us-en.txt',
      '$modelDir/lexicon-zh.txt',
      '$modelDir/espeak-ng-data',
      '$modelDir/dict',
    ];

    for (final filePath in requiredFiles) {
      if (FileSystemEntity.typeSync(filePath) == FileSystemEntityType.notFound) {
        LogHelper.error('[TTS] 文件不存在: $filePath');
        _offlineHqReady = false;
        notifyListeners();
        return;
      }
    }

    // 自动检测 ONNX 模型文件名（int8 版本是 model.int8.onnx）
    String modelFile;
    if (File('$modelDir/model.int8.onnx').existsSync()) {
      modelFile = '$modelDir/model.int8.onnx';
    } else if (File('$modelDir/model.onnx').existsSync()) {
      modelFile = '$modelDir/model.onnx';
    } else {
      LogHelper.error('[TTS] 未找到 ONNX 模型文件 (model.onnx / model.int8.onnx)');
      _offlineHqReady = false;
      notifyListeners();
      return;
    }
    LogHelper.info('[TTS] 使用模型文件: $modelFile');

    _offlineHqModelPath = modelDir;
    _offlineHqReady = true;
    // 保存到持久化存储，App 重启后自动加载
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString(_kPrefModelPath, modelDir);
      LogHelper.info('[TTS] 模型路径已保存到持久化存储');
    });
    LogHelper.info('[TTS] sherpa_onnx KOKORO 准备就绪（文件验证通过）');
    notifyListeners();
  }



  Future<void> speak(String text) async {
    LogHelper.info('[TTS] speak() 被调用, 文本长度: ${text.length}');
    LogHelper.info('[TTS] 当前引擎模式: $_engineMode');

    if (text.isEmpty) {
      LogHelper.warning('[TTS] 文本为空，跳过朗读');
      return;
    }

    if (_engineMode == TtsEngineMode.online) {
      await _speakOnline(text);
    } else if (_engineMode == TtsEngineMode.localHq) {
      await _speakLocalHq(text);
    } else {
      // 本地系统模式
      _sentences = _splitSentences(text);
      _currentSentenceIndex = 0;
      // 必须先设置 playing 状态，否则 _speakCurrentSentence 的开头守卫会直接返回
      _state = TtsState.playing;
      notifyListeners();
      await _speakCurrentSentence();
    }
  }

  /// 在线模式：HTTP 合成音频 → AudioPlayer 播放
  Future<void> _speakOnline(String text) async {
    if (_currentOnlineEngineConfig == null) {
      LogHelper.error('[TTS] 在线模式：未选择引擎');
      _state = TtsState.stopped;
      notifyListeners();
      return;
    }

    _state = TtsState.playing;
    notifyListeners();

    try {
      final audioBytes = await OnlineTtsService.synthesize(
        text: text,
        engineName: _currentOnlineEngine!,
        speed: _speechRate,
        pitch: _pitch,
      );

      if (audioBytes == null || audioBytes.isEmpty) {
        LogHelper.error('[TTS] 在线模式：合成返回空数据');
        _state = TtsState.stopped;
        notifyListeners();
        return;
      }

      _audioPlayer ??= AudioPlayer();

      await _audioPlayer!.stop();
      await _audioPlayer!.setSource(BytesSource(Uint8List.fromList(audioBytes)));

      // 单次全局监听器，避免累积
      await _playerCompleteSub?.cancel();
      _playerCompleteSub = _audioPlayer!.onPlayerComplete.listen((_) {
        LogHelper.debug('[TTS] 在线模式：播放完成');
        if (_state != TtsState.stopped) {
          _state = TtsState.stopped;
          notifyListeners();
        }
      });

      await _audioPlayer!.resume();
    } catch (e, stackTrace) {
      LogHelper.error('[TTS] 在线模式播放失败', error: e, stackTrace: stackTrace);
      _state = TtsState.stopped;
      notifyListeners();
    }
  }

  /// 本地高质模式：流式合成 → 逐句播放 + 前置缓冲
  Future<void> _speakLocalHq(String text) async {
    if (!_offlineHqReady) {
      LogHelper.error('[TTS] 本地高质引擎未就绪');
      _state = TtsState.stopped;
      notifyListeners();
      return;
    }

    final myGen = ++_speakGeneration;
    final totalStopwatch = Stopwatch()..start();
    _ttsCompletedNaturally = false;
    _sentences = _splitSentences(text)
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    _currentSentenceIndex = 0;
    // 前置缓冲：使用可空列表，null = 未合成，播完不清除
    _preGeneratedWavs = List<Uint8List?>.filled(_sentences.length, null);

    if (_sentences.isEmpty) {
      LogHelper.warning('[TTS] 没有可朗读的句子');
      _state = TtsState.stopped;
      notifyListeners();
      return;
    }

    LogHelper.info('[TTS] 开始本地高质朗读（流式）, 共 ${_sentences.length} 句');
    _isPreparing = true;
    _state = TtsState.playing;
    notifyListeners();
    await Future.delayed(const Duration(milliseconds: 50));

    _audioPlayer ??= AudioPlayer();
    int totalPlayed = 0;
    bool isolateErrored = false;
    bool streamingFinished = false;

    // === 收集有效文本（去除空白/不可见字符） ===
    final validTexts = <String>[];
    final validIndices = <int>[];
    for (int i = 0; i < _sentences.length; i++) {
      final clean = _sentences[i].replaceAll(
        RegExp(r'[^ -~　-〿一-鿿＀-￯]'),
        '',
      );
      if (clean.trim().isNotEmpty) {
        validTexts.add(clean);
        validIndices.add(i);
      }
    }

    if (validTexts.isEmpty) {
      LogHelper.warning('[TTS] 没有可朗读的句子（清洗后为空）');
      _state = TtsState.stopped;
      notifyListeners();
      return;
    }

    _validSentenceCount = validTexts.length;
    _validIndicesLength = validIndices.length;

    // === 启动长驻流式合成 Isolate ===
    final receivePort = ReceivePort();
    Isolate? synthIsolate;
    try {
      synthIsolate = await Isolate.spawn(
        streamingSynthEntry,
        receivePort.sendPort,
      );
      _synthIsolate = synthIsolate;
    } catch (e) {
      LogHelper.error('[TTS] 启动流式 Isolate 失败: $e');
      _state = TtsState.stopped;
      notifyListeners();
      return;
    }

    // 单次 listen 处理所有消息：握手 → ready → WAV 流
    final workerReady = Completer<SendPort>();
    final modelReady = Completer<void>();

    late StreamSubscription<dynamic> recvSub;
    try {
      recvSub = receivePort.listen((message) {
        // 握手消息：Isolate 内部 SendPort
        if (message is SendPort) {
          workerReady.complete(message);
          return;
        }
        if (message is! Map) return;
        final type = message['type'] as String?;

        // 模型就绪/错误信号（仅在 modelReady 未完成时处理）
        if (!modelReady.isCompleted) {
          if (type == 'ready') {
            modelReady.complete();
          } else if (type == 'error') {
            isolateErrored = true;
            modelReady.complete();
          }
          return;
        }

        // 流式 WAV / 结束 / 错误
        if (type == 'wav') {
          final idx = message['index'] as int; // validTexts 中的连续索引
          final wav = message['data'] as Uint8List;
          // 用 validIndices 将连续索引映射回原始句子索引
          if (idx >= 0 && idx < validIndices.length) {
            final sentenceIdx = validIndices[idx];
            if (sentenceIdx >= 0 && sentenceIdx < _preGeneratedWavs.length) {
              _preGeneratedWavs[sentenceIdx] = wav;
            }
          }
        } else if (type == 'done') {
          streamingFinished = true;
        } else if (type == 'error') {
          LogHelper.error('[TTS] 流式合成错误: ${message['message']}');
          isolateErrored = true;
          streamingFinished = true;
        }
      });

      // 等待 Isolate 内部 SendPort
      final workerSendPort = await workerReady.future;
      if (isolateErrored) {
        _state = TtsState.stopped;
        notifyListeners();
        return;
      }

      // 发送合成参数
      workerSendPort.send({
        'modelDir': _offlineHqModelPath,
        'sid': _selectedOfflineSid,
        'texts': validTexts,
        'startIndex': 0,
      });

      // 等待模型加载完成
      await modelReady.future;
      if (isolateErrored) {
        _state = TtsState.stopped;
        notifyListeners();
        return;
      }
      LogHelper.info('[TTS] 流式 Isolate 模型加载完成');

      // === 流式接收 + 播放循环 ===
      _isPreparing = false;
      notifyListeners();

      _currentSentenceIndex = 0;

      // 播放循环：逐句播放，从缓冲读取，每句播放完不清除
      while (_currentSentenceIndex < validIndices.length && _state != TtsState.stopped) {
        final sentenceIndex = validIndices[_currentSentenceIndex];
        // 等待该句就绪（加越界检查防止 _preGeneratedWavs 被意外清空时崩溃）
        while (sentenceIndex < _preGeneratedWavs.length && _preGeneratedWavs[sentenceIndex] == null) {
          if (isolateErrored || (streamingFinished && sentenceIndex < _preGeneratedWavs.length && _preGeneratedWavs[sentenceIndex] == null)) {
            // Isolate 挂了或全部完成但该句为 null → 结束
            break;
          }
          await Future.delayed(const Duration(milliseconds: 30));
        }
        if (isolateErrored) break;
        if (sentenceIndex >= _preGeneratedWavs.length) break;

        final wav = _preGeneratedWavs[sentenceIndex]!;
        if (!await _playSentence(wav, _currentSentenceIndex)) break;
        totalPlayed++;
        _currentSentenceIndex++;
      }
    } catch (e) {
      LogHelper.error('[TTS] 流式合成异常: $e');
      _state = TtsState.stopped;
      notifyListeners();
    } finally {
      try { await recvSub.cancel(); } catch (_) {}
      try { synthIsolate.kill(priority: Isolate.immediate); } catch (_) {}
      _synthIsolate = null;
      totalStopwatch.stop();
    }

    // 代际检查（防竞态）
    if (myGen != _speakGeneration) {
      _ttsCompletedNaturally = false;
      return;
    }
    if (_state != TtsState.stopped) {
      _ttsCompletedNaturally = true;
      _state = TtsState.stopped;
      notifyListeners();
    }
    LogHelper.info('[TTS] 流式本地高质完成, '
        '总耗时: ${totalStopwatch.elapsedMilliseconds}ms, '
        '播放: $totalPlayed 句');
  }

  /// 播放单个句子（带 Completer + 暂停等待）
  Future<bool> _playSentence(Uint8List wav, int index) async {
    if (_state == TtsState.stopped) return false;

    _currentSentenceIndex = index;
    _sentenceCompleter = Completer<void>();

    // 单次全局监听器：取消旧订阅再创建新订阅，避免累积
    await _playerCompleteSub?.cancel();
    _playerCompleteSub = _audioPlayer!.onPlayerComplete.listen((_) {
      if (!_sentenceCompleter!.isCompleted) _sentenceCompleter!.complete();
    });

    try {
      await _audioPlayer!.stop();
      await _audioPlayer!.setSource(BytesSource(wav));
      _state = TtsState.playing;
      notifyListeners();
      await _audioPlayer!.resume();
    } catch (e) {
      LogHelper.error('[TTS] _playSentence 音频操作异常: $e');
      if (!_sentenceCompleter!.isCompleted) _sentenceCompleter!.complete();
      return false;
    }

    await _sentenceCompleter!.future;

    // 暂停状态：等待恢复后再播下一句
    if (_state == TtsState.paused) {
      _pauseCompleter = Completer<void>();
      await _pauseCompleter!.future;
      _pauseCompleter = null;
    }
    return _state != TtsState.stopped;
  }

  Future<void> _speakCurrentSentence() async {
    // 引擎模式守卫：非系统语音模式下跳过，防止 flutter_tts 完成回调跨模式穿透
    if (_engineMode != TtsEngineMode.local) {
      LogHelper.debug('[TTS] _speakCurrentSentence 跳过（非系统语音模式）');
      return;
    }
    // 如果已被 setEngineMode/stop 停止，提前返回
    if (_state == TtsState.stopped) {
      LogHelper.debug('[TTS] _speakCurrentSentence 被中断（已停止）');
      return;
    }

    LogHelper.debug('[TTS] _speakCurrentSentence() 被调用, index=$_currentSentenceIndex, total=${_sentences.length}');

    if (_currentSentenceIndex >= _sentences.length) {
      LogHelper.info('[TTS] 索引越界，停止播放');
      _state = TtsState.stopped;
      notifyListeners();
      return;
    }

    final sentence = _sentences[_currentSentenceIndex];
    LogHelper.debug('[TTS] 朗读句子 $_currentSentenceIndex/${_sentences.length}: ${sentence.length > 100 ? '${sentence.substring(0, 100)}...' : sentence}');

    _lastSpeakTime = DateTime.now();
    try {
      final result = await _tts.speak(sentence);
      LogHelper.debug('[TTS] speak() 返回结果: $result');
    } catch (e, stackTrace) {
      LogHelper.error('[TTS] speak() 调用失败', error: e, stackTrace: stackTrace);
      _state = TtsState.stopped;
      notifyListeners();
    }
  }

  Future<void> pause() async {
    LogHelper.info('[TTS] pause() 被调用, 当前状态: $_state');
    try {
      if (_audioPlayer != null) {
        // 本地高质和在线模式都走 AudioPlayer
        await _audioPlayer!.pause();
      } else {
        await _tts.pause();
      }
      _state = TtsState.paused;
      // 完成句子 completer，让 _speakLocalHq 播放循环退出等待，
      // 否则 onPlayerComplete 不会触发导致死锁
      if (_sentenceCompleter != null && !_sentenceCompleter!.isCompleted) {
        _sentenceCompleter!.complete();
      }
      notifyListeners();
    } catch (e) {
      LogHelper.error('[TTS] 暂停失败', error: e);
    }
  }

  Future<void> resume() async {
    LogHelper.info('[TTS] resume() 被调用');
    try {
      if (_audioPlayer != null) {
        await _audioPlayer!.resume();
        _state = TtsState.playing;
        // 让 _speakLocalHq 暂停等待的循环继续
        if (_pauseCompleter != null && !_pauseCompleter!.isCompleted) {
          _pauseCompleter!.complete();
        }
      } else {
        if (_currentSentenceIndex < _sentences.length) {
          await _tts.speak(_sentences[_currentSentenceIndex]);
          _state = TtsState.playing;
        } else {
          LogHelper.warning('[TTS] 无法恢复: 索引越界');
        }
      }
      notifyListeners();
    } catch (e) {
      LogHelper.error('[TTS] 恢复播放失败', error: e);
    }
  }

  Future<void> stop() async {
    LogHelper.info('[TTS] stop() 被调用, 当前状态: $_state');
    _ttsCompletedNaturally = false;
    _isPreparing = false;
    try {
      if (_audioPlayer != null) {
        await _audioPlayer!.stop();
      }
      // 只在系统语音模式下调用 flutter_tts，避免 localHq/online 时多余
      // native 调用导致 Windows 崩溃
      if (_engineMode == TtsEngineMode.local) {
        await _tts.stop();
      }
      _state = TtsState.stopped;
      _currentSentenceIndex = 0;
      // 不再清空 _preGeneratedWavs，避免与流式管道异步读取产生竞态
      // 打断本地高质的逐句播放循环
      if (_sentenceCompleter != null && !_sentenceCompleter!.isCompleted) {
        _sentenceCompleter!.complete();
      }
      // 如果 _speakLocalHq 处于暂停等待中，也打断
      if (_pauseCompleter != null && !_pauseCompleter!.isCompleted) {
        _pauseCompleter!.complete();
      }
      notifyListeners();
    } catch (e) {
      LogHelper.error('[TTS] 停止失败', error: e);
    }
  }

  /// 取消/停止：准备中时只打断合成不隐藏控制栏，播放中时同 stop()
  void cancelOrStop({required bool isPreparing}) {
    if (isPreparing && _engineMode == TtsEngineMode.localHq) {
      // 取消合成：保持 bar 可见，只打断循环
      _isPreparing = false;
      if (_sentenceCompleter != null && !_sentenceCompleter!.isCompleted) {
        _sentenceCompleter!.complete();
      }
      if (_pauseCompleter != null && !_pauseCompleter!.isCompleted) {
        _pauseCompleter!.complete();
      }
      // 不设 _state = stopped → bar 保持显示
      // 下次点播放时 speakText 会正常启动
      notifyListeners();
    } else {
      stop();
    }
  }

  Future<void> skipNext() async {
    if (_engineMode == TtsEngineMode.online) return;
    LogHelper.info('[TTS] skipNext() 被调用, index=$_currentSentenceIndex, validTotal=$_validSentenceCount');
    if (_engineMode == TtsEngineMode.localHq) {
      if (_validSentenceCount > 0 && _currentSentenceIndex < _validSentenceCount - 1) {
        _audioPlayer?.stop();
        if (_sentenceCompleter != null && !_sentenceCompleter!.isCompleted) {
          _sentenceCompleter!.complete();
        }
      } else {
        LogHelper.debug('[TTS] 已是最后一句');
      }
    } else {
      if (_currentSentenceIndex < _sentences.length - 1) {
        try {
          await _tts.stop();
          _currentSentenceIndex++;
          LogHelper.debug('[TTS] 跳转到下一句: $_currentSentenceIndex');
          await _speakCurrentSentence();
        } catch (e) {
          LogHelper.error('[TTS] skipNext 失败', error: e);
        }
      } else {
        LogHelper.debug('[TTS] 已是最后一句');
      }
    }
  }

  Future<void> skipPrevious() async {
    if (_engineMode == TtsEngineMode.online) return;
    LogHelper.info('[TTS] skipPrevious() 被调用, index=$_currentSentenceIndex');
    if (_engineMode == TtsEngineMode.localHq) {
      if (_currentSentenceIndex > 0) {
        _audioPlayer?.stop();
        if (_sentenceCompleter != null && !_sentenceCompleter!.isCompleted) {
          _sentenceCompleter!.complete();
        }
        // completer 完成后 while 循环会执行 i++，所以减 2 才能回到上一句
        // 但要确保不会变成负数
        _currentSentenceIndex = (_currentSentenceIndex - 2).clamp(0, _validIndicesLength - 1);
        LogHelper.debug('[TTS] 跳转到上一句: $_currentSentenceIndex');
      } else {
        LogHelper.debug('[TTS] 已是第一句');
      }
    } else {
      if (_currentSentenceIndex > 0) {
        try {
          await _tts.stop();
          _currentSentenceIndex--;
          LogHelper.debug('[TTS] 跳转到上一句: $_currentSentenceIndex');
          await _speakCurrentSentence();
        } catch (e) {
          LogHelper.error('[TTS] skipPrevious 失败', error: e);
        }
      } else {
        LogHelper.debug('[TTS] 已是第一句');
      }
    }
  }

  Future<void> setSpeechRate(double rate) async {
    final newRate = rate.clamp(0.0, 1.0);
    LogHelper.debug('[TTS] setSpeechRate: $_speechRate -> $newRate');
    _speechRate = newRate;
    try {
      await _tts.setSpeechRate(_speechRate);
      notifyListeners();
    } catch (e) {
      LogHelper.error('[TTS] 设置语速失败', error: e);
    }
  }

  Future<void> setPitch(double pitch) async {
    final newPitch = pitch.clamp(0.5, 2.0);
    LogHelper.debug('[TTS] setPitch: $_pitch -> $newPitch');
    _pitch = newPitch;
    try {
      await _tts.setPitch(_pitch);
      notifyListeners();
    } catch (e) {
      LogHelper.error('[TTS] 设置音调失败', error: e);
    }
  }

  Future<void> setVolume(double vol) async {
    final newVolume = vol.clamp(0.0, 1.0);
    LogHelper.debug('[TTS] setVolume: $_volume -> $newVolume');
    _volume = newVolume;
    try {
      await _tts.setVolume(_volume);
      notifyListeners();
    } catch (e) {
      LogHelper.error('[TTS] 设置音量失败', error: e);
    }
  }

  Future<void> setLanguage(String lang) async {
    LogHelper.debug('[TTS] setLanguage: $_language -> $lang');
    _language = lang;
    try {
      await _tts.setLanguage(_language);
      notifyListeners();
    } catch (e) {
      LogHelper.error('[TTS] 设置语言失败', error: e);
    }
  }

  /// 加载系统可用语音列表
  Future<void> loadVoices() async {
    if (_voicesLoaded) return;
    try {
      final voices = await _tts.getVoices;
      if (voices is List) {
        _availableVoices = voices.map((v) {
          if (v is Map) {
            return Map<String, dynamic>.from(v);
          }
          return <String, dynamic>{};
        }).where((v) => v.isNotEmpty).toList();
        LogHelper.info('[TTS] 可用语音: ${_availableVoices.length} 个');
        final voiceBatch = BatchLogger('TTS');
        for (final v in _availableVoices) {
          voiceBatch.add('语音: ${v['name']} / ${v['locale']}');
        }
        voiceBatch.finish('共 ${_availableVoices.length} 个语音');
      }
      _voicesLoaded = true;
      notifyListeners();
    } catch (e) {
      LogHelper.error('[TTS] 加载语音列表失败', error: e);
    }
  }

  /// 设置语音
  Future<void> setVoice(Map<String, dynamic>? voice) async {
    if (voice == null) return;
    LogHelper.info('[TTS] 设置语音: ${voice['name']} / ${voice['locale']}');
    _selectedVoice = voice;
    try {
      await _tts.setVoice(Map<String, String>.from(voice));
      notifyListeners();
    } catch (e) {
      LogHelper.error('[TTS] 设置语音失败', error: e);
    }
  }

  /// 朗读一段文本（自动分割句子）
  Future<void> speakText(String text) async {
    _lastSpokenText = text; // 保存用于引擎切换后自动重启
    // 防止按钮快速点击导致的重入
    if (_isSpeaking) {
      LogHelper.warning('[TTS] 正在朗读中，先停止');
      await stop();
      await Future.delayed(const Duration(milliseconds: 200));
    }
    _isSpeaking = true;

    try {
      await stop();
      await speak(text);
    } finally {
      _isSpeaking = false;
    }
  }

  List<String> _splitSentences(String text) {
    LogHelper.debug('[TTS] 开始分割句子, 文本长度: ${text.length}');
    final sentences = <String>[];
    final buffer = StringBuffer();

    for (var i = 0; i < text.length; i++) {
      final char = text[i];
      buffer.write(char);

      if (_isSentenceEnd(char) || buffer.length >= 200) {
        sentences.add(buffer.toString().trim());
        buffer.clear();
      }
    }

    if (buffer.isNotEmpty) {
      sentences.add(buffer.toString().trim());
    }

    final result = sentences.where((s) => s.isNotEmpty).toList();
    LogHelper.debug('[TTS] 句子分割完成: ${result.length} 句');
    return result;
  }

  bool _isSentenceEnd(String char) {
    return '。！？；\n'.contains(char);
  }

  @override
  void dispose() {
    LogHelper.info('[TTS] TtsProvider dispose');
    _tts.stop();
    // 停掉 AudioPlayer（释放 native 资源）
    if (_audioPlayer != null) {
      try {
        // 确保 stop 完成后再 dispose，避免原生资源冲突
        _audioPlayer!.stop().then((_) => _audioPlayer!.dispose());
      } catch (_) {}
      _audioPlayer = null;
    }
    // 取消播放完成监听器
    try { _playerCompleteSub?.cancel(); } catch (_) {}
    // 完成所有等待中的 Completer，防止挂起
    if (_sentenceCompleter != null && !_sentenceCompleter!.isCompleted) {
      _sentenceCompleter!.complete();
    }
    if (_pauseCompleter != null && !_pauseCompleter!.isCompleted) {
      _pauseCompleter!.complete();
    }
    // Kill 正在运行的合成 Isolate
    if (_synthIsolate != null) {
      try { _synthIsolate!.kill(priority: Isolate.immediate); } catch (_) {}
      _synthIsolate = null;
    }
    super.dispose();
  }
}
