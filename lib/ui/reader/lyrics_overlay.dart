import 'dart:async';
import '../../utils/close_diagnostics.dart';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, visibleForTesting;
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:win32/win32.dart';

import '../../utils/logger.dart';

const _lyricsOverlayTag = 'LyricsOverlay';

/// 悬浮窗的本地偏好。
///
/// 悬浮窗运行在独立 Flutter engine 中，因此这里不依赖阅读器 Provider；
/// 原生悬浮窗的本地样式偏好。
///
/// 原生伴生进程只负责绘制和交互，Flutter 主进程通过 SharedPreferences
/// 持久化样式，并在每次启动伴生进程时通过 IPC 下发。
abstract final class LyricsOverlayPreferences {
  static const _opacityKey = 'lyrics_overlay_opacity';
  static const _contentOpacityKey = 'lyrics_overlay_content_opacity';
  static const _backgroundOpacityKey = 'lyrics_overlay_background_opacity';
  static const _hideTextBackgroundKey = 'lyrics_overlay_hide_text_background';
  static const _fontSizeKey = 'lyrics_overlay_font_size';
  static const _fontFamilyKey = 'lyrics_overlay_font_family';
  static const _lineHeightKey = 'lyrics_overlay_line_height';
  static const _fontBoldKey = 'lyrics_overlay_font_bold';
  static const _fontItalicKey = 'lyrics_overlay_font_italic';
  static const _textAlignKey = 'lyrics_overlay_text_align';
  static const _textColorModeKey = 'lyrics_overlay_text_color_mode';
  static const _alwaysOnTopKey = 'lyrics_overlay_always_on_top';
  static const fontFamilies = <String>[
    'Microsoft YaHei UI',
    'Segoe UI',
    'SimSun',
    'Arial',
  ];

  static Future<LyricsOverlayTextStyle> loadTextStyle() async {
    final prefs = await SharedPreferences.getInstance();
    final hasLegacyOpacity = prefs.containsKey(_opacityKey);
    final legacyOpacity = _readDouble(prefs, _opacityKey, 0.92, 0.3, 1.0);
    final contentOpacity = _readDouble(
      prefs,
      _contentOpacityKey,
      legacyOpacity,
      0.3,
      1.0,
    );
    final backgroundOpacity = _readDouble(
      prefs,
      _backgroundOpacityKey,
      hasLegacyOpacity ? legacyOpacity : 0.62,
      0.0,
      1.0,
    );
    return LyricsOverlayTextStyle(
      opacity: ((contentOpacity + backgroundOpacity) / 2)
          .clamp(0.3, 1.0)
          .toDouble(),
      contentOpacity: contentOpacity,
      backgroundOpacity: backgroundOpacity,
      hideTextBackground: prefs.getBool(_hideTextBackgroundKey) ?? false,
      fontSize: _readDouble(prefs, _fontSizeKey, 16.0, 12.0, 48.0),
      fontFamily: _readFontFamily(prefs.getString(_fontFamilyKey)),
      lineHeight: _readDouble(prefs, _lineHeightKey, 1.5, 1.15, 2.2),
      isBold: prefs.getBool(_fontBoldKey) ?? false,
      isItalic: prefs.getBool(_fontItalicKey) ?? false,
      textAlign: _parseTextAlign(prefs.getString(_textAlignKey)),
      textColorMode: (prefs.getInt(_textColorModeKey) ?? 0).clamp(0, 3),
      alwaysOnTop: prefs.getBool(_alwaysOnTopKey) ?? true,
    );
  }

