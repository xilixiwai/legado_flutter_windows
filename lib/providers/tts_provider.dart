import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/dao/http_tts_dao.dart';
import '../data/database/app_database.dart';
import '../model/offline_tts_text_sanitizer.dart';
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

/// 流式合成 Isolate 入口：长驻进程，模型只加载一次
/// 通过 SendPort 接收多轮合成任务，逐句合成后立即回传 WAV。
/// 发送 'shutdown' 字符串可优雅退出。
Future<void> streamingSynthEntry(SendPort mainSendPort) async {
  initBindings();

  // 等待主线程发来初始化配置（模型目录 + 首批文本）
  final initPort = ReceivePort();
  final initMessages = initPort.asBroadcastStream();
  mainSendPort.send(initPort.sendPort);
  final initMsg = await initMessages.first as Map<String, dynamic>;

  final modelDir = initMsg['modelDir'] as String;

  // 模型配置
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

    // 循环等待多轮合成任务
    await for (final task in initMessages) {
      if (task == 'shutdown') break;
      if (task is! Map) continue;

      final texts = (task['texts'] as List).cast<String>();
      final sid = task['sid'] as int;
      final speed = (task['speed'] as num?)?.toDouble() ?? 1.0;
      final startIndex = task['startIndex'] as int;
      final taskId = task['taskId'] as int?;

      for (int i = 0; i < texts.length; i++) {
        final cleanText = sanitizeOfflineTtsTextForModel(texts[i]);
        if (cleanText.isEmpty) continue;
        final audio = tts.generate(text: cleanText, sid: sid, speed: speed);
        if (audio.samples.isNotEmpty) {
          final wav = samplesToWav(audio.samples, audio.sampleRate);
          mainSendPort.send({
            'type': 'wav',
            'data': wav,
            'index': startIndex + i,
            'taskId': taskId,
          });
        }
      }
      mainSendPort.send({'type': 'done', 'taskId': taskId});
    }
  } catch (e) {
    mainSendPort.send({'type': 'error', 'message': e.toString()});
  }
}

enum TtsEngineMode { local, localHq, online }

enum TtsState { playing, paused, stopped }

@visibleForTesting
final class TtsSerializedOperationQueue {
  Future<void> _tail = Future<void>.value();

  Future<T> run<T>(Future<T> Function() operation) {
    final result = _tail.then((_) => operation());
    _tail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return result;
  }

  Future<void> get drained => _tail;
}

@visibleForTesting
Future<void> disposeTtsAudioResource({
  required Future<void> Function() stop,
  required Future<void> Function() dispose,
}) async {
  try {
    await stop();
  } finally {
    await dispose();
  }
}

@visibleForTesting
final class TtsNavigationWaitResult<T> {
  const TtsNavigationWaitResult.completed(this.value) : interrupted = false;

  const TtsNavigationWaitResult.interrupted()
    : interrupted = true,
      value = null;

  final bool interrupted;
  final T? value;
}

@visibleForTesting
final class TtsSentenceNavigationSignal {
  int _revision = 0;
  Completer<void>? _waiter;

  int get revision => _revision;

  void interrupt() {
    _revision++;
    final waiter = _waiter;
    _waiter = null;
    if (waiter != null && !waiter.isCompleted) {
      waiter.complete();
    }
  }

  Future<TtsNavigationWaitResult<T>> waitFor<T>(
    Future<T> pending, {
    required int revision,
  }) async {
    if (revision != _revision) {
      return TtsNavigationWaitResult<T>.interrupted();
    }

    final waiter = Completer<void>();
    _waiter = waiter;
    try {
      final result = await Future.any<TtsNavigationWaitResult<T>>([
        pending.then(TtsNavigationWaitResult<T>.completed),
        waiter.future.then((_) => TtsNavigationWaitResult<T>.interrupted()),
      ]);
      if (revision != _revision) {
        return TtsNavigationWaitResult<T>.interrupted();
      }
      return result;
    } finally {
      if (identical(_waiter, waiter)) {
        _waiter = null;
      }
    }
  }
}

class TtsProvider extends ChangeNotifier {
  static const _kPrefModelPath = 'tts_offline_hq_model_path';
  static const _kPrefSid = 'tts_offline_hq_sid';
  static const _kPrefEngineMode = 'tts_engine_mode';
  static const _kPrefOnlineEngine = 'tts_online_engine';
  static const _kPrefSpeechRate = 'tts_speech_rate';
  static const _kPrefPitch = 'tts_pitch';
  static const _kPrefVolume = 'tts_volume';

  final HttpTtsDao _httpTtsDao;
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
  Directory? _onlineAudioTempDirectory;
  final Set<String> _onlineAudioTempFiles = <String>{};
  final String _onlineAudioSessionId =
      '$pid-${DateTime.now().microsecondsSinceEpoch}';

  // === 本地高质模式 (sherpa_onnx) ===
  bool _offlineHqReady = false;
  String? _offlineHqModelPath;
  int _selectedOfflineSid = 0;
  int _speakGeneration = 0;
  Completer<void>? _sentenceCompleter;

  int _currentSentenceIndex = 0;
  int _validSentenceCount = 0; // 有效句子数量（过滤空行后）
  List<String> _sentences = [];
  List<Uint8List?> _preGeneratedWavs = [];
  bool _ttsCompletedNaturally = false;
  bool _isPreparing = false;
  bool _isSpeaking = false;
  bool _systemAwaitSpeakLoopActive = false;
  int _systemAwaitSpeakLoopToken = 0;
  bool _acceptSystemTtsCallbacks = false;
  int _engineSwitchRequest = 0;
  String? _lastSpokenText;
  StreamSubscription? _playerCompleteSub;
  int? _onlinePlaybackGeneration;
  final TtsSerializedOperationQueue _engineSwitchOperations =
      TtsSerializedOperationQueue();
  final TtsSerializedOperationQueue _audioOperations =
      TtsSerializedOperationQueue();
  final TtsSentenceNavigationSignal _sentenceNavigation =
      TtsSentenceNavigationSignal();
  Isolate? _synthIsolate;

  // === Isolate 复用 ===
  SendPort? _workerSendPort; // Isolate 内部 SendPort（模型已加载）
  bool _isolateReady = false; // Isolate 是否就绪（模型已加载完成）
  ReceivePort? _receivePort; // 主线程接收端口
  Stream<dynamic>? _isolateMessages; // ReceivePort 的广播流，允许初始化和播放阶段分别监听
  StreamSubscription<dynamic>? _isolateRecvSub; // Isolate 消息订阅

  // === 音频 LRU 缓存 ===
  static const int _maxTtsCacheSize = 80;
  final Map<String, Uint8List> _ttsAudioCache = {};
  final List<String> _ttsCacheOrder = []; // LRU 顺序，越新越靠后
  late final Future<void> _initialization;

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

  bool get _hasActiveOnlinePlaybackLoop =>
      _engineMode == TtsEngineMode.online &&
      _onlinePlaybackGeneration == _speakGeneration;

