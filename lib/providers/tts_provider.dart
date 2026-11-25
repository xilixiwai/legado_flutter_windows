import '../utils/close_diagnostics.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/dao/http_tts_dao.dart';
import '../data/database/app_database.dart';
import '../model/online_tts_service.dart';
import '../utils/logger.dart';
import '../utils/text_sanitizer.dart';

enum TtsEngineMode { local, online }

enum TtsState { playing, paused, stopped }

/// 朗读失败的来源，供界面决定提示措辞。
enum TtsFailureSource {
  /// 没有选中可用的在线引擎。
  engineMissing,

  /// 在线合成没有拿到音频。
  synthesis,

  /// 拿到了音频但播放失败。
  playback,
}

/// 一次朗读失败的记录。
///
/// [serial] 每次失败自增，界面据此判断「这条提示是不是已经弹过了」——否则
/// 用户每停一次、每重试一次都会重复看到同一条提示。
class TtsFailure {
  const TtsFailure({
    required this.source,
    required this.message,
    required this.serial,
    this.cause,
    this.engineName,
    this.sentenceIndex,
  });

  final TtsFailureSource source;

  /// 面向用户的中文提示，不含密码、令牌或用户正文。
  final String message;

  final int serial;

  /// 底层原因，仅用于日志与测试断言。
  final OnlineTtsFailureKind? cause;