  static Future<void> saveTextStyle(LyricsOverlayTextStyle style) async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setDouble(_opacityKey, style.opacity),
      prefs.setDouble(_contentOpacityKey, style.contentOpacity),
      prefs.setDouble(_backgroundOpacityKey, style.backgroundOpacity),
      prefs.setBool(_hideTextBackgroundKey, style.hideTextBackground),
      prefs.setDouble(_fontSizeKey, style.fontSize),
      prefs.setString(_fontFamilyKey, style.fontFamily),
      prefs.setDouble(_lineHeightKey, style.lineHeight),
      prefs.setBool(_fontBoldKey, style.isBold),
      prefs.setBool(_fontItalicKey, style.isItalic),
      prefs.setString(_textAlignKey, style.textAlign.name),
      prefs.setInt(_textColorModeKey, style.textColorMode),
      prefs.setBool(_alwaysOnTopKey, style.alwaysOnTop),
    ]);
  }

  static double _readDouble(
    SharedPreferences prefs,
    String key,
    double fallback,
    double minimum,
    double maximum,
  ) {
    final value = prefs.getDouble(key);
    if (value == null || !value.isFinite) return fallback;
    return value.clamp(minimum, maximum).toDouble();
  }

  static String _readFontFamily(String? value) =>
      fontFamilies.contains(value) ? value! : fontFamilies.first;

  static TextAlign _parseTextAlign(String? value) {
    return switch (value) {
      'left' => TextAlign.left,
      'right' => TextAlign.right,
      _ => TextAlign.center,
    };
  }
}

class LyricsOverlayTextStyle {
  const LyricsOverlayTextStyle({
    required this.opacity,
    double? contentOpacity,
    double? backgroundOpacity,
    this.hideTextBackground = false,
    required this.fontSize,
    this.fontFamily = 'Microsoft YaHei UI',
    required this.lineHeight,
    required this.isBold,
    required this.isItalic,
    required this.textAlign,
    this.textColorMode = 0,
    required this.alwaysOnTop,
  }) : contentOpacity = contentOpacity ?? opacity,
       backgroundOpacity = backgroundOpacity ?? opacity;

  /// 折叠状态下“整体透明度”滑杆的值。
  final double opacity;
  final double contentOpacity;
  final double backgroundOpacity;
  final bool hideTextBackground;
  final double fontSize;
  final String fontFamily;
  final double lineHeight;
  final bool isBold;
  final bool isItalic;
  final TextAlign textAlign;

  /// 0 = 跟随主题，1 = 深色，2 = 白色，3 = 暖黄色。
  final int textColorMode;
  final bool alwaysOnTop;

  LyricsOverlayTextStyle copyWith({
    double? opacity,
    double? contentOpacity,
    double? backgroundOpacity,
    bool? hideTextBackground,
    double? fontSize,
    String? fontFamily,
    double? lineHeight,
    bool? isBold,
    bool? isItalic,
    TextAlign? textAlign,
    int? textColorMode,
    bool? alwaysOnTop,
  }) {
    final nextContentOpacity = contentOpacity ?? opacity ?? this.contentOpacity;
    final nextBackgroundOpacity =
        backgroundOpacity ?? opacity ?? this.backgroundOpacity;
    return LyricsOverlayTextStyle(
      opacity:
          opacity ??
          ((nextContentOpacity + nextBackgroundOpacity) / 2)
              .clamp(0.3, 1.0)
              .toDouble(),
      contentOpacity: nextContentOpacity,
      backgroundOpacity: nextBackgroundOpacity,
      hideTextBackground: hideTextBackground ?? this.hideTextBackground,
      fontSize: fontSize ?? this.fontSize,
      fontFamily: LyricsOverlayPreferences._readFontFamily(
        fontFamily ?? this.fontFamily,
      ),
      lineHeight: lineHeight ?? this.lineHeight,
      isBold: isBold ?? this.isBold,
      isItalic: isItalic ?? this.isItalic,
      textAlign: textAlign ?? this.textAlign,
      textColorMode: (textColorMode ?? this.textColorMode).clamp(0, 3),
      alwaysOnTop: alwaysOnTop ?? this.alwaysOnTop,
    );
  }

  static const defaults = LyricsOverlayTextStyle(
    opacity: 0.77,
    contentOpacity: 0.92,
    backgroundOpacity: 0.62,
    fontSize: 16.0,
    fontFamily: 'Microsoft YaHei UI',
    lineHeight: 1.5,
    isBold: false,
    isItalic: false,
    textAlign: TextAlign.center,
    alwaysOnTop: true,
  );
}

void _logOverlayDebug(String message) {
  Logger.module(DebugFlags.overlayKey, message, tag: _lyricsOverlayTag);
}

void _logOverlayWarning(String message, {Object? error}) {
  LogHelper.warning(message, tag: _lyricsOverlayTag, error: error);
}

