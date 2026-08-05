import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, visibleForTesting;
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:win32/win32.dart';

import '../../utils/logger.dart';

const _lyricsOverlayTag = 'LyricsOverlay';

/// 悬浮窗的本地偏好。
///
/// 悬浮窗运行在独立 Flutter engine 中，因此这里不依赖阅读器 Provider；
/// 主窗口和子窗口都通过 SharedPreferences 使用同一份轻量配置。
abstract final class LyricsOverlayPreferences {
  static const Rect defaultFrame = Rect.fromLTWH(160, 50, 640, 140);

  static const _frameLeftKey = 'lyrics_overlay_frame_left';
  static const _frameTopKey = 'lyrics_overlay_frame_top';
  static const _frameWidthKey = 'lyrics_overlay_frame_width';
  static const _frameHeightKey = 'lyrics_overlay_frame_height';
  static const _opacityKey = 'lyrics_overlay_opacity';
  static const _contentOpacityKey = 'lyrics_overlay_content_opacity';
  static const _backgroundOpacityKey = 'lyrics_overlay_background_opacity';
  static const _fontSizeKey = 'lyrics_overlay_font_size';
  static const _lineHeightKey = 'lyrics_overlay_line_height';
  static const _fontBoldKey = 'lyrics_overlay_font_bold';
  static const _fontItalicKey = 'lyrics_overlay_font_italic';
  static const _textAlignKey = 'lyrics_overlay_text_align';
  static const _alwaysOnTopKey = 'lyrics_overlay_always_on_top';

  static Future<Rect> loadFrame() async {
    final prefs = await SharedPreferences.getInstance();
    final left = prefs.getDouble(_frameLeftKey);
    final top = prefs.getDouble(_frameTopKey);
    final width = prefs.getDouble(_frameWidthKey);
    final height = prefs.getDouble(_frameHeightKey);
    if (left == null ||
        top == null ||
        width == null ||
        height == null ||
        !left.isFinite ||
        !top.isFinite ||
        !width.isFinite ||
        !height.isFinite) {
      return defaultFrame;
    }

    // 防止旧配置、显示器变化或异常数据把窗口放到极端不可见的位置。
    return Rect.fromLTWH(
      left.clamp(-10000.0, 10000.0).toDouble(),
      top.clamp(-10000.0, 10000.0).toDouble(),
      width.clamp(320.0, 1280.0).toDouble(),
      height.clamp(110.0, 720.0).toDouble(),
    );
  }

