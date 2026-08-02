import 'dart:async';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utils/logger.dart';

const _lyricsOverlayTag = 'LyricsOverlay';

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

/// 主窗口端的悬浮窗控制器。
class LyricsOverlayService {
  static WindowController? _window;
  static int _windowId = -1;
  static bool _isVisible = false;
  static bool _isReady = false;

  static bool get isVisible => _isVisible;

  static Future<void> show() async {
    if (_isVisible) {
      _logOverlayDebug('[悬浮窗服务] show 跳过: 已显示');
      return;
    }

    try {
      final window = await DesktopMultiWindow.createWindow('lyrics_overlay');
      _window = window;
      _windowId = window.windowId;
      _isVisible = true;
      _isReady = false;
      await window.setFrame(const Rect.fromLTWH(160, 50, 640, 160));
      await window.setTitle('听书悬浮窗');
      await window.show();
      _logOverlayDebug('[悬浮窗服务] 窗口创建成功: windowId=$_windowId');
    } catch (error) {
      _window = null;
      _windowId = -1;
      _isVisible = false;
      _logOverlayWarning('[悬浮窗服务] 窗口创建失败', error: error);
      return;
    }

    await _waitForReady();
    _logOverlayDebug('[悬浮窗服务] show 完成: windowId=$_windowId, ready=$_isReady');
  }

  static Future<void> _waitForReady() async {
    for (var attempt = 1; attempt <= 10; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (!_isVisible || _windowId <= 0) return;
      try {
        final result = await DesktopMultiWindow.invokeMethod(
          _windowId,
          'ping',
          null,
        );
        if (result == 'pong') {
          _isReady = true;
          _logOverlayDebug('[悬浮窗服务] 子窗口就绪: ping 第$attempt次成功');
          return;
        }
      } catch (error) {
        _logOverlayDebug('[悬浮窗服务] 子窗口等待中: 第$attempt次, $error');
      }
    }
    _logOverlayWarning('[悬浮窗服务] 子窗口 ping 超时');
  }

  static Future<void> hide() async {
    final window = _window;
    _logOverlayDebug('[悬浮窗服务] hide: visible=$_isVisible, id=$_windowId');
    _window = null;
    _windowId = -1;
    _isVisible = false;
    _isReady = false;
    if (window == null) return;
    try {
      await window.close();
    } catch (error) {
      _logOverlayWarning('[悬浮窗服务] close 失败', error: error);
    }
  }

  static Future<void> updateText(String text) async {
    if (!_isVisible || _windowId <= 0) return;
    try {
      await DesktopMultiWindow.invokeMethod(_windowId, 'updateText', text);
    } catch (error) {
      _logOverlayWarning('[悬浮窗服务] updateText 失败', error: error);
    }
  }

  static Future<void> setPlaying(bool playing) async {
    if (!_isVisible || _windowId <= 0) return;
    try {
      await DesktopMultiWindow.invokeMethod(_windowId, 'setPlaying', playing);
    } catch (error) {
      _logOverlayWarning('[悬浮窗服务] setPlaying 失败', error: error);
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
  static const _textPrimary = Color(0xDE000000);
  static const _textSecondary = Color(0x99000000);

  String _currentText = '';
  bool _isPlaying = false;
  bool _showSettings = false;
  bool _isClosing = false;
  double _opacity = 0.92;
  Rect _frame = const Rect.fromLTWH(160, 50, 640, 160);
  Timer? _frameUpdateTimer;
  bool _frameUpdateInFlight = false;
  bool _frameUpdateQueued = false;
  Rect? _resizeStartFrame;
  Offset? _resizeStartPosition;

  @override
  void initState() {
    super.initState();
    DesktopMultiWindow.setMethodHandler(_handleMessage);
    _logOverlayDebug('[悬浮窗子窗口] 已注册消息处理器');
  }

  @override
  void dispose() {
    _frameUpdateTimer?.cancel();
    DesktopMultiWindow.setMethodHandler(null);
    super.dispose();
  }

  Future<dynamic> _handleMessage(MethodCall call, int fromWindowId) async {
    if (call.method == 'ping') return 'pong';
    if (!mounted) return null;

    switch (call.method) {
      case 'updateText':
        final text = call.arguments as String? ?? '';
        setState(() => _currentText = text);
        _logOverlayDebug('[悬浮窗子窗口] 正文更新: length=${text.length}');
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
  }

  void _queueFrameUpdate() {
    _frameUpdateQueued = true;
    if (_frameUpdateTimer?.isActive ?? false) return;
    _frameUpdateTimer = Timer(const Duration(milliseconds: 16), () {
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
    await _sendControl('overlay_closed');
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
            child: Opacity(
              opacity: _opacity,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_bgColor1, _bgColor2],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildTitleBar(),
                    Expanded(child: _buildContent()),
                    if (_showSettings) _buildSettingsPanel(),
                  ],
                ),
              ),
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
      onPanEnd: (_) => _logOverlayDebug('[悬浮窗子窗口] 拖动结束: frame=$_frame'),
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
        onPanEnd: (_) => _logOverlayDebug('[悬浮窗子窗口] 缩放结束: frame=$_frame'),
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

  Widget _buildContent() {
    if (_currentText.isEmpty) {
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Center(
        child: SingleChildScrollView(
          child: Text(
            _currentText,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 13,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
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
      child: Row(
        children: [
          const SizedBox(
            width: 40,
            child: Text(
              '透明度',
              style: TextStyle(color: _textSecondary, fontSize: 11),
            ),
          ),
          Expanded(
            child: Slider(
              value: _opacity,
              min: 0.3,
              max: 1.0,
              onChanged: (value) => setState(() => _opacity = value),
            ),
          ),
          SizedBox(
            width: 36,
            child: Text(
              _opacity.round().toString(),
              style: const TextStyle(color: _textSecondary, fontSize: 10),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}