/// Native companion-process transport. It writes only from an isolate so UI and TTS
/// callbacks never block on a Windows pipe operation.
class _NativeOverlayPipeReady {
  const _NativeOverlayPipeReady(this.commandPort);
  final SendPort commandPort;
}

class _NativeOverlayPipeFailure {
  const _NativeOverlayPipeFailure(this.message);
  final String message;
}

class _NativeOverlayPipeBootstrap {
  const _NativeOverlayPipeBootstrap(this.statusPort);
  final SendPort statusPort;
}

@pragma('vm:entry-point')
void _nativeOverlayPipeWorker(_NativeOverlayPipeBootstrap bootstrap) {
  const pipePath = r'\\.\pipe\legado_overlay_poc_v1';
  var handle = INVALID_HANDLE_VALUE;
  for (var attempt = 0; attempt < 100; attempt++) {
    final name = pipePath.toNativeUtf16();
    try {
      // win32 6 起 CreateFile 返回 Win32Result<HANDLE>，句柄在 .value 里；
      // 枚举参数是扩展类型（0 → FILE_SHARE_NONE，NULL → null）。
      handle = CreateFile(
        PCWSTR(name),
        GENERIC_READ | GENERIC_WRITE,
        FILE_SHARE_NONE,
        nullptr,
        OPEN_EXISTING,
        FILE_ATTRIBUTE_NORMAL,
        null,
      ).value;
    } finally {
      calloc.free(name);
    }
    if (handle.isValid) break;
    sleep(const Duration(milliseconds: 50));
  }
  if (!handle.isValid) {
    bootstrap.statusPort.send(
      const _NativeOverlayPipeFailure(
        'Native overlay pipe connection timed out.',
      ),
    );
    return;
  }
  final commands = ReceivePort();
  bootstrap.statusPort.send(_NativeOverlayPipeReady(commands.sendPort));
  commands.listen((message) {
    if (message == null) {
      CloseHandle(handle);
      commands.close();
      return;
    }
    if (message is! String) return;
    final bytes = Uint8List.fromList(utf8.encode('$message\n'));
    final buffer = calloc<Uint8>(bytes.length);
    final written = calloc<Uint32>();
    try {
      buffer.asTypedList(bytes.length).setAll(0, bytes);
      // win32 6 起 WriteFile 返回 Win32Result<bool>，错误码在 .error 里，
      // 由原生侧原子捕获，比事后再调 GetLastError() 可靠。
      final result = WriteFile(handle, buffer, bytes.length, written, nullptr);
      if (!result.value || written.value != bytes.length) {
        bootstrap.statusPort.send(
          _NativeOverlayPipeFailure('WriteFile pipe failed: ${result.error}'),
        );
      }
    } finally {
      calloc.free(buffer);
      calloc.free(written);
    }
  });
}

class LyricsOverlayService {
  static Process? _process;
  static ReceivePort? _statusPort;
  static Isolate? _worker;
  static SendPort? _commandPort;
  static StreamSubscription<String>? _stdoutSubscription;
  static StreamSubscription<String>? _stderrSubscription;
  static Future<void>? _pendingShow;
  static Future<void>? _pendingShutdown;
  static bool _isVisible = false;
  static final ValueNotifier<bool> _visibilityNotifier = ValueNotifier(false);
  static int _requestSequence = 0;
  static FutureOr<void> Function(String action)? _actionHandler;
  static Future<void> _nativeActionQueue = Future<void>.value();
  static Timer? _nativeStylePersistTimer;
  static LyricsOverlayTextStyle? _pendingNativeStyle;
  static bool? _lastPlayingState;
  static List<String>? _lastLyricsSentences;
  static int _lastLyricsIndex = -1;
  static void Function(Map<String, Object> message)? _sendObserverForTest;

  static bool get isVisible => _isVisible;
  static ValueListenable<bool> get visibilityListenable => _visibilityNotifier;

  static String get _nativeDiagnosticLogPath {
    final localAppData = Platform.environment['LOCALAPPDATA'];
    if (localAppData == null || localAppData.isEmpty) {
      return 'overlay_native.log';
    }
    return '$localAppData${Platform.pathSeparator}LegadoWindows'
        '${Platform.pathSeparator}overlay_native.log';
  }