  @visibleForTesting
  static bool shouldRestartOnlinePlayback({
    required TtsEngineMode engineMode,
    required TtsState state,
    required bool playbackLoopActive,
  }) =>
      engineMode == TtsEngineMode.online &&
      state == TtsState.paused &&
      !playbackLoopActive;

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
    // SID 变了，Isolate 需要重建（下次 speakText 会自动创建）
    _rebuildIsolate();
    // 正在播放时自动以新语音重新开始
    if (_engineMode == TtsEngineMode.localHq && _state == TtsState.playing) {
      _ttsCompletedNaturally = false;
      _isPreparing = false;
      // 打断当前合成/播放循环
      if (_sentenceCompleter != null && !_sentenceCompleter!.isCompleted) {
        _sentenceCompleter!.complete();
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

  TtsProvider(AppDatabase database) : _httpTtsDao = HttpTtsDao(database) {
    _initialization = _initialize();
    unawaited(_initialization);
  }

  @visibleForTesting
  Future<void> get initialization => _initialization;

  Future<void> _initialize() async {
    // Engine profiles are application settings. Restore the selected profile
    // before loading the database-backed definitions so the startup path can
    // bind the persisted name in one pass.
    await _initTts();
    await _loadPersistedSettings();
    await _loadPersistedModelPath();
    await _loadPersistedSid();
    await _loadOnlineEngines();
  }

  Future<void> _loadOnlineEngines() async {
    try {
      await OnlineTtsService.loadFromDatabase(_httpTtsDao);
      _bindCurrentOnlineEngine();
      notifyListeners();
    } catch (e) {
      LogHelper.warning('[TTS] Failed to load online engines', error: e);
    }
  }

  void _bindCurrentOnlineEngine() {
    if (_engineMode != TtsEngineMode.online) return;

    final engines = OnlineTtsService.engines;
    if (engines.isEmpty) {
      _currentOnlineEngineConfig = null;
      return;
    }

    final selected = _currentOnlineEngine;
    OnlineTtsEngine? matching;
    if (selected != null) {
      for (final engine in engines) {
        if (engine.name == selected) {
          matching = engine;
          break;
        }
      }
    }
    final resolved = matching ?? engines.first;
    _currentOnlineEngine = resolved.name;
    _currentOnlineEngineConfig = resolved;
  }

  Future<void> saveOnlineEngine(OnlineTtsEngine engine) async {
    await OnlineTtsService.saveToDatabase(_httpTtsDao, engine);
    if (_currentOnlineEngine == engine.name) {
      _currentOnlineEngineConfig = engine;
    }
    notifyListeners();
  }

  Future<void> deleteOnlineEngine(String name) async {
    await OnlineTtsService.deleteFromDatabase(_httpTtsDao, name);
    if (_currentOnlineEngine == name) {
      _currentOnlineEngine = null;
      _currentOnlineEngineConfig = null;
      if (_engineMode == TtsEngineMode.online) {
        _engineMode = TtsEngineMode.local;
      }
      _persistEngineSettings();
    }
    notifyListeners();
  }

  Future<void> _loadPersistedSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedRate = prefs.getDouble(_kPrefSpeechRate);
      final savedPitch = prefs.getDouble(_kPrefPitch);
      final savedVolume = prefs.getDouble(_kPrefVolume);
      if (savedRate != null) _speechRate = savedRate.clamp(0.0, 1.0);
      if (savedPitch != null) _pitch = savedPitch.clamp(0.5, 2.0);
      if (savedVolume != null) _volume = savedVolume.clamp(0.0, 1.0);

      final savedMode = prefs.getString(_kPrefEngineMode);
      if (savedMode != null) {
        _engineMode = TtsEngineMode.values.firstWhere(
          (mode) => mode.name == savedMode,
          orElse: () => TtsEngineMode.local,
        );
      }
      _currentOnlineEngine = prefs.getString(_kPrefOnlineEngine);

      await _tts.setSpeechRate(_speechRate);
      await _tts.setPitch(_pitch);
      await _tts.setVolume(_volume);
      notifyListeners();
    } catch (e) {
      LogHelper.warning('[TTS] 加载朗读设置失败: $e');
    }
  }