  static Future<void> saveFrame(Rect frame) async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setDouble(_frameLeftKey, frame.left),
      prefs.setDouble(_frameTopKey, frame.top),
      prefs.setDouble(_frameWidthKey, frame.width),
      prefs.setDouble(_frameHeightKey, frame.height),
    ]);
  }

  static Future<LyricsOverlayTextStyle> loadTextStyle() async {
    final prefs = await SharedPreferences.getInstance();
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
      legacyOpacity,
      0.0,
      1.0,
    );
    return LyricsOverlayTextStyle(
      opacity: ((contentOpacity + backgroundOpacity) / 2)
          .clamp(0.3, 1.0)
          .toDouble(),
      contentOpacity: contentOpacity,
      backgroundOpacity: backgroundOpacity,
      fontSize: _readDouble(prefs, _fontSizeKey, 16.0, 12.0, 48.0),
      lineHeight: _readDouble(prefs, _lineHeightKey, 1.5, 1.15, 2.2),
      isBold: prefs.getBool(_fontBoldKey) ?? false,
      isItalic: prefs.getBool(_fontItalicKey) ?? false,
      textAlign: _parseTextAlign(prefs.getString(_textAlignKey)),
      alwaysOnTop: prefs.getBool(_alwaysOnTopKey) ?? true,
    );
  }

  static Future<void> saveTextStyle(LyricsOverlayTextStyle style) async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setDouble(_opacityKey, style.opacity),
      prefs.setDouble(_contentOpacityKey, style.contentOpacity),
      prefs.setDouble(_backgroundOpacityKey, style.backgroundOpacity),
      prefs.setDouble(_fontSizeKey, style.fontSize),
      prefs.setDouble(_lineHeightKey, style.lineHeight),
      prefs.setBool(_fontBoldKey, style.isBold),
      prefs.setBool(_fontItalicKey, style.isItalic),
      prefs.setString(_textAlignKey, style.textAlign.name),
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
    required this.fontSize,
    required this.lineHeight,
    required this.isBold,
    required this.isItalic,
    required this.textAlign,
    required this.alwaysOnTop,
  }) : contentOpacity = contentOpacity ?? opacity,
       backgroundOpacity = backgroundOpacity ?? opacity;

  /// 折叠状态下“整体透明度”滑杆的值。
  final double opacity;
  final double contentOpacity;
  final double backgroundOpacity;
  final double fontSize;
  final double lineHeight;
  final bool isBold;
  final bool isItalic;
  final TextAlign textAlign;
  final bool alwaysOnTop;

  LyricsOverlayTextStyle copyWith({
    double? opacity,
    double? contentOpacity,
    double? backgroundOpacity,
    double? fontSize,
    double? lineHeight,
    bool? isBold,
    bool? isItalic,
    TextAlign? textAlign,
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
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      isBold: isBold ?? this.isBold,
      isItalic: isItalic ?? this.isItalic,
      textAlign: textAlign ?? this.textAlign,
      alwaysOnTop: alwaysOnTop ?? this.alwaysOnTop,
    );
  }

  static const defaults = LyricsOverlayTextStyle(
    opacity: 0.92,
    fontSize: 16.0,
    lineHeight: 1.5,
    isBold: false,
    isItalic: false,
    textAlign: TextAlign.center,
    alwaysOnTop: true,
  );
}

/// 悬浮窗子进程拥有独立内存日志；启用后将关键诊断转发到主窗口的日志查看页。
class LyricsOverlayDiagnostics {
  static bool _forwardToMain = false;

  static void enableChildLogForwarding() {
    _forwardToMain = true;
  }

  static void forward(String level, String message, {Object? error}) {
    if (!_forwardToMain) return;
    if (level == 'debug' && !LogConfig.isDebugEnabled(DebugFlags.overlayKey)) {
      return;
    }
    DesktopMultiWindow.invokeMethod(0, 'overlay_log', {
      'level': level,
      'message': message,
      if (error != null) 'error': error.toString(),
    }).catchError((_) {});
  }
}

void _logOverlayDebug(String message) {
  Logger.module(DebugFlags.overlayKey, message, tag: _lyricsOverlayTag);
  LyricsOverlayDiagnostics.forward('debug', message);
}