  static void _setVisible(bool visible) {
    if (_isVisible == visible) return;
    _isVisible = visible;
    _visibilityNotifier.value = visible;
  }

  static void setActionHandler(
    FutureOr<void> Function(String action)? handler,
  ) {
    _actionHandler = handler;
  }

  @visibleForTesting
  static void handleNativeProcessLineForTest(String line) {
    _handleNativeProcessLine(line);
  }

  @visibleForTesting
  static Future<void> drainNativeActionsForTest() => _nativeActionQueue;

  @visibleForTesting
  static void setVisibleForTest(bool visible) {
    if (!visible) _resetSyncedContent();
    _setVisible(visible);
  }

  @visibleForTesting
  static void setSendObserverForTest(
    void Function(Map<String, Object> message)? observer,
  ) {
    _sendObserverForTest = observer;
  }

  static Future<void> show() {
    final pending = _pendingShow;
    if (pending != null) return pending;
    late final Future<void> future;
    future = _show().whenComplete(() {
      if (identical(_pendingShow, future)) _pendingShow = null;
    });
    _pendingShow = future;
    return future;
  }

  static Future<void> _show() async {
    if (_isVisible) return;
    final pendingShutdown = _pendingShutdown;
    if (pendingShutdown != null) {
      await pendingShutdown;
    }
    if (!Platform.isWindows) {
      _logOverlayWarning('[原生悬浮窗] 当前平台不支持 Windows 伴生窗口');
      return;
    }

    final executable = File(
      Platform.environment['LEGADO_NATIVE_OVERLAY_EXE'] ??
          '${File(Platform.resolvedExecutable).parent.path}${Platform.pathSeparator}legado_overlay_poc.exe',
    );
    if (!await executable.exists()) {
      _logOverlayWarning('[原生悬浮窗] 未找到伴生程序: ${executable.path}');
      return;
    }

    try {
      final textStyle = await LyricsOverlayPreferences.loadTextStyle();
      final process = await Process.start(executable.path, <String>[
        '--managed',
        '--parent-pid=$pid',
      ]);
      _process = process;
      CloseDiagnostics.event(
        'overlay_process_started',
        fields: {'childPid': process.pid},
      );
      _stdoutSubscription = process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            _handleNativeProcessLine,
            onError: (Object error, StackTrace stackTrace) {
              _logOverlayWarning('[NativeOverlay] stdout failed', error: error);
            },
          );
      _stderrSubscription = process.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            (line) => _logOverlayWarning('[NativeOverlay] stderr: $line'),
            onError: (Object error, StackTrace stackTrace) {
              _logOverlayWarning(
                '[NativeOverlay] stderr read failed',
                error: error,
              );
            },
          );
      process.exitCode.then((code) {
        CloseDiagnostics.event(
          'overlay_process_exit_observed',
          fields: {'childPid': process.pid, 'exitCode': code},
        );
        if (!identical(_process, process)) return;
        if (code == 0) {
          _logOverlayDebug('[NativeOverlay] companion exited normally');
        } else {
          _logOverlayWarning(
            '[NativeOverlay] companion exited unexpectedly: code=$code, '
            'diagnosticLog=$_nativeDiagnosticLogPath',
          );
        }
        _clearTransport(killProcess: false);
      });