  Future<void> _persistEngineSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kPrefEngineMode, _engineMode.name);
      if (_currentOnlineEngine == null || _currentOnlineEngine!.isEmpty) {
        await prefs.remove(_kPrefOnlineEngine);
      } else {
        await prefs.setString(_kPrefOnlineEngine, _currentOnlineEngine!);
      }
    } catch (e) {
      LogHelper.warning('[TTS] 保存引擎设置失败: $e');
    }
  }

  Future<void> _persistPlaybackSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_kPrefSpeechRate, _speechRate);
      await prefs.setDouble(_kPrefPitch, _pitch);
      await prefs.setDouble(_kPrefVolume, _volume);
    } catch (e) {
      LogHelper.warning('[TTS] 保存播放设置失败: $e');
    }
  }

  Future<void> _loadPersistedModelPath() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedPath = prefs.getString(_kPrefModelPath);
      if (savedPath != null && savedPath.isNotEmpty) {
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
      }
    } catch (e) {
      LogHelper.warning('[TTS] 加载持久化 SID 失败: $e');
    }
  }

  Future<void> _initTts() async {
    try {
      await _tts.awaitSpeakCompletion(true);

      _tts.setStartHandler(() {
        if (!_acceptSystemTtsCallbacks || _engineMode != TtsEngineMode.local) {
          return;
        }
        _state = TtsState.playing;
        notifyListeners();
      });

      _tts.setCompletionHandler(() {
        if (!_acceptSystemTtsCallbacks || _engineMode != TtsEngineMode.local) {
          return;
        }
        if (_systemAwaitSpeakLoopActive) return;

        _currentSentenceIndex++;
        if (_currentSentenceIndex < _sentences.length) {
          _speakCurrentSentence();
        } else {
          LogHelper.info('[TTS] 所有句子播放完毕');
          _state = TtsState.stopped;
          notifyListeners();
        }
      });

      _tts.setPauseHandler(() {
        if (!_acceptSystemTtsCallbacks || _engineMode != TtsEngineMode.local) {
          return;
        }
        _state = TtsState.paused;
        notifyListeners();
      });

      _tts.setContinueHandler(() {
        if (!_acceptSystemTtsCallbacks || _engineMode != TtsEngineMode.local) {
          return;
        }
        _state = TtsState.playing;
        notifyListeners();
      });

      _tts.setErrorHandler((msg) {
        if (!_acceptSystemTtsCallbacks || _engineMode != TtsEngineMode.local) {
          return;
        }
        LogHelper.error('[TTS] 错误回调: $msg');
        LogHelper.error(
          '[TTS] 当前状态: state=$_state, index=$_currentSentenceIndex, sentences=${_sentences.length}',
        );
        _state = TtsState.stopped;
        notifyListeners();
      });

      _tts.setCancelHandler(() {
        if (!_acceptSystemTtsCallbacks || _engineMode != TtsEngineMode.local) {
          return;
        }
        _state = TtsState.stopped;
        notifyListeners();
      });

      _availableLanguages = ((await _tts.getLanguages) as List)
          .map((e) => e.toString())
          .toList();

      await _tts.setLanguage(_language);

      await _tts.setSpeechRate(_speechRate);

      await _tts.setPitch(_pitch);

      await _tts.setVolume(_volume);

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
  Future<void> setEngineMode(TtsEngineMode mode, {String? engineName}) {
    return _engineSwitchOperations.run(() {
      final request = ++_engineSwitchRequest;
      return _setEngineMode(mode, engineName: engineName, request: request);
    });
  }

  Future<void> _setEngineMode(
    TtsEngineMode mode, {
    required int request,
    String? engineName,
  }) async {
    if (request != _engineSwitchRequest) return;

    final previousMode = _engineMode;
    final targetOnlineEngine = mode == TtsEngineMode.online
        ? (engineName ?? _currentOnlineEngine)
        : null;
    final sameSelection =
        mode == previousMode &&
        (mode != TtsEngineMode.online ||
            targetOnlineEngine == _currentOnlineEngine);
    if (sameSelection) return;

    LogHelper.info(
      '[TTS] Switching engine: $previousMode -> $mode, request=$request',
    );
    final wasActive = _state == TtsState.playing || _state == TtsState.paused;
    final resumeText = wasActive
        ? buildEngineSwitchResumeText(
            sentences: _sentences,
            currentSentenceIndex: _currentSentenceIndex,
            fallbackText: _lastSpokenText ?? '',
          )
        : '';

    _ttsCompletedNaturally = false;
    _sentenceNavigation.interrupt();
    _speakGeneration++;
    _onlinePlaybackGeneration = null;
    _isPreparing = false;
    _state = TtsState.stopped;
    if (previousMode == TtsEngineMode.local) {
      _acceptSystemTtsCallbacks = false;
    }
    final completion = _sentenceCompleter;
    if (completion != null && !completion.isCompleted) {
      completion.complete();
    }

    // Stop only the backend that previously owned playback. Invoking both
    // native engines during every switch creates unnecessary Windows races.
    try {
      if (previousMode == TtsEngineMode.local) {
        await _tts.stop();
      } else {
        final player = _audioPlayer;
        if (player != null) {
          await _audioOperations.run(player.stop);
        }
      }
    } catch (error) {
      LogHelper.warning(
        '[TTS] Failed to stop previous engine during switch',
        error: error,
      );
    }

    if (request != _engineSwitchRequest) return;
    if (previousMode == TtsEngineMode.online) {
      unawaited(_clearOnlineAudioTempFiles());
    }

    _engineMode = mode;
    if (mode == TtsEngineMode.online && targetOnlineEngine != null) {
      _currentOnlineEngine = targetOnlineEngine;
      try {
        _currentOnlineEngineConfig = OnlineTtsService.engines.firstWhere(
          (engine) => engine.name == targetOnlineEngine,
        );
      } catch (_) {
        _currentOnlineEngineConfig = null;
      }
    } else if (mode == TtsEngineMode.localHq && !_offlineHqReady) {
      LogHelper.warning('[TTS] Local high-quality engine is not initialized');
    }

    unawaited(_persistEngineSettings());
    notifyListeners();

    if (wasActive && resumeText.isNotEmpty && request == _engineSwitchRequest) {
      _lastSpokenText = resumeText;
      LogHelper.info(
        '[TTS] Resuming with new engine from current sentence: chars=${resumeText.length}',
      );
      unawaited(_resumeAfterEngineSwitch(resumeText, request));
    }
  }

  Future<void> _resumeAfterEngineSwitch(String text, int request) async {
    if (request != _engineSwitchRequest) return;
    try {
      await speak(text);
    } catch (error, stackTrace) {
      if (request != _engineSwitchRequest) return;
      LogHelper.error(
        '[TTS] Failed to resume after engine switch',
        error: error,
        stackTrace: stackTrace,
      );
      _isPreparing = false;
      _state = TtsState.stopped;
      notifyListeners();
    }
  }

  @visibleForTesting
  static String buildEngineSwitchResumeText({
    required List<String> sentences,
    required int currentSentenceIndex,
    required String fallbackText,
  }) {
    if (sentences.isEmpty) return fallbackText.trim();
    final start = currentSentenceIndex.clamp(0, sentences.length - 1);
    final remaining = sentences
        .sublist(start)
        .map((sentence) => sentence.trim())
        .where((sentence) => sentence.isNotEmpty)
        .join('\n')
        .trim();
    return remaining.isEmpty ? fallbackText.trim() : remaining;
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
      if (FileSystemEntity.typeSync(filePath) ==
          FileSystemEntityType.notFound) {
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
    // 模型路径变了，重建 Isolate（下次 speakText 会自动创建）
    _rebuildIsolate();
    // 保存到持久化存储，App 重启后自动加载
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString(_kPrefModelPath, modelDir);
      LogHelper.info('[TTS] 模型路径已保存到持久化存储');
    });
    LogHelper.info('[TTS] sherpa_onnx KOKORO 准备就绪（文件验证通过）');
    notifyListeners();
  }

  // ═══════════════════════════════════════════
  //  Isolate 复用
  // ═══════════════════════════════════════════

  /// 获取或创建长驻 Isolate。已就绪时直接返回 SendPort，否则新建。
  Future<SendPort?> _getOrCreateIsolate() async {
    if (_isolateReady && _workerSendPort != null) {
      return _workerSendPort;
    }

    _receivePort = ReceivePort();
    _isolateMessages = _receivePort!.asBroadcastStream();
    try {
      _synthIsolate = await Isolate.spawn(
        streamingSynthEntry,
        _receivePort!.sendPort,
      );
    } catch (e) {
      LogHelper.error('[TTS] 启动 Isolate 失败: $e');
      return null;
    }

    final workerReady = Completer<SendPort>();
    final modelReady = Completer<void>();
    bool isolateErrored = false;

    _isolateRecvSub = _isolateMessages!.listen((message) {
      if (message is SendPort) {
        workerReady.complete(message);
        return;
      }
      if (message is! Map) return;
      final type = message['type'] as String?;
      if (!modelReady.isCompleted) {
        if (type == 'ready') {
          modelReady.complete();
        } else if (type == 'error') {
          isolateErrored = true;
          modelReady.complete();
        }
        return;
      }
      // 后续消息由 _speakLocalHq 的 recvSub 处理
    });

    _workerSendPort = await workerReady.future;
    if (isolateErrored) {
      _destroyIsolate();
      return null;
    }

    // 发送初始化参数（模型目录），模型只加载这一次
    _workerSendPort!.send({'modelDir': _offlineHqModelPath});

    await modelReady.future;
    if (isolateErrored) {
      _destroyIsolate();
      return null;
    }

    _isolateReady = true;
    await _isolateRecvSub?.cancel();
    _isolateRecvSub = null;
    LogHelper.info('[TTS] Isolate 就绪，模型已加载');
    return _workerSendPort;
  }

  /// 重建 Isolate（SID 或模型变更时调用）
  Future<void> _rebuildIsolate() async {
    _destroyIsolate();
    _clearTtsCache();
    // 下次 speakText 会自动重建
  }

  /// 销毁 Isolate（不杀进程，只发 shutdown；dispose 时才 kill）
  void _destroyIsolate() {
    try {
      _workerSendPort?.send('shutdown');
    } catch (_) {}
    try {
      _isolateRecvSub?.cancel();
    } catch (_) {}
    try {
      _receivePort?.close();
    } catch (_) {}
    _isolateReady = false;
    _workerSendPort = null;
    _isolateRecvSub = null;
    _isolateMessages = null;
    _receivePort = null;
  }

  // ═══════════════════════════════════════════
  //  音频 LRU 缓存
  // ═══════════════════════════════════════════

  String _makeTtsCacheKey(String text, int sid) {
    return '${sid}_${text.hashCode.toRadixString(36)}';
  }

  Uint8List? _getTtsCache(String key) {
    final wav = _ttsAudioCache[key];
    if (wav != null) {
      // 移到最新（LRU）
      _ttsCacheOrder.remove(key);
      _ttsCacheOrder.add(key);
    }
    return wav;
  }

  void _putTtsCache(String key, Uint8List wav) {
    if (_ttsAudioCache.containsKey(key)) {
      _ttsCacheOrder.remove(key);
    }
    _ttsAudioCache[key] = wav;
    _ttsCacheOrder.add(key);
    // 超限淘汰最旧
    while (_ttsAudioCache.length > _maxTtsCacheSize) {
      final oldest = _ttsCacheOrder.removeAt(0);
      _ttsAudioCache.remove(oldest);
    }
  }

  void _clearTtsCache() {
    _ttsAudioCache.clear();
    _ttsCacheOrder.clear();
  }

  Future<void> speak(String text) async {
    LogHelper.info('[TTS] 当前引擎模式: $_engineMode');

    if (text.isEmpty) {
      LogHelper.warning('[TTS] 文本为空，跳过朗读');
      return;
    }

    if (_engineMode == TtsEngineMode.online) {
      await _speakOnline(text);
    } else if (_engineMode == TtsEngineMode.localHq) {
      if (shouldFallbackLocalHqOnWindows(
        engineMode: _engineMode,
        isWindows: Platform.isWindows,
      )) {
        await _fallbackFromUnavailableWindowsLocalHq(text);
      } else {
        await _speakLocalHq(text);
      }
    } else {
      // System TTS mode.
      await _speakSystemTts(text);
    }
  }

  /// The packaged Windows DLL currently exposes an older TTS C API than the
  /// resolved Dart wrapper. Creating OfflineTts aborts the whole process, so
  /// it cannot be caught with a Dart try/catch. Keep reader TTS usable by
  /// selecting the system engine until a matching runtime is shipped.
  @visibleForTesting
  static bool shouldFallbackLocalHqOnWindows({
    required TtsEngineMode engineMode,
    required bool isWindows,
  }) => engineMode == TtsEngineMode.localHq && isWindows;

  Future<void> _fallbackFromUnavailableWindowsLocalHq(String text) async {
    LogHelper.error(
      '[TTS] Windows local HQ runtime ABI mismatch; switched to system TTS to prevent process crash',
    );
    _engineMode = TtsEngineMode.local;
    _ttsCompletedNaturally = false;
    await _persistEngineSettings();
    notifyListeners();
    await _speakSystemTts(text);
  }

  Future<void> _speakSystemTts(String text) async {
    _sentences = _splitSentences(text);

    if (_sentences.isEmpty) {
      LogHelper.warning('[TTS] 没有可朗读的句子');
      _state = TtsState.stopped;
      notifyListeners();
      return;
    }

    unawaited(_speakSystemSentencesFrom(0));
  }

  Future<void> _speakSystemSentencesFrom(int startIndex) async {
    final myGen = ++_speakGeneration;
    final loopToken = ++_systemAwaitSpeakLoopToken;
    _acceptSystemTtsCallbacks = true;
    _currentSentenceIndex = startIndex.clamp(0, _sentences.length - 1);
    _ttsCompletedNaturally = false;
    _systemAwaitSpeakLoopActive = true;
    _state = TtsState.playing;
    notifyListeners();

    try {
      while (_engineMode == TtsEngineMode.local &&
          _state != TtsState.stopped &&
          myGen == _speakGeneration &&
          _currentSentenceIndex < _sentences.length) {
        await _speakCurrentSentence();
        if (_state == TtsState.paused) break;
        if (_state == TtsState.stopped || myGen != _speakGeneration) break;
        _currentSentenceIndex++;
        // The reader uses this notification to move the overlay highlight to
        // the sentence that is about to be spoken.
        notifyListeners();
      }

      if (myGen == _speakGeneration &&
          _engineMode == TtsEngineMode.local &&
          _state != TtsState.stopped &&
          _currentSentenceIndex >= _sentences.length) {
        LogHelper.info('[TTS] 所有句子播放完毕');
        _ttsCompletedNaturally = true;
        _state = TtsState.stopped;
        notifyListeners();
      }
    } catch (e, stackTrace) {
      if (myGen == _speakGeneration) {
        LogHelper.error(
          '[TTS] system sentence loop failed',
          error: e,
          stackTrace: stackTrace,
        );
        _state = TtsState.stopped;
        notifyListeners();
      }
    } finally {
      if (loopToken == _systemAwaitSpeakLoopToken) {
        _systemAwaitSpeakLoopActive = false;
      }
    }
  }

  /// 在线模式：HTTP 合成音频 → AudioPlayer 播放
  Future<void> _speakOnline(String text, {int? resumeFromIndex}) async {
    final engineName = _currentOnlineEngine;
    if (_currentOnlineEngineConfig == null || engineName == null) {
      LogHelper.error('[TTS] 在线模式：未选择引擎');
      _state = TtsState.stopped;
      _ttsCompletedNaturally = false;
      _isPreparing = false;
      notifyListeners();
      return;
    }

    if (resumeFromIndex == null || _sentences.isEmpty) {
      _sentences = _splitOnlineTtsSegments(text);
      _currentSentenceIndex = 0;
    } else {
      _currentSentenceIndex = resumeFromIndex.clamp(0, _sentences.length - 1);
    }

    if (_sentences.isEmpty) {
      LogHelper.warning('[TTS] 在线模式：没有可朗读的句子');
      _isPreparing = false;
      _state = TtsState.stopped;
      notifyListeners();
      return;
    }

    _sentenceNavigation.interrupt();
    final myGen = ++_speakGeneration;
    _onlinePlaybackGeneration = myGen;
    _ttsCompletedNaturally = false;
    _isPreparing = true;
    _state = TtsState.playing;
    notifyListeners();

    final preloadTasks = <int, Future<List<int>?>>{};
    const preloadWindow = 2;
    var consecutiveFailures = 0;

    void ensurePreloaded(int index) {
      if (index < 0 || index >= _sentences.length) return;
      preloadTasks.putIfAbsent(index, () {
        final segmentText = _sentences[index];
        return OnlineTtsService.synthesize(
          text: segmentText,
          engineName: engineName,
          speed: _speechRate,
          pitch: _pitch,
        );
      });
    }

    try {
      _audioPlayer ??= AudioPlayer();
      // Release each completed Media Foundation source before switching to the
      // next online segment. This prevents overlapping native source lifetimes.
      await _audioOperations.run(
        () => _audioPlayer!.setReleaseMode(ReleaseMode.release),
      );

      for (var i = 0; i <= preloadWindow; i++) {
        ensurePreloaded(_currentSentenceIndex + i);
      }

      while (_currentSentenceIndex < _sentences.length &&
          _state != TtsState.stopped &&
          myGen == _speakGeneration) {
        final index = _currentSentenceIndex;
        final navigationRevision = _sentenceNavigation.revision;
        for (var i = 0; i <= preloadWindow; i++) {
          ensurePreloaded(index + i);
        }

        final waitResult = await _sentenceNavigation.waitFor<List<int>?>(
          preloadTasks[index]!,
          revision: navigationRevision,
        );
        if (waitResult.interrupted) {
          LogHelper.debug('[TTS] 在线模式：切句已中断旧合成等待');
          continue;
        }
        final audioBytes = waitResult.value;
        preloadTasks.remove(index);

        if (myGen != _speakGeneration || _state == TtsState.stopped) {
          LogHelper.debug('[TTS] 在线模式：旧合成任务已失效');
          return;
        }

        if (audioBytes == null || audioBytes.isEmpty) {
          consecutiveFailures++;
          LogHelper.error(
            '[TTS] 在线模式：第${index + 1}句合成返回空数据，连续失败$consecutiveFailures次',
          );
          _isPreparing = false;
          _currentSentenceIndex = index + 1;
          notifyListeners();

          if (_currentSentenceIndex >= _sentences.length) {
            _ttsCompletedNaturally = false;
            _state = TtsState.stopped;
            notifyListeners();
            return;
          }

          if (consecutiveFailures >= 2) {
            if (_currentOnlineEngineConfig?.isEdgeBuiltin == true) {
              LogHelper.warning('[TTS] 当前为 Edge 直连引擎，网络或授权异常时可在朗读设置中使用代理预设');
            }
            _ttsCompletedNaturally = false;
            _state = TtsState.paused;
            LogHelper.warning(
              '[TTS] 在线播放循环已暂停；再次播放将从第${_currentSentenceIndex + 1}句重新合成',
            );
            notifyListeners();
            return;
          }
          continue;
        }

        consecutiveFailures = 0;
        _isPreparing = false;
        notifyListeners();

        final shouldContinue = await _playOnlineSegment(
          Uint8List.fromList(audioBytes),
          myGen,
          index,
          navigationRevision,
        );
        if (!shouldContinue) return;

        if (_currentSentenceIndex == index) {
          _currentSentenceIndex++;
          // The next segment must be highlighted before its audio starts.
          notifyListeners();
        }
      }

      if (myGen == _speakGeneration && _state != TtsState.stopped) {
        _ttsCompletedNaturally = true;
        _isPreparing = false;
        _state = TtsState.stopped;
        notifyListeners();
      }
    } catch (e, stackTrace) {
      if (myGen != _speakGeneration || _state == TtsState.stopped) return;
      LogHelper.error('[TTS] 在线模式播放失败', error: e, stackTrace: stackTrace);
      _ttsCompletedNaturally = false;
      _isPreparing = false;
      _state = TtsState.paused;
      notifyListeners();
    } finally {
      if (_onlinePlaybackGeneration == myGen) {
        _onlinePlaybackGeneration = null;
      }
    }
  }

  bool _restartOnlinePlaybackFromCurrent() {
    if (_sentences.isEmpty || _currentSentenceIndex >= _sentences.length) {
      LogHelper.warning('[TTS] 在线模式：没有可恢复的句子');
      _state = TtsState.stopped;
      _isPreparing = false;
      notifyListeners();
      return false;
    }

    final restartIndex = _currentSentenceIndex.clamp(0, _sentences.length - 1);
    LogHelper.info('[TTS] 在线播放循环已结束，从第${restartIndex + 1}句重新合成');
    unawaited(
      _speakOnline(_lastSpokenText ?? '', resumeFromIndex: restartIndex),
    );
    return true;
  }

  static final RegExp _onlineTtsSpeakableTextPattern = RegExp(
    r'[\p{L}\p{N}]',
    unicode: true,
  );

  List<String> _splitOnlineTtsSegments(String text) =>
      _splitOnlineTtsSegmentsText(text);

  @visibleForTesting
  static List<String> splitOnlineTtsSegmentsForTesting(String text) =>
      _splitOnlineTtsSegmentsText(text);

  static List<String> _splitOnlineTtsSegmentsText(String text) {
    final roughSegments = _splitSentences(
      text,
    ).map((sentence) => sentence.trim()).where(_containsOnlineTtsSpeakableText);
    final result = <String>[];
    for (final segment in roughSegments) {
      if (segment.length <= 260) {
        result.add(segment);
        continue;
      }
      for (var start = 0; start < segment.length; start += 220) {
        final end = (start + 220).clamp(0, segment.length);
        final chunk = segment.substring(start, end).trim();
        if (_containsOnlineTtsSpeakableText(chunk)) result.add(chunk);
      }
    }
    return result;
  }

  static bool _containsOnlineTtsSpeakableText(String text) =>
      _onlineTtsSpeakableTextPattern.hasMatch(text);

  @visibleForTesting
  static bool shouldUseFileSourceForOnlineTts({required bool isWindows}) {
    return isWindows;
  }

  Future<Source> _createOnlineAudioSource(
    Uint8List audioBytes,
    int generation,
    int index,
  ) async {
    if (!shouldUseFileSourceForOnlineTts(isWindows: Platform.isWindows)) {
      return BytesSource(audioBytes);
    }

    final directory = _onlineAudioTempDirectory ??=
        await _createOnlineAudioTempDirectory();
    final file = File(
      '${directory.path}${Platform.pathSeparator}online-$_onlineAudioSessionId-$generation-$index.mp3',
    );
    await file.writeAsBytes(audioBytes, flush: true);
    _onlineAudioTempFiles.add(file.path);
    LogHelper.info(
      '[TTS][Online] Windows file source ready: index=$index, bytes=${audioBytes.length}',
    );
    return DeviceFileSource(file.path);
  }

  Future<Directory> _createOnlineAudioTempDirectory() async {
    final directory = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}legado-online-tts',
    );
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    final removed = await cleanupStaleOnlineTtsTempFiles(directory);
    if (removed > 0) {
      LogHelper.info('[TTS][Online] Cleaned $removed stale temp audio files');
    }
    return directory;
  }

  @visibleForTesting
  static Future<int> cleanupStaleOnlineTtsTempFiles(
    Directory directory, {
    DateTime? now,
    Duration maxAge = const Duration(hours: 24),
  }) async {
    if (!await directory.exists()) return 0;
    final cutoff = (now ?? DateTime.now()).subtract(maxAge);
    var removed = 0;
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File ||
          !entity.path.toLowerCase().endsWith('.mp3') ||
          !entity.uri.pathSegments.last.startsWith('online-')) {
        continue;
      }
      try {
        final modified = await entity.lastModified();
        if (modified.isBefore(cutoff)) {
          await entity.delete();
          removed++;
        }
      } catch (error) {
        LogHelper.warning(
          '[TTS][Online] Failed to clean stale temp audio',
          error: error,
        );
      }
    }
    return removed;
  }

  Future<void> _clearOnlineAudioTempFiles() async {
    final paths = List<String>.from(_onlineAudioTempFiles);
    for (final path in paths) {
      try {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
        _onlineAudioTempFiles.remove(path);
      } catch (error) {
        LogHelper.warning(
          '[TTS][Online] Failed to delete temp audio',
          error: error,
        );
      }
    }
  }

  Future<bool> _playOnlineSegment(
    Uint8List audioBytes,
    int generation,
    int index,
    int navigationRevision,
  ) async {
    bool playbackStopped() =>
        _state == TtsState.stopped || generation != _speakGeneration;
    bool navigationChanged() =>
        navigationRevision != _sentenceNavigation.revision;

    if (playbackStopped()) return false;
    if (navigationChanged()) return true;

    final completion = Completer<void>();
    try {
      // Stop and detach the prior completion listener before registering the
      // next segment. All native player operations share one queue so a rapid
      // seek can never overlap setSource/resume/stop on Windows.
      await _playerCompleteSub?.cancel();
      _sentenceCompleter = completion;
      _playerCompleteSub = _audioPlayer!.onPlayerComplete.listen((_) {
        if (!completion.isCompleted) {
          completion.complete();
        }
      });

      final source = await _createOnlineAudioSource(
        audioBytes,
        generation,
        index,
      );
      if (playbackStopped()) return false;
      if (navigationChanged()) return true;

      await _audioOperations.run(() async {
        await _audioPlayer!.stop();
        if (playbackStopped() || navigationChanged()) return;
        await _audioPlayer!.setSource(source);
        if (playbackStopped() || navigationChanged()) return;
        _state = TtsState.playing;
        notifyListeners();
        await _audioPlayer!.resume();
      });
      if (playbackStopped()) return false;
      if (navigationChanged()) return true;

      await completion.future;

      // audioplayers_windows emits the completion event before its native
      // release handler has fully returned. Let that handler release the old
      // Media Foundation source before installing the following one.
      if (!navigationChanged() && Platform.isWindows) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      return !playbackStopped();
    } catch (e, stackTrace) {
      if (navigationChanged() || playbackStopped()) {
        return !playbackStopped();
      }
      LogHelper.error(
        '[TTS] Online audio playback failed',
        error: e,
        stackTrace: stackTrace,
      );
      if (!completion.isCompleted) {
        completion.complete();
      }
      _ttsCompletedNaturally = false;
      _isPreparing = false;
      _state = TtsState.paused;
      notifyListeners();
      return false;
    }
  }

  /// 本地高质模式：流式合成 → 逐句播放 + 前置缓冲 + LRU 缓存
  Future<void> _speakLocalHq(String text) async {
    if (!_offlineHqReady) {
      LogHelper.error('[TTS] 本地高质引擎未就绪');
      _state = TtsState.stopped;
      notifyListeners();
      return;
    }

    _sentenceNavigation.interrupt();
    final myGen = ++_speakGeneration;
    _ttsCompletedNaturally = false;
    _sentences = _splitSentences(
      text,
    ).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    _currentSentenceIndex = 0;
    _validSentenceCount = 0;
    _preGeneratedWavs = List<Uint8List?>.filled(_sentences.length, null);

    if (_sentences.isEmpty) {
      LogHelper.warning('[TTS] 没有可朗读的句子');
      _state = TtsState.stopped;
      notifyListeners();
      return;
    }

    _isPreparing = true;
    _state = TtsState.playing;
    notifyListeners();
    await Future.delayed(const Duration(milliseconds: 50));

    _audioPlayer ??= AudioPlayer();
    bool isolateErrored = false;

    // === 收集有效文本（去除空白/不可见字符） ===
    final validTexts = <String>[];
    final validIndices = <int>[];
    for (int i = 0; i < _sentences.length; i++) {
      final clean = _sanitizeOfflineTtsText(_sentences[i]);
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

    // === 查询缓存，分离已缓存/未缓存 ===
    final uncachedTexts = <String>[];
    final uncachedValidIndices = <int>[]; // uncachedTexts 对应的 validIndices 位置
    int cacheHits = 0;
    for (int i = 0; i < validTexts.length; i++) {
      final cacheKey = _makeTtsCacheKey(validTexts[i], _selectedOfflineSid);
      final cached = _getTtsCache(cacheKey);
      if (cached != null) {
        _preGeneratedWavs[validIndices[i]] = cached;
        cacheHits++;
      } else {
        uncachedTexts.add(validTexts[i]);
        uncachedValidIndices.add(i);
      }
    }
    if (cacheHits > 0) {
      LogHelper.debug('[TTS] 缓存命中 $cacheHits/${validTexts.length} 句');
    }

    // 所有句子都已缓存，直接播放
    if (uncachedTexts.isEmpty) {
      LogHelper.info('[TTS] 全部命中缓存，直接播放');
      _isPreparing = false;
      notifyListeners();

      _currentSentenceIndex = 0;
      while (_currentSentenceIndex < validIndices.length &&
          _state != TtsState.stopped) {
        final playbackIndex = _currentSentenceIndex;
        final sentenceIndex = validIndices[playbackIndex];
        final wav = _preGeneratedWavs[sentenceIndex];
        if (wav == null) break;
        final navigationRevision = _sentenceNavigation.revision;
        if (!await _playSentence(
          wav,
          playbackIndex,
          myGen,
          navigationRevision,
        )) {
          break;
        }
        if (_currentSentenceIndex == playbackIndex) {
          _currentSentenceIndex++;
          notifyListeners();
        }
      }
      if (myGen != _speakGeneration) return;
      if (_state != TtsState.stopped) {
        _ttsCompletedNaturally = true;
        _state = TtsState.stopped;
        notifyListeners();
      }
      return;
    }

    // === 获取或复用 Isolate ===
    final sendPort = await _getOrCreateIsolate();
    if (sendPort == null) {
      LogHelper.error('[TTS] Isolate 创建失败');
      _state = TtsState.stopped;
      notifyListeners();
      return;
    }

    // 用于事件驱动：每句合成完成时通知播放循环
    final wavReady = List<Completer<void>?>.filled(_sentences.length, null);
    for (int i = 0; i < validIndices.length; i++) {
      if (_preGeneratedWavs[validIndices[i]] == null) {
        wavReady[validIndices[i]] = Completer<void>();
      }
    }

    late StreamSubscription<dynamic> recvSub;
    try {
      final messages = _isolateMessages;
      if (messages == null) {
        throw StateError('TTS Isolate 消息通道未初始化');
      }
      recvSub = messages.listen((message) {
        if (message is! Map) return;
        final type = message['type'] as String?;
        final taskId = message['taskId'] as int?;
        if (taskId != null && taskId != myGen) return;

        if (type == 'wav') {
          final idx = message['index'] as int;
          final wav = message['data'] as Uint8List;
          // idx 是 uncachedTexts 中的索引，需要映射回 validIndices 再映射回 sentenceIndex
          if (idx >= 0 && idx < uncachedValidIndices.length) {
            final validIdx = uncachedValidIndices[idx];
            final sentenceIdx = validIndices[validIdx];
            if (sentenceIdx >= 0 && sentenceIdx < _preGeneratedWavs.length) {
              _preGeneratedWavs[sentenceIdx] = wav;
              // 写入 LRU 缓存
              final cacheKey = _makeTtsCacheKey(
                uncachedTexts[idx],
                _selectedOfflineSid,
              );
              _putTtsCache(cacheKey, wav);
              // 事件驱动：通知等待该句的播放循环
              if (wavReady[sentenceIdx] != null &&
                  !wavReady[sentenceIdx]!.isCompleted) {
                wavReady[sentenceIdx]!.complete();
              }
            }
          }
        } else if (type == 'done') {
          // 合成完成
          // 完成所有未完成的 Completer（让播放循环退出等待）
          for (int i = 0; i < wavReady.length; i++) {
            if (wavReady[i] != null && !wavReady[i]!.isCompleted) {
              wavReady[i]!.complete();
            }
          }
        } else if (type == 'error') {
          LogHelper.error('[TTS] 流式合成错误: ${message['message']}');
          isolateErrored = true;
          // 合成完成
          for (int i = 0; i < wavReady.length; i++) {
            if (wavReady[i] != null && !wavReady[i]!.isCompleted) {
              wavReady[i]!.complete();
            }
          }
        }
      });

      // 发送合成任务（只发未缓存的句子）
      sendPort.send({
        'texts': uncachedTexts,
        'sid': _selectedOfflineSid,
        'speed': _speechRate,
        'startIndex': 0,
        'taskId': myGen,
      });

      // === 播放循环（事件驱动） ===
      _isPreparing = false;
      notifyListeners();
      _currentSentenceIndex = 0;

      while (_currentSentenceIndex < validIndices.length &&
          _state != TtsState.stopped) {
        final playbackIndex = _currentSentenceIndex;
        final sentenceIndex = validIndices[playbackIndex];
        final navigationRevision = _sentenceNavigation.revision;

        // Wait for this sentence without polling. A seek interrupts the wait
        // immediately, so stale synthesis can finish only in the background.
        if (_preGeneratedWavs[sentenceIndex] == null &&
            wavReady[sentenceIndex] != null) {
          final waitResult = await _sentenceNavigation.waitFor<void>(
            wavReady[sentenceIndex]!.future,
            revision: navigationRevision,
          );
          if (waitResult.interrupted) {
            continue;
          }
        }

        if (isolateErrored) break;
        if (sentenceIndex >= _preGeneratedWavs.length) break;

        final wav = _preGeneratedWavs[sentenceIndex];
        if (wav == null) break;

        if (!await _playSentence(
          wav,
          playbackIndex,
          myGen,
          navigationRevision,
        )) {
          break;
        }
        if (_currentSentenceIndex == playbackIndex) {
          _currentSentenceIndex++;
          notifyListeners();
        }
      }
    } catch (e) {
      if (myGen == _speakGeneration) {
        LogHelper.error('[TTS] 流式合成异常: $e');
        _state = TtsState.stopped;
        notifyListeners();
      }
    } finally {
      try {
        await recvSub.cancel();
      } catch (_) {}
      // 不 kill Isolate，保留复用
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
  }

  String _sanitizeOfflineTtsText(String text) {
    final sanitized = sanitizeOfflineTtsTextForModel(text);
    if (sanitized.length != text.trim().length) {
      LogHelper.debug(
        '[TTS] 本地高质文本清洗: ${text.trim().length} -> ${sanitized.length}',
      );
    }
    return sanitized;
  }

  /// 播放单个句子（带 Completer + 暂停等待）
  Future<bool> _playSentence(
    Uint8List wav,
    int index,
    int generation,
    int navigationRevision,
  ) async {
    bool playbackStopped() =>
        _state == TtsState.stopped || generation != _speakGeneration;
    bool navigationChanged() =>
        navigationRevision != _sentenceNavigation.revision;

    if (playbackStopped()) return false;
    if (navigationChanged()) return true;

    _currentSentenceIndex = index;
    final completion = Completer<void>();
    _sentenceCompleter = completion;

    // Capture this sentence's completer. A delayed event from an older source
    // must never complete whichever sentence happens to be current later.
    await _playerCompleteSub?.cancel();
    _playerCompleteSub = _audioPlayer!.onPlayerComplete.listen((_) {
      if (!completion.isCompleted) completion.complete();
    });

    try {
      await _audioOperations.run(() async {
        await _audioPlayer!.stop();
        if (playbackStopped() || navigationChanged()) return;
        await _audioPlayer!.setSource(BytesSource(wav));
        if (playbackStopped() || navigationChanged()) return;
        _state = TtsState.playing;
        notifyListeners();
        await _audioPlayer!.resume();
      });
    } catch (e) {
      if (navigationChanged() || playbackStopped()) {
        return !playbackStopped();
      }
      LogHelper.error('[TTS] _playSentence audio operation failed: $e');
      if (!completion.isCompleted) completion.complete();
      return false;
    }

    if (playbackStopped()) return false;
    if (navigationChanged()) return true;
    await completion.future;
    return !playbackStopped();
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

    if (_currentSentenceIndex >= _sentences.length) {
      LogHelper.info('[TTS] 索引越界，停止播放');
      _state = TtsState.stopped;
      notifyListeners();
      return;
    }

    final sentence = _sentences[_currentSentenceIndex];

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
    try {
      switch (_engineMode) {
        case TtsEngineMode.local:
          _speakGeneration++;
          await _tts.pause();
          break;
        case TtsEngineMode.localHq:
        case TtsEngineMode.online:
          final player = _audioPlayer;
          if (player != null) {
            await _audioOperations.run(player.pause);
          }
          break;
      }
      _state = TtsState.paused;
      notifyListeners();
    } catch (e) {
      LogHelper.error('[TTS] 暂停失败', error: e);
    }
  }

  Future<void> resume() async {
    try {
      switch (_engineMode) {
        case TtsEngineMode.local:
          if (_currentSentenceIndex < _sentences.length) {
            _state = TtsState.playing;
            notifyListeners();
            unawaited(_speakSystemSentencesFrom(_currentSentenceIndex));
          } else {
            LogHelper.warning('[TTS] 无法恢复: 索引越界');
          }
          break;
        case TtsEngineMode.localHq:
          final player = _audioPlayer;
          if (player != null) {
            await _audioOperations.run(player.resume);
          }
          _state = TtsState.playing;
          break;
        case TtsEngineMode.online:
          if (shouldRestartOnlinePlayback(
            engineMode: _engineMode,
            state: _state,
            playbackLoopActive: _hasActiveOnlinePlaybackLoop,
          )) {
            if (_restartOnlinePlaybackFromCurrent()) return;
            break;
          }
          final player = _audioPlayer;
          if (player != null) {
            await _audioOperations.run(player.resume);
          }
          _state = TtsState.playing;
          LogHelper.debug('[TTS] 在线模式：恢复当前音频播放器');
          break;
      }
      notifyListeners();
    } catch (e, stackTrace) {
      LogHelper.error('[TTS] 恢复播放失败', error: e, stackTrace: stackTrace);
    }
  }

  Future<void> stop() async {
    _speakGeneration++;
    _onlinePlaybackGeneration = null;
    _sentenceNavigation.interrupt();
    if (_engineMode == TtsEngineMode.local) {
      _acceptSystemTtsCallbacks = false;
    }
    _ttsCompletedNaturally = false;
    _isPreparing = false;
    try {
      final player = _audioPlayer;
      if (player != null) {
        await _audioOperations.run(player.stop);
      }
      await _clearOnlineAudioTempFiles();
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
      // 不设 _state = stopped → bar 保持显示
      // 下次点播放时 speakText 会正常启动
      notifyListeners();
    } else {
      stop();
    }
  }

  Future<void> _seekBufferedSentence(
    int offset, {
    required int sentenceCount,
  }) async {
    if (_state == TtsState.stopped || sentenceCount <= 0) return;
    final target = (_currentSentenceIndex + offset).clamp(0, sentenceCount - 1);
    if (target == _currentSentenceIndex) {
      LogHelper.debug(
        offset > 0
            ? '[TTS] Already at last sentence'
            : '[TTS] Already at first sentence',
      );
      return;
    }

    // Publish the newest target before awaiting native stop. Both synthesis
    // waits and playback setup observe the revision and abandon stale work.
    _currentSentenceIndex = target;
    _sentenceNavigation.interrupt();
    final completion = _sentenceCompleter;
    if (completion != null && !completion.isCompleted) {
      completion.complete();
    }
    notifyListeners();

    final player = _audioPlayer;
    if (player != null) {
      await _audioOperations.run(player.stop);
    }
    LogHelper.debug('[TTS] Seeked to sentence: $_currentSentenceIndex');
  }

  Future<void> skipNext() async {
    if (_engineMode == TtsEngineMode.online) {
      try {
        await _seekBufferedSentence(1, sentenceCount: _sentences.length);
      } catch (e) {
        LogHelper.error('[TTS] Online skipNext failed', error: e);
      }
      return;
    }
    if (_engineMode == TtsEngineMode.localHq) {
      try {
        await _seekBufferedSentence(1, sentenceCount: _validSentenceCount);
      } catch (e) {
        LogHelper.error('[TTS] Local HQ skipNext failed', error: e);
      }
      return;
    }

    if (_currentSentenceIndex < _sentences.length - 1) {
      try {
        _speakGeneration++;
        await _tts.stop();
        _currentSentenceIndex++;
        LogHelper.debug(
          '[TTS] Seeked to next sentence: $_currentSentenceIndex',
        );
        unawaited(_speakSystemSentencesFrom(_currentSentenceIndex));
      } catch (e) {
        LogHelper.error('[TTS] skipNext failed', error: e);
      }
    } else {
      LogHelper.debug('[TTS] Already at last sentence');
    }
  }

  Future<void> skipPrevious() async {
    if (_engineMode == TtsEngineMode.online) {
      try {
        await _seekBufferedSentence(-1, sentenceCount: _sentences.length);
      } catch (e) {
        LogHelper.error('[TTS] Online skipPrevious failed', error: e);
      }
      return;
    }
    if (_engineMode == TtsEngineMode.localHq) {
      try {
        await _seekBufferedSentence(-1, sentenceCount: _validSentenceCount);
      } catch (e) {
        LogHelper.error('[TTS] Local HQ skipPrevious failed', error: e);
      }
      return;
    }

    if (_currentSentenceIndex > 0) {
      try {
        _speakGeneration++;
        await _tts.stop();
        _currentSentenceIndex--;
        LogHelper.debug(
          '[TTS] Seeked to previous sentence: $_currentSentenceIndex',
        );
        unawaited(_speakSystemSentencesFrom(_currentSentenceIndex));
      } catch (e) {
        LogHelper.error('[TTS] skipPrevious failed', error: e);
      }
    } else {
      LogHelper.debug('[TTS] Already at first sentence');
    }
  }

  Future<void> setSpeechRate(double rate) async {
    final newRate = rate.clamp(0.0, 1.0);
    _speechRate = newRate;
    try {
      await _tts.setSpeechRate(_speechRate);
      _persistPlaybackSettings();
      notifyListeners();
    } catch (e) {
      LogHelper.error('[TTS] 设置语速失败', error: e);
    }
  }

  Future<void> setPitch(double pitch) async {
    final newPitch = pitch.clamp(0.5, 2.0);
    _pitch = newPitch;
    try {
      await _tts.setPitch(_pitch);
      _persistPlaybackSettings();
      notifyListeners();
    } catch (e) {
      LogHelper.error('[TTS] 设置音调失败', error: e);
    }
  }

  Future<void> setVolume(double vol) async {
    final newVolume = vol.clamp(0.0, 1.0);
    _volume = newVolume;
    try {
      await _tts.setVolume(_volume);
      await _audioPlayer?.setVolume(_volume);
      _persistPlaybackSettings();
      notifyListeners();
    } catch (e) {
      LogHelper.error('[TTS] 设置音量失败', error: e);
    }
  }

  Future<void> setLanguage(String lang) async {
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
        _availableVoices = voices
            .map((v) {
              if (v is Map) {
                return Map<String, dynamic>.from(v);
              }
              return <String, dynamic>{};
            })
            .where((v) => v.isNotEmpty)
            .toList();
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
      LogHelper.info('[TTS] speakText before stop');
      await stop();
      LogHelper.info('[TTS] speakText after stop; before speak');
      await speak(text);
      LogHelper.info('[TTS] speakText after speak');
    } catch (e, stackTrace) {
      LogHelper.error(
        '[TTS] speakText start failed',
        error: e,
        stackTrace: stackTrace,
      );
      _isPreparing = false;
      _state = TtsState.stopped;
      notifyListeners();
    } finally {
      _isSpeaking = false;
    }
  }

  static List<String> _splitSentences(String text) {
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
    return result;
  }

  static bool _isSentenceEnd(String char) {
    return '。！？；\n'.contains(char);
  }

  @override
  void dispose() {
    _acceptSystemTtsCallbacks = false;
    _speakGeneration++;
    _onlinePlaybackGeneration = null;
    _sentenceNavigation.interrupt();
    _state = TtsState.stopped;
    _isPreparing = false;

    unawaited(
      _tts.stop().catchError((Object error, StackTrace stackTrace) {
        LogHelper.warning(
          '[TTS] Failed to stop system TTS during dispose',
          error: error,
        );
      }),
    );

    final completionSubscription = _playerCompleteSub;
    _playerCompleteSub = null;
    if (completionSubscription != null) {
      unawaited(
        completionSubscription.cancel().catchError((
          Object error,
          StackTrace stackTrace,
        ) {
          LogHelper.warning(
            '[TTS] Failed to cancel player listener during dispose',
            error: error,
          );
        }),
      );
    }

    // Keep the field valid until earlier native audio operations drain. The
    // final queued operation detaches and disposes the captured player instead
    // of dereferencing a field that has already been set to null.
    final player = _audioPlayer;
    if (player != null) {
      unawaited(
        _audioOperations
            .run(() async {
              if (identical(_audioPlayer, player)) {
                _audioPlayer = null;
              }
              try {
                await disposeTtsAudioResource(
                  stop: player.stop,
                  dispose: player.dispose,
                );
              } finally {
                await _clearOnlineAudioTempFiles();
              }
            })
            .catchError((Object error, StackTrace stackTrace) {
              LogHelper.warning(
                '[TTS] Failed to dispose native audio player',
                error: error,
              );
            }),
      );
    } else {
      unawaited(_clearOnlineAudioTempFiles());
    }

    if (_sentenceCompleter != null && !_sentenceCompleter!.isCompleted) {
      _sentenceCompleter!.complete();
    }
    _destroyIsolate();
    if (_synthIsolate != null) {
      try {
        _synthIsolate!.kill(priority: Isolate.immediate);
      } catch (_) {}
      _synthIsolate = null;
    }
    _clearTtsCache();
    super.dispose();
  }
}