void _logOverlayWarning(String message, {Object? error}) {
  LogHelper.warning(message, tag: _lyricsOverlayTag, error: error);
  LyricsOverlayDiagnostics.forward('warning', message, error: error);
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
      handle = CreateFile(
        name,
        GENERIC_READ | GENERIC_WRITE,
        0,
        nullptr,
        OPEN_EXISTING,
        FILE_ATTRIBUTE_NORMAL,
        NULL,
      );
    } finally {
      calloc.free(name);
    }
    if (handle != INVALID_HANDLE_VALUE) break;
    sleep(const Duration(milliseconds: 50));
  }
  if (handle == INVALID_HANDLE_VALUE) {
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
      final success = WriteFile(handle, buffer, bytes.length, written, nullptr);
      if (success == 0 || written.value != bytes.length) {
        bootstrap.statusPort.send(
          _NativeOverlayPipeFailure('WriteFile pipe failed: ${GetLastError()}'),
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
        if (!identical(_process, process)) return;
        _logOverlayDebug('[原生悬浮窗] 伴生进程退出: code=$code');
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
          'opacity': textStyle.opacity,
          'contentOpacity': textStyle.contentOpacity,
          'backgroundOpacity': textStyle.backgroundOpacity,
          'lineHeight': textStyle.lineHeight,
          'bold': textStyle.isBold,
          'italic': textStyle.isItalic,
          'textAlign': switch (textStyle.textAlign) {
            TextAlign.left => 0,
            TextAlign.right => 2,
            _ => 1,
          },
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

  static void markClosedByChild() {
    _clearTransport(killProcess: false);
  }

  static Future<void> saveFrame(Rect frame) {
    return LyricsOverlayPreferences.saveFrame(frame);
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
        _logOverlayDebug('[NativeOverlay] native window closed');
        markClosedByChild();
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
    final lineHeight = (value['lineHeight'] as num?)?.toDouble();
    final bold = value['bold'];
    final italic = value['italic'];
    final textAlign = (value['textAlign'] as num?)?.toInt();
    final alwaysOnTop = value['alwaysOnTop'];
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
        alwaysOnTop is! bool) {
      return null;
    }
    return LyricsOverlayTextStyle(
      opacity: ((contentOpacity + backgroundOpacity) / 2)
          .clamp(0.3, 1.0)
          .toDouble(),
      contentOpacity: contentOpacity.clamp(0.3, 1.0).toDouble(),
      backgroundOpacity: backgroundOpacity.clamp(0.0, 1.0).toDouble(),
      fontSize: fontSize.clamp(12.0, 48.0).toDouble(),
      lineHeight: lineHeight.clamp(1.15, 2.2).toDouble(),
      isBold: bold,
      isItalic: italic,
      textAlign: switch (textAlign) {
        0 => TextAlign.left,
        2 => TextAlign.right,
        _ => TextAlign.center,
      },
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
        'font=${style.fontSize.toStringAsFixed(0)}, line=${style.lineHeight.toStringAsFixed(2)}',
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

/// 悬浮窗子窗口的独立应用。
class LyricsOverlayApp extends StatelessWidget {
  const LyricsOverlayApp({required this.windowController, super.key});

  final WindowController windowController;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: _LyricsWindowBody(windowController: windowController),
    );
  }
}

class _LyricsWindowBody extends StatefulWidget {
  const _LyricsWindowBody({required this.windowController});

  final WindowController windowController;

  @override
  State<_LyricsWindowBody> createState() => _LyricsWindowBodyState();
}

class _LyricsWindowBodyState extends State<_LyricsWindowBody> {
  static const _bgColor1 = Color(0xFFBBDEFB);
  static const _bgColor2 = Color(0xFF90CAF9);
  static const _accentColor = Color(0xFF1565C0);

  static const _textSecondary = Color(0x99000000);

  List<String> _lyricsLines = const [];
  int _activeLyricsIndex = -1;
  bool _isPlaying = false;
  bool _showSettings = false;
  bool _isClosing = false;
  bool _closeNotificationSent = false;
  double _opacity = LyricsOverlayTextStyle.defaults.opacity;
  double _contentOpacity = LyricsOverlayTextStyle.defaults.contentOpacity;
  double _backgroundOpacity = LyricsOverlayTextStyle.defaults.backgroundOpacity;
  bool _showOpacityDetails = false;
  double _fontSize = LyricsOverlayTextStyle.defaults.fontSize;
  double _lineHeight = LyricsOverlayTextStyle.defaults.lineHeight;
  bool _isBold = LyricsOverlayTextStyle.defaults.isBold;
  bool _isItalic = LyricsOverlayTextStyle.defaults.isItalic;
  TextAlign _textAlign = LyricsOverlayTextStyle.defaults.textAlign;
  bool _alwaysOnTop = LyricsOverlayTextStyle.defaults.alwaysOnTop;
  Rect _frame = LyricsOverlayPreferences.defaultFrame;
  Timer? _frameUpdateTimer;
  Timer? _framePersistTimer;
  Timer? _textStylePersistTimer;
  bool _frameUpdateInFlight = false;
  bool _frameUpdateQueued = false;
  Rect? _resizeStartFrame;
  Offset? _resizeStartPosition;

  @override
  void initState() {
    super.initState();
    DesktopMultiWindow.setMethodHandler(_handleMessage);
    unawaited(_loadPreferences());
    _logOverlayDebug('[悬浮窗子窗口] 已注册消息处理器');
  }

  Future<void> _loadPreferences() async {
    try {
      final frame = await LyricsOverlayPreferences.loadFrame();
      final textStyle = await LyricsOverlayPreferences.loadTextStyle();
      if (!mounted) return;
      setState(() {
        _frame = frame;
        _opacity = textStyle.opacity;
        _contentOpacity = textStyle.contentOpacity;
        _backgroundOpacity = textStyle.backgroundOpacity;
        _fontSize = textStyle.fontSize;
        _lineHeight = textStyle.lineHeight;
        _isBold = textStyle.isBold;
        _isItalic = textStyle.isItalic;
        _textAlign = textStyle.textAlign;
        _alwaysOnTop = textStyle.alwaysOnTop;
      });
      await widget.windowController.setAlwaysOnTop(_alwaysOnTop);
      _logOverlayDebug('[悬浮窗子窗口] 已恢复窗口与字体设置: frame=$frame, top=$_alwaysOnTop');
    } catch (error) {
      _logOverlayWarning('[悬浮窗子窗口] 读取设置失败，继续使用默认值', error: error);
    }
  }

  @override
  void dispose() {
    _frameUpdateTimer?.cancel();
    _framePersistTimer?.cancel();
    _textStylePersistTimer?.cancel();
    _persistFrame();
    _saveTextStyle(immediately: true);
    unawaited(_notifyOverlayClosed());
    DesktopMultiWindow.setMethodHandler(null);
    super.dispose();
  }

  Future<dynamic> _handleMessage(MethodCall call, int fromWindowId) async {
    if (call.method == 'ping') return 'pong';
    if (!mounted) return null;

    switch (call.method) {
      case 'updateText':
        final text = call.arguments as String? ?? '';
        setState(() {
          _lyricsLines = text.trim().isEmpty ? const [] : [text];
          _activeLyricsIndex = _lyricsLines.isEmpty ? -1 : 0;
        });
        _logOverlayDebug('[悬浮窗子窗口] 正文更新: length=${text.length}');
        break;
      case 'updateLyrics':
        final payload = call.arguments is Map
            ? Map<Object?, Object?>.from(call.arguments as Map)
            : const <Object?, Object?>{};
        final rawLines = payload['lines'];
        final lines = rawLines is List
            ? rawLines
                  .map((line) => line.toString().trim())
                  .where((line) => line.isNotEmpty)
                  .toList(growable: false)
            : const <String>[];
        final activeIndex = (payload['activeIndex'] as num?)?.toInt() ?? -1;
        setState(() {
          _lyricsLines = lines;
          _activeLyricsIndex = activeIndex.clamp(
            0,
            lines.isEmpty ? 0 : lines.length - 1,
          );
        });
        _logOverlayDebug(
          '[悬浮窗子窗口] 歌词上下文更新: lines=${lines.length}, active=$_activeLyricsIndex',
        );
        break;
      case 'setPlaying':
        final playing = call.arguments as bool? ?? false;
        setState(() => _isPlaying = playing);
        _logOverlayDebug('[悬浮窗子窗口] 播放状态: $playing');
        break;
      default:
        _logOverlayWarning('[悬浮窗子窗口] 未知消息: ${call.method}');
    }
    return null;
  }

  void _moveWindow(DragUpdateDetails details) {
    _frame = _frame.shift(details.delta);
    _queueFrameUpdate();
    _scheduleFramePersist();
  }

  void _scheduleFramePersist() {
    _framePersistTimer?.cancel();
    _framePersistTimer = Timer(
      const Duration(milliseconds: 350),
      _persistFrame,
    );
  }

  void _persistFrame() {
    _framePersistTimer?.cancel();
    _framePersistTimer = null;
    final frame = _frame;
    unawaited(_persistFrameToStorage(frame));
    unawaited(
      DesktopMultiWindow.invokeMethod(0, 'overlay_frame_changed', {
        'left': frame.left,
        'top': frame.top,
        'width': frame.width,
        'height': frame.height,
      }).catchError((_) {}),
    );
  }

  Future<void> _persistFrameToStorage(Rect frame) async {
    try {
      await LyricsOverlayPreferences.saveFrame(frame);
    } catch (error) {
      _logOverlayWarning('[悬浮窗子窗口] 保存窗口位置失败', error: error);
    }
  }

  Future<void> _notifyOverlayClosed() async {
    if (_closeNotificationSent) return;
    _closeNotificationSent = true;
    await _sendControl('overlay_closed');
  }

  LyricsOverlayTextStyle get _textStyle => LyricsOverlayTextStyle(
    opacity: _opacity,
    contentOpacity: _contentOpacity,
    backgroundOpacity: _backgroundOpacity,
    fontSize: _fontSize,
    lineHeight: _lineHeight,
    isBold: _isBold,
    isItalic: _isItalic,
    textAlign: _textAlign,
    alwaysOnTop: _alwaysOnTop,
  );

  void _saveTextStyle({bool immediately = false}) {
    _textStylePersistTimer?.cancel();
    if (immediately) {
      unawaited(_persistTextStyle());
      return;
    }
    _textStylePersistTimer = Timer(
      const Duration(milliseconds: 250),
      () => unawaited(_persistTextStyle()),
    );
  }

  Future<void> _persistTextStyle() async {
    try {
      await LyricsOverlayPreferences.saveTextStyle(_textStyle);
    } catch (error) {
      _logOverlayWarning('[悬浮窗子窗口] 保存字体设置失败', error: error);
    }
  }

  void _startResize(DragStartDetails details) {
    _resizeStartFrame = _frame;
    _resizeStartPosition = details.globalPosition;
    _logOverlayDebug('[悬浮窗子窗口] 开始缩放: frame=$_frame');
  }

  void _resizeWindow(DragUpdateDetails details) {
    final startFrame = _resizeStartFrame;
    final startPosition = _resizeStartPosition;
    if (startFrame == null || startPosition == null) return;
    final width =
        (startFrame.width + details.globalPosition.dx - startPosition.dx)
            .clamp(320.0, 1280.0)
            .toDouble();
    final height =
        (startFrame.height + details.globalPosition.dy - startPosition.dy)
            .clamp(110.0, 720.0)
            .toDouble();
    _frame = Rect.fromLTWH(startFrame.left, startFrame.top, width, height);
    _queueFrameUpdate();
    _scheduleFramePersist();
  }

  void _queueFrameUpdate() {
    _frameUpdateQueued = true;
    if (_frameUpdateTimer?.isActive ?? false) return;
    _frameUpdateTimer = Timer(const Duration(milliseconds: 24), () {
      _frameUpdateTimer = null;
      unawaited(_flushFrameUpdate());
    });
  }

  Future<void> _flushFrameUpdate() async {
    if (!mounted || _frameUpdateInFlight || !_frameUpdateQueued) return;
    _frameUpdateInFlight = true;
    try {
      while (mounted && _frameUpdateQueued) {
        _frameUpdateQueued = false;
        await widget.windowController.setFrame(_frame);
      }
    } catch (error) {
      _logOverlayWarning('[悬浮窗子窗口] 更新窗口位置或尺寸失败', error: error);
    } finally {
      _frameUpdateInFlight = false;
      if (mounted && _frameUpdateQueued) _queueFrameUpdate();
    }
  }

  Future<void> _sendControl(String action) async {
    _logOverlayDebug('[悬浮窗子窗口] 发送控制: $action');
    try {
      await DesktopMultiWindow.invokeMethod(0, action, null);
    } catch (error) {
      _logOverlayWarning('[悬浮窗子窗口] 发送控制失败', error: error);
    }
  }

  Future<void> _closeOverlayWindow() async {
    if (_isClosing) return;
    _isClosing = true;
    await _notifyOverlayClosed();
    try {
      await widget.windowController.close();
    } catch (error) {
      _isClosing = false;
      _logOverlayWarning('[悬浮窗子窗口] 关闭窗口失败', error: error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Opacity(
                  opacity: _backgroundOpacity,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [_bgColor1, _bgColor2],
                      ),
                    ),
                  ),
                ),
                Column(
                  children: [
                    _buildTitleBar(),
                    Expanded(
                      child: Opacity(
                        opacity: _contentOpacity,
                        child: _buildContent(),
                      ),
                    ),
                    if (_showSettings)
                      Flexible(
                        fit: FlexFit.loose,
                        child: _buildSettingsPanel(),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(right: 3, bottom: 3, child: _buildResizeHandle()),
        ],
      ),
    );
  }

  Widget _buildTitleBar() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanUpdate: _moveWindow,
      onPanEnd: (_) {
        _persistFrame();
        _logOverlayDebug('[悬浮窗子窗口] 拖动结束: frame=$_frame');
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
          ),
        ),
        child: Row(
          children: [
            _iconButton(
              icon: _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: _accentColor,
              onPressed: () =>
                  _sendControl(_isPlaying ? 'tts_pause' : 'tts_play'),
            ),
            _iconButton(
              icon: Icons.stop_rounded,
              color: _textSecondary,
              onPressed: () => _sendControl('tts_stop'),
            ),
            const SizedBox(width: 4),
            Icon(
              _isPlaying ? Icons.headphones : Icons.headphones_outlined,
              color: _isPlaying ? _accentColor : _textSecondary,
              size: 14,
            ),
            const SizedBox(width: 4),
            Text(
              _isPlaying ? '朗读中' : '听书',
              style: TextStyle(
                color: _isPlaying ? _accentColor : _textSecondary,
                fontSize: 11,
                fontWeight: _isPlaying ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            const Spacer(),
            _iconButton(
              icon: _alwaysOnTop ? Icons.push_pin : Icons.push_pin_outlined,
              color: _alwaysOnTop ? _accentColor : _textSecondary,
              onPressed: _toggleAlwaysOnTop,
            ),
            _iconButton(
              icon: _showSettings ? Icons.keyboard_arrow_up : Icons.tune,
              color: _textSecondary,
              onPressed: () => setState(() => _showSettings = !_showSettings),
            ),
            _iconButton(
              icon: Icons.close_rounded,
              color: _textSecondary,
              onPressed: _closeOverlayWindow,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResizeHandle() {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeDownRight,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: _startResize,
        onPanUpdate: _resizeWindow,
        onPanEnd: (_) {
          _persistFrame();
          _logOverlayDebug('[悬浮窗子窗口] 缩放结束: frame=$_frame');
        },
        child: Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          child: Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(
                  color: _textSecondary.withValues(alpha: 0.6),
                  width: 2,
                ),
                bottom: BorderSide(
                  color: _textSecondary.withValues(alpha: 0.6),
                  width: 2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _iconButton({
    required IconData icon,
    required VoidCallback onPressed,
    required Color color,
  }) {
    return SizedBox(
      width: 28,
      height: 28,
      child: IconButton(
        icon: Icon(icon, color: color, size: 18),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        onPressed: onPressed,
      ),
    );
  }

  Future<void> _toggleAlwaysOnTop() async {
    final nextValue = !_alwaysOnTop;
    try {
      await widget.windowController.setAlwaysOnTop(nextValue);
      if (!mounted) return;
      setState(() => _alwaysOnTop = nextValue);
      _saveTextStyle();
      _logOverlayDebug('[悬浮窗子窗口] 置顶状态: $nextValue');
    } catch (error) {
      _logOverlayWarning('[悬浮窗子窗口] 更新置顶状态失败', error: error);
    }
  }

  Widget _buildContent() {
    if (_lyricsLines.isEmpty) {
      return const Center(
        child: Text(
          '等待听书开始...',
          style: TextStyle(
            color: _textSecondary,
            fontSize: 13,
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final estimatedItemHeight = (_fontSize * _lineHeight + 8).clamp(
          24.0,
          76.0,
        );
        final visibleItemCount = (constraints.maxHeight / estimatedItemHeight)
            .floor()
            .clamp(1, 48)
            .toInt();
        final activeIndex = _activeLyricsIndex.clamp(
          0,
          _lyricsLines.length - 1,
        );
        final maxStart = _lyricsLines.length > visibleItemCount
            ? _lyricsLines.length - visibleItemCount
            : 0;
        final start = (activeIndex - visibleItemCount ~/ 2)
            .clamp(0, maxStart)
            .toInt();
        final end = (start + visibleItemCount)
            .clamp(0, _lyricsLines.length)
            .toInt();
        final lines = _lyricsLines.sublist(start, end);

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          physics: const NeverScrollableScrollPhysics(),
          itemCount: lines.length,
          itemBuilder: (context, index) {
            final sourceIndex = start + index;
            final isCurrent = sourceIndex == activeIndex;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                lines[index],
                textAlign: _textAlign,
                style: TextStyle(
                  color: isCurrent
                      ? _accentColor
                      : _textSecondary.withValues(alpha: 0.72),
                  fontSize: isCurrent ? _fontSize + 1 : _fontSize * 0.86,
                  height: _lineHeight,
                  fontWeight: isCurrent || _isBold
                      ? FontWeight.w700
                      : FontWeight.normal,
                  fontStyle: _isItalic ? FontStyle.italic : FontStyle.normal,
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSettingsPanel() {
    return Container(
      margin: const EdgeInsets.only(bottom: 8, left: 8, right: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSliderRow(
              label: '透明度',
              value: _opacity,
              min: 0.3,
              max: 1.0,
              display: '${(_opacity * 100).round()}%',
              labelTrailing: IconButton(
                tooltip: _showOpacityDetails ? '收起分别调节' : '展开分别调节',
                onPressed: () =>
                    setState(() => _showOpacityDetails = !_showOpacityDetails),
                icon: Icon(
                  _showOpacityDetails
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  size: 16,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 18,
                  height: 24,
                ),
                visualDensity: VisualDensity.compact,
              ),
              onChanged: (value) {
                setState(() {
                  _opacity = value;
                  _contentOpacity = value;
                  _backgroundOpacity = value;
                });
                _saveTextStyle();
              },
            ),
            if (_showOpacityDetails) ...[
              _buildSliderRow(
                label: '内容',
                value: _contentOpacity,
                min: 0.3,
                max: 1.0,
                display: '${(_contentOpacity * 100).round()}%',
                onChanged: (value) {
                  setState(() {
                    _contentOpacity = value;
                    _opacity = ((_contentOpacity + _backgroundOpacity) / 2)
                        .clamp(0.3, 1.0)
                        .toDouble();
                  });
                  _saveTextStyle();
                },
              ),
              _buildSliderRow(
                label: '背景',
                value: _backgroundOpacity,
                min: 0.0,
                max: 1.0,
                display: '${(_backgroundOpacity * 100).round()}%',
                onChanged: (value) {
                  setState(() {
                    _backgroundOpacity = value;
                    _opacity = ((_contentOpacity + _backgroundOpacity) / 2)
                        .clamp(0.3, 1.0)
                        .toDouble();
                  });
                  _saveTextStyle();
                },
              ),
            ],
            _buildSliderRow(
              label: '字号',
              value: _fontSize,
              min: 12.0,
              max: 28.0,
              display: _fontSize.round().toString(),
              onChanged: (value) {
                setState(() => _fontSize = value);
                _saveTextStyle();
              },
            ),
            _buildSliderRow(
              label: '行距',
              value: _lineHeight,
              min: 1.15,
              max: 2.2,
              display: _lineHeight.toStringAsFixed(1),
              onChanged: (value) {
                setState(() => _lineHeight = value);
                _saveTextStyle();
              },
            ),
            Row(
              children: [
                const SizedBox(
                  width: 40,
                  child: Text(
                    '字形',
                    style: TextStyle(color: _textSecondary, fontSize: 11),
                  ),
                ),
                _buildStyleToggle(
                  icon: Icons.format_bold,
                  label: '粗体',
                  selected: _isBold,
                  onPressed: () {
                    setState(() => _isBold = !_isBold);
                    _saveTextStyle();
                  },
                ),
                const SizedBox(width: 6),
                _buildStyleToggle(
                  icon: Icons.format_italic,
                  label: '斜体',
                  selected: _isItalic,
                  onPressed: () {
                    setState(() => _isItalic = !_isItalic);
                    _saveTextStyle();
                  },
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () {
                    final defaults = LyricsOverlayTextStyle.defaults;
                    setState(() {
                      _opacity = defaults.opacity;
                      _contentOpacity = defaults.contentOpacity;
                      _backgroundOpacity = defaults.backgroundOpacity;
                      _fontSize = defaults.fontSize;
                      _lineHeight = defaults.lineHeight;
                      _isBold = defaults.isBold;
                      _isItalic = defaults.isItalic;
                      _textAlign = defaults.textAlign;
                    });
                    _saveTextStyle();
                  },
                  icon: const Icon(Icons.restart_alt, size: 15),
                  label: const Text('重置'),
                  style: TextButton.styleFrom(
                    foregroundColor: _textSecondary,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    textStyle: const TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                const SizedBox(
                  width: 40,
                  child: Text(
                    '对齐',
                    style: TextStyle(color: _textSecondary, fontSize: 11),
                  ),
                ),
                _buildAlignmentButton(Icons.format_align_left, TextAlign.left),
                _buildAlignmentButton(
                  Icons.format_align_center,
                  TextAlign.center,
                ),
                _buildAlignmentButton(
                  Icons.format_align_right,
                  TextAlign.right,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required String display,
    required ValueChanged<double> onChanged,
    Widget? labelTrailing,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 58,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(color: _textSecondary, fontSize: 11),
                ),
              ),
              ?labelTrailing,
            ],
          ),
        ),
        Expanded(
          child: Slider(value: value, min: min, max: max, onChanged: onChanged),
        ),
        SizedBox(
          width: 38,
          child: Text(
            display,
            style: const TextStyle(color: _textSecondary, fontSize: 10),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }

  Widget _buildStyleToggle({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: label,
      child: SizedBox(
        width: 28,
        height: 28,
        child: IconButton(
          onPressed: onPressed,
          icon: Icon(icon, size: 17),
          color: selected ? _accentColor : _textSecondary,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
      ),
    );
  }

  Widget _buildAlignmentButton(IconData icon, TextAlign alignment) {
    return SizedBox(
      width: 28,
      height: 28,
      child: IconButton(
        onPressed: () {
          setState(() => _textAlign = alignment);
          _saveTextStyle();
        },
        icon: Icon(icon, size: 17),
        color: _textAlign == alignment ? _accentColor : _textSecondary,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
      ),
    );
  }
}