      final commandPort = await _connectPipe();
      if (!identical(_process, process)) return;
      _commandPort = commandPort;
      _resetSyncedContent();
      _setVisible(true);
      _send({
        'version': 1,
        'type': 'hello',
        'requestId': _nextRequestId(),
        // Dart keeps the command pipe write-only. Native interaction/style
        // events are returned through the process stdout stream.
        'receiveEvents': false,
      });
      _send({
        'version': 1,
        'type': 'style',
        'requestId': _nextRequestId(),
        'style': {
          'fontSize': textStyle.fontSize.round().clamp(12, 48),
          'fontFamily': textStyle.fontFamily,
          'opacity': textStyle.opacity,
          'contentOpacity': textStyle.contentOpacity,
          'backgroundOpacity': textStyle.backgroundOpacity,
          'hideTextBackground': textStyle.hideTextBackground,
          'lineHeight': textStyle.lineHeight,
          'bold': textStyle.isBold,
          'italic': textStyle.isItalic,
          'textAlign': switch (textStyle.textAlign) {
            TextAlign.left => 0,
            TextAlign.right => 2,
            _ => 1,
          },
          'textColorMode': textStyle.textColorMode,
          'alwaysOnTop': textStyle.alwaysOnTop,
        },
      });
      _send({'version': 1, 'type': 'show', 'requestId': _nextRequestId()});
      _logOverlayDebug('[原生悬浮窗] 已接入真实听书流程');
    } catch (error) {
      _logOverlayWarning('[原生悬浮窗] 启动失败', error: error);
      await _clearTransport(killProcess: true);
    }
  }

  static Future<SendPort> _connectPipe() async {
    final statusPort = ReceivePort();
    _statusPort = statusPort;
    final completer = Completer<SendPort>();
    statusPort.listen((message) {
      if (message is _NativeOverlayPipeReady && !completer.isCompleted) {
        completer.complete(message.commandPort);
      } else if (message is _NativeOverlayPipeFailure &&
          !completer.isCompleted) {
        completer.completeError(StateError(message.message));
      } else if (message is _NativeOverlayPipeFailure) {
        _logOverlayWarning('[原生悬浮窗] 管道写入失败', error: message.message);
      }
    });
    _worker = await Isolate.spawn<_NativeOverlayPipeBootstrap>(
      _nativeOverlayPipeWorker,
      _NativeOverlayPipeBootstrap(statusPort.sendPort),
    );
    return completer.future.timeout(const Duration(seconds: 6));
  }

  static Future<void> hide() {
    final process = _process;
    _setVisible(false);
    _send({'version': 1, 'type': 'shutdown', 'requestId': _nextRequestId()});

    // Detach immediately so closing the overlay never stalls the reader UI.
    // Give the child a short grace period in the background, then force-kill
    // only that captured process if its native message loop has not exited.
    unawaited(_clearTransport(killProcess: false, allowCommandDrain: true));
    if (process != null) {
      _trackPendingShutdown(process);
    }
    return Future<void>.value();
  }

  static void _trackPendingShutdown(Process process) {
    late final Future<void> shutdown;
    shutdown = _terminateProcessAfterGrace(process).whenComplete(() {
      if (identical(_pendingShutdown, shutdown)) {
        _pendingShutdown = null;
      }
    });
    _pendingShutdown = shutdown;
    unawaited(shutdown);
  }

  static Future<void> _terminateProcessAfterGrace(Process process) async {
    try {
      await process.exitCode.timeout(const Duration(milliseconds: 250));
      return;
    } on TimeoutException {
      process.kill();
    } catch (error) {
      _logOverlayWarning(
        '[NativeOverlay] failed while waiting for child shutdown',
        error: error,
      );
      process.kill();
    }

    try {
      await process.exitCode.timeout(const Duration(milliseconds: 250));
    } catch (error) {
      _logOverlayWarning(
        '[NativeOverlay] child did not exit after force termination',
        error: error,
      );
    }
  }

  static void updateLyrics(List<String> sentences, int currentSentenceIndex) {
    if (!_isVisible ||
        currentSentenceIndex < 0 ||
        currentSentenceIndex >= sentences.length) {
      return;
    }
    if (identical(_lastLyricsSentences, sentences) &&
        _lastLyricsIndex == currentSentenceIndex) {
      return;
    }
    const contextRadius = 32;
    final start = (currentSentenceIndex - contextRadius)
        .clamp(0, sentences.length)
        .toInt();
    final end = (currentSentenceIndex + contextRadius + 1)
        .clamp(0, sentences.length)
        .toInt();
    final lines = <Map<String, Object>>[];
    for (var index = start; index < end; index++) {
      final text = sentences[index].trim();
      if (text.isEmpty) continue;
      lines.add({'index': index, 'text': text});
    }
    if (lines.isEmpty) return;
    if (_send({
      'version': 1,
      'type': 'lyrics',
      'requestId': _nextRequestId(),
      'currentIndex': currentSentenceIndex,
      'lines': lines,
    })) {
      _lastLyricsSentences = sentences;
      _lastLyricsIndex = currentSentenceIndex;
    }
  }

  static void setPlaying(bool playing) {
    if (!_isVisible || _lastPlayingState == playing) return;
    if (_send({
      'version': 1,
      'type': 'playback',
      'requestId': _nextRequestId(),
      'playing': playing,
    })) {
      _lastPlayingState = playing;
    }
  }

  static bool _send(Map<String, Object> message) {
    final commandPort = _commandPort;
    final observer = _sendObserverForTest;
    if (commandPort == null && observer == null) return false;
    observer?.call(Map<String, Object>.unmodifiable(message));
    commandPort?.send(jsonEncode(message));
    return true;
  }

  static void _resetSyncedContent() {
    _lastPlayingState = null;
    _lastLyricsSentences = null;
    _lastLyricsIndex = -1;
  }

  static String _nextRequestId() {
    _requestSequence = (_requestSequence + 1) & 0x7fffffff;
    return '${DateTime.now().microsecondsSinceEpoch}-$_requestSequence';
  }

  static void _handleNativeProcessLine(String line) {
    try {
      final decoded = jsonDecode(line);
      if (decoded is! Map) return;
      final type = decoded['type']?.toString();
      if (type == 'closed') {
        final reason = decoded['reason']?.toString() ?? 'unknown';
        _logOverlayDebug(
          '[NativeOverlay] native window closed: reason=$reason',
        );
        _clearTransport(killProcess: false);
        return;
      }
      if (type == 'styleChanged') {
        final style = _decodeNativeStyle(decoded['style']);
        if (style == null) {
          _logOverlayWarning('[NativeOverlay] invalid styleChanged payload');
          return;
        }
        _pendingNativeStyle = style;
        _nativeStylePersistTimer?.cancel();
        _nativeStylePersistTimer = Timer(
          const Duration(milliseconds: 160),
          () => unawaited(_persistPendingNativeStyle()),
        );
        return;
      }

      final action = decoded['action']?.toString();
      if (type != 'action' || action == null || action.isEmpty) return;
      _queueNativeAction(action);
    } catch (error) {
      _logOverlayWarning(
        '[NativeOverlay] malformed stdout: $line',
        error: error,
      );
    }
  }

  static void _queueNativeAction(String action) {
    _logOverlayDebug('[NativeOverlay] action=$action');
    final handler = _actionHandler;
    if (handler == null) return;
    // Native stdout can deliver several clicks in the same event-loop turn.
    // Serialize TTS operations so stop/pause/seek calls never overlap inside
    // Windows audio plugins, which is especially important for online TTS.
    _nativeActionQueue = _nativeActionQueue
        .then((_) => Future<void>.sync(() async => handler(action)))
        .catchError((Object error, StackTrace stackTrace) {
          _logOverlayWarning(
            '[NativeOverlay] action handler failed',
            error: error,
          );
        });
  }

  static LyricsOverlayTextStyle? _decodeNativeStyle(Object? value) {
    if (value is! Map) return null;
    final opacity = (value['opacity'] as num?)?.toDouble();
    final contentOpacity =
        (value['contentOpacity'] as num?)?.toDouble() ?? opacity;
    final backgroundOpacity =
        (value['backgroundOpacity'] as num?)?.toDouble() ?? opacity;
    final fontSize = (value['fontSize'] as num?)?.toDouble();
    final fontFamily = value['fontFamily']?.toString();
    final lineHeight = (value['lineHeight'] as num?)?.toDouble();
    final bold = value['bold'];
    final italic = value['italic'];
    final textAlign = (value['textAlign'] as num?)?.toInt();
    final textColorMode = (value['textColorMode'] as num?)?.toInt() ?? 0;
    final alwaysOnTop = value['alwaysOnTop'];
    final hideTextBackground = value['hideTextBackground'] ?? false;
    if (opacity == null ||
        !opacity.isFinite ||
        contentOpacity == null ||
        !contentOpacity.isFinite ||
        backgroundOpacity == null ||
        !backgroundOpacity.isFinite ||
        fontSize == null ||
        !fontSize.isFinite ||
        lineHeight == null ||
        !lineHeight.isFinite ||
        bold is! bool ||
        italic is! bool ||
        textAlign == null ||
        hideTextBackground is! bool ||
        alwaysOnTop is! bool) {
      return null;
    }
    return LyricsOverlayTextStyle(
      opacity: ((contentOpacity + backgroundOpacity) / 2)
          .clamp(0.3, 1.0)
          .toDouble(),
      contentOpacity: contentOpacity.clamp(0.3, 1.0).toDouble(),
      backgroundOpacity: backgroundOpacity.clamp(0.0, 1.0).toDouble(),
      hideTextBackground: hideTextBackground,
      fontSize: fontSize.clamp(12.0, 48.0).toDouble(),
      fontFamily: LyricsOverlayPreferences._readFontFamily(fontFamily),
      lineHeight: lineHeight.clamp(1.15, 2.2).toDouble(),
      isBold: bold,
      isItalic: italic,
      textAlign: switch (textAlign) {
        0 => TextAlign.left,
        2 => TextAlign.right,
        _ => TextAlign.center,
      },
      textColorMode: textColorMode.clamp(0, 3),
      alwaysOnTop: alwaysOnTop,
    );
  }

  static Future<void> _persistPendingNativeStyle() async {
    _nativeStylePersistTimer?.cancel();
    _nativeStylePersistTimer = null;
    final style = _pendingNativeStyle;
    _pendingNativeStyle = null;
    if (style != null) {
      await _persistNativeStyle(style);
    }
  }

  static Future<void> _persistNativeStyle(LyricsOverlayTextStyle style) async {
    try {
      await LyricsOverlayPreferences.saveTextStyle(style);
      _logOverlayDebug(
        '[NativeOverlay] settings synced: opacity=${style.opacity.toStringAsFixed(2)}, '
        'content=${style.contentOpacity.toStringAsFixed(2)}, '
        'background=${style.backgroundOpacity.toStringAsFixed(2)}, '
        'font=${style.fontSize.toStringAsFixed(0)}, line=${style.lineHeight.toStringAsFixed(2)}, '
        'textColor=${style.textColorMode}',
      );
    } catch (error) {
      _logOverlayWarning(
        '[NativeOverlay] failed to persist native overlay settings',
        error: error,
      );
    }
  }

  static Future<void> _clearTransport({
    required bool killProcess,
    bool allowCommandDrain = false,
  }) {
    _nativeStylePersistTimer?.cancel();
    _nativeStylePersistTimer = null;
    final pendingStyle = _pendingNativeStyle;
    _pendingNativeStyle = null;

    final commandPort = _commandPort;
    final stdoutSubscription = _stdoutSubscription;
    final stderrSubscription = _stderrSubscription;
    final worker = _worker;
    final statusPort = _statusPort;
    final process = _process;

    // Clear global references before doing any asynchronous cleanup. This
    // prevents an old child process from blocking or tearing down a new show().
    _commandPort = null;
    _stdoutSubscription = null;
    _stderrSubscription = null;
    _worker = null;
    _statusPort = null;
    _process = null;
    _resetSyncedContent();
    _setVisible(false);

    commandPort?.send(null);
    if (allowCommandDrain && worker != null) {
      unawaited(_stopDetachedWorkerAfterDrain(worker));
    } else {
      worker?.kill(priority: Isolate.immediate);
    }
    statusPort?.close();
    if (killProcess && process != null) {
      process.kill();
    }

    unawaited(
      _finishTransportCleanup(
        stdoutSubscription,
        stderrSubscription,
        pendingStyle,
      ),
    );
    return Future<void>.value();
  }

  static Future<void> _stopDetachedWorkerAfterDrain(Isolate worker) async {
    // shutdown and the following null sentinel are sent in FIFO order. Keep the
    // writer isolate alive briefly so both messages reach the native pipe.
    await Future<void>.delayed(const Duration(milliseconds: 100));
    worker.kill(priority: Isolate.immediate);
  }

  static Future<void> _finishTransportCleanup(
    StreamSubscription<String>? stdoutSubscription,
    StreamSubscription<String>? stderrSubscription,
    LyricsOverlayTextStyle? pendingStyle,
  ) async {
    try {
      await Future.wait<void>([
        if (stdoutSubscription != null) stdoutSubscription.cancel(),
        if (stderrSubscription != null) stderrSubscription.cancel(),
        if (pendingStyle != null) _persistNativeStyle(pendingStyle),
      ]);
    } catch (error) {
      _logOverlayWarning(
        '[NativeOverlay] background transport cleanup failed',
        error: error,
      );
    }
  }
}