  final String? engineName;
  final int? sentenceIndex;
}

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
  static const _kPrefEngineMode = 'tts_engine_mode';
  static const _kPrefOnlineEngine = 'tts_online_engine';
  static const _kPrefSpeechRate = 'tts_speech_rate';
  static const _kPrefPitch = 'tts_pitch';
  static const _kPrefVolume = 'tts_volume';

  final HttpTtsDao _httpTtsDao;
  final FlutterTts _tts = FlutterTts();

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

  int _speakGeneration = 0;
  Completer<void>? _sentenceCompleter;

  int _currentSentenceIndex = 0;
  List<String> _sentences = [];
  bool _ttsCompletedNaturally = false;
  bool _isPreparing = false;
  bool _isSpeaking = false;
  TtsFailure? _lastFailure;
  int _failureSerial = 0;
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

  /// 403 属于通道级拒绝，继续念下一句只是把整章都白请求一遍。
  @visibleForTesting
  static bool shouldAbortOnlinePlayback(OnlineTtsFailureKind? cause) =>
      cause == OnlineTtsFailureKind.edgeForbidden;

  /// 把合成失败翻译成一句用户能看懂、并且能照着做的提示。
  @visibleForTesting
  static String buildSynthesisFailureMessage(OnlineTtsFailure? failure) {
    if (failure == null) {
      return '语音合成失败，请检查朗读引擎配置或网络连接。';
    }
    switch (failure.kind) {
      case OnlineTtsFailureKind.edgeForbidden:
        return 'Edge 语音直连被微软拒绝（403），当前无法在线合成。'
            '请在「朗读设置」里改用 Edge 代理预设，或切换到系统语音。';
      case OnlineTtsFailureKind.network:
        return '语音合成失败：连不上语音服务（${_shortFailureDetail(failure.detail)}）。'
            '请检查网络后重试。';
      case OnlineTtsFailureKind.httpStatus:
        return '语音合成失败：语音服务返回 ${_shortFailureDetail(failure.detail)}，'
            '请检查朗读引擎配置。';
      case OnlineTtsFailureKind.invalidAudio:
        return '语音合成失败：返回的音频数据不完整，请重试。';
      case OnlineTtsFailureKind.emptyAudio:
        return '语音合成失败：语音服务没有返回音频，请重试或更换引擎。';
    }
  }

  static String _shortFailureDetail(String detail) {
    final trimmed = detail.trim();
    if (trimmed.isEmpty) return '未知原因';
    return trimmed.length <= 60 ? trimmed : '${trimmed.substring(0, 60)}…';
  }

  void _recordSynthesisFailure(OnlineTtsFailure? failure, int sentenceIndex) {
    _lastFailure = TtsFailure(
      source: TtsFailureSource.synthesis,
      message: buildSynthesisFailureMessage(failure),
      serial: ++_failureSerial,
      cause: failure?.kind,
      engineName: _currentOnlineEngine,
      sentenceIndex: sentenceIndex,
    );
    LogHelper.warning(
      '[TTS] 朗读失败提示已生成: cause=${failure?.kind.name ?? 'unknown'}, '
      'engine=${_currentOnlineEngine ?? '-'}',
    );
  }

  void _recordPlaybackFailure(Object error) {
    _lastFailure = TtsFailure(
      source: TtsFailureSource.playback,
      message: '音频播放失败：${_shortFailureDetail(error.toString())}',
      serial: ++_failureSerial,
      engineName: _currentOnlineEngine,
    );
    LogHelper.error('[TTS] 在线音频播放失败提示已生成', error: error);
  }

  TtsEngineMode get engineMode => _engineMode;
  String? get currentOnlineEngine => _currentOnlineEngine;

  bool get ttsCompletedNaturally => _ttsCompletedNaturally;
  bool get isPreparing => _isPreparing;

  /// 最近一次朗读失败；为 null 表示当前没有未提示的失败。
  ///
  /// 在线合成失败过去只写日志、界面毫无反应，用户看到的就是「点朗读没声音
  /// 也没提示」。界面拿这个字段弹一次提示后记下 [TtsFailure.serial]，同一
  /// 次失败就不会重复弹。
  TtsFailure? get lastFailure => _lastFailure;

  bool get hasVoicesLoaded => _voicesLoaded;

  TtsProvider(AppDatabase database) : _httpTtsDao = HttpTtsDao(database) {
    _initialization = _initialize();
    unawaited(CloseDiagnostics.observe('tts_initialization', _initialization));
  }

  @visibleForTesting
  Future<void> get initialization => _initialization;

  Future<void> _initialize() async {
    // Engine profiles are application settings. Restore the selected profile
    // before loading the database-backed definitions so the startup path can
    // bind the persisted name in one pass.
    await _initTts();
    await _loadPersistedSettings();
    await _clearRemovedOfflineHqPreferences();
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
        // orElse 同时承担迁移职责：离线高音质引擎移除后，老用户偏好里存的
        // 'localHq' 匹配不到任何枚举值，会落回系统 TTS。不要把它当成多余的
        // 防御代码删掉。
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

  /// 清理已移除的离线高音质引擎留下的偏好键。
  ///
  /// 模型路径是用户本机的绝对路径。不删的话它会一直留在
  /// `%APPDATA%\legado_windows\shared_preferences.json` 里，跟着备份和迁移走，
  /// 而现在已经没有任何代码会读它。引擎模式本身的回退在
  /// [_loadPersistedSettings] 处理（旧的 `localHq` 值匹配不上枚举，落回系统 TTS）。
  Future<void> _clearRemovedOfflineHqPreferences() async {
    const legacyKeys = ['tts_offline_hq_model_path', 'tts_offline_hq_sid'];
    try {
      final prefs = await SharedPreferences.getInstance();
      var removed = false;
      for (final key in legacyKeys) {
        if (prefs.containsKey(key)) {
          await prefs.remove(key);
          removed = true;
        }
      }
      if (removed) {
        LogHelper.info('[TTS] 已清理离线高音质引擎的遗留设置');
      }
    } catch (e) {
      LogHelper.warning('[TTS] 清理离线高音质遗留设置失败: $e');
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

  Future<void> speak(String text) async {
    LogHelper.info('[TTS] 当前引擎模式: $_engineMode');

    if (text.isEmpty) {
      LogHelper.warning('[TTS] 文本为空，跳过朗读');
      return;
    }

    if (_engineMode == TtsEngineMode.online) {
      await _speakOnline(text);
    } else {
      // System TTS mode.
      await _speakSystemTts(text);
    }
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
      _lastFailure = TtsFailure(
        source: TtsFailureSource.engineMissing,
        message: '没有可用的在线朗读引擎，请先在「朗读设置」里选择或添加一个。',
        serial: ++_failureSerial,
      );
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

    final preloadTasks = <int, Future<OnlineTtsResult>>{};
    const preloadWindow = 2;
    var consecutiveFailures = 0;

    void ensurePreloaded(int index) {
      if (index < 0 || index >= _sentences.length) return;
      preloadTasks.putIfAbsent(index, () {
        final segmentText = _sentences[index];
        return OnlineTtsService.synthesizeDetailed(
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

        final waitResult = await _sentenceNavigation.waitFor<OnlineTtsResult>(
          preloadTasks[index]!,
          revision: navigationRevision,
        );
        if (waitResult.interrupted) {
          LogHelper.debug('[TTS] 在线模式：切句已中断旧合成等待');
          continue;
        }
        final synthesis = waitResult.value;
        preloadTasks.remove(index);

        if (myGen != _speakGeneration || _state == TtsState.stopped) {
          LogHelper.debug('[TTS] 在线模式：旧合成任务已失效');
          return;
        }

        if (synthesis == null || !synthesis.isSuccess) {
          final failure = synthesis?.failure;
          consecutiveFailures++;
          LogHelper.error(
            '[TTS] 在线模式：第${index + 1}句合成失败'
            '（${failure?.kind.name ?? 'unknown'}），连续失败$consecutiveFailures次',
          );
          _recordSynthesisFailure(failure, index);
          _isPreparing = false;

          // 403 是通道级拒绝：同一引擎继续念下一句只是把整章白白请求一遍，
          // 直接停下把原因说清楚，等用户换引擎或换网络。
          if (shouldAbortOnlinePlayback(failure?.kind)) {
            _ttsCompletedNaturally = false;
            _state = TtsState.stopped;
            notifyListeners();
            return;
          }

          _currentSentenceIndex = index + 1;
          notifyListeners();

          if (_currentSentenceIndex >= _sentences.length) {
            _ttsCompletedNaturally = false;
            _state = TtsState.stopped;
            notifyListeners();
            return;
          }

          if (consecutiveFailures >= 2) {
            LogHelper.warning(
              '[TTS] 在线播放循环已暂停；再次播放将从第${_currentSentenceIndex + 1}句重新合成',
            );
            _ttsCompletedNaturally = false;
            _state = TtsState.paused;
            notifyListeners();
            return;
          }
          continue;
        }

        final audioBytes = synthesis.audio!;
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
      _recordPlaybackFailure(e);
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
      for (var start = 0; start < segment.length;) {
        final end = TextSanitizer.boundaryBefore(
          segment,
          (start + 220).clamp(0, segment.length),
        );
        final chunk = segment.substring(start, end).trim();
        if (_containsOnlineTtsSpeakableText(chunk)) result.add(chunk);
        start = end;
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
      _recordPlaybackFailure(e);
      _ttsCompletedNaturally = false;
      _isPreparing = false;
      _state = TtsState.paused;
      notifyListeners();
      return false;
    }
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
      // 只在系统语音模式下调用 flutter_tts，避免在线模式下多余的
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

  /// 取消/停止。
  ///
  /// 离线高音质引擎移除后已没有「先整段合成、再逐句播放」的准备阶段，
  /// 系统 TTS 与在线引擎都是边取边播，因此不再需要区分 isPreparing。
  /// 参数保留是为了不改调用方签名。
  void cancelOrStop({required bool isPreparing}) {
    stop();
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
    // 新一轮朗读开始，上一次的失败提示已经过时。
    _lastFailure = null;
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

    for (final rune in text.runes) {
      final char = String.fromCharCode(rune);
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
    super.dispose();
  }
}
