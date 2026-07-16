import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:win32/win32.dart'
    show
        GetForegroundWindow,
        SetWindowPos,
        HWND_TOPMOST,
        SWP_NOMOVE,
        SWP_NOSIZE,
        SWP_FRAMECHANGED,
        GetWindowLongPtr,
        SetWindowLongPtr,
        SetLayeredWindowAttributes,
        GWL_STYLE,
        GWL_EXSTYLE,
        WS_CAPTION,
        WS_THICKFRAME,
        WS_EX_LAYERED,
        LWA_ALPHA,
        GetSystemMetrics,
        SM_CXSCREEN,
        SM_CYSCREEN;

import '../../utils/logger.dart';

const _lyricsOverlayTag = 'LyricsOverlay';

void _logOverlayDebug(String message) {
  LogHelper.debug(message, tag: _lyricsOverlayTag);
}

void _logOverlayWarning(String message, {Object? error}) {
  LogHelper.warning(message, tag: _lyricsOverlayTag, error: error);
}

/// 获取屏幕尺寸
Size _getScreenSize() {
  final width = GetSystemMetrics(SM_CXSCREEN);
  final height = GetSystemMetrics(SM_CYSCREEN);
  return Size(width.toDouble(), height.toDouble());
}

/// 听书悬浮窗服务（主窗口端）
/// 负责创建/销毁子窗口，通过 DesktopMultiWindow.invokeMethod 发送消息
class LyricsOverlayService {
  static WindowController? _window;
  static int _windowId = -1;
  static bool _isVisible = false;
  static bool _isReady = false; // 子窗口是否已注册消息处理器

  static bool get isVisible => _isVisible;

  /// 创建并显示悬浮窗
  static Future<void> show() async {
    if (_isVisible) {
      _logOverlayDebug('[悬浮窗服务] show 跳过: 已显示');
      return;
    }

    try {
      _window = await DesktopMultiWindow.createWindow('lyrics_overlay');
      _windowId = _window!.windowId;
      _isVisible = true;
      _isReady = false;
      _logOverlayDebug('[悬浮窗服务] 窗口创建成功: windowId=$_windowId');
    } catch (e) {
      _logOverlayWarning('[悬浮窗服务] 窗口创建失败', error: e);
      return;
    }

    // 计算默认位置和尺寸：顶部居中，宽度为屏幕宽度的 60%（400-800px）
    final screenSize = _getScreenSize();
    final defaultWidth = (screenSize.width * 0.6).clamp(400.0, 800.0);
    const defaultHeight = 160.0;
    final x = (screenSize.width - defaultWidth) / 2;
    const y = 50.0; // 距离顶部 50px
    final frame = Offset(x, y) & Size(defaultWidth, defaultHeight);

    // 逐个设置窗口属性，某个失败不影响其他
    try {
      _window!.setFrame(frame);
    } catch (e) {
      _logOverlayWarning('[悬浮窗服务] setFrame 失败', error: e);
    }
    try {
      _window!.setTitle('听书悬浮窗');
    } catch (e) {
      _logOverlayWarning('[悬浮窗服务] setTitle 失败', error: e);
    }
    try {
      _window!.resizable(true);
    } catch (e) {
      _logOverlayWarning('[悬浮窗服务] resizable 失败', error: e);
    }
    try {
      _window!.show();
    } catch (e) {
      _logOverlayWarning('[悬浮窗服务] show 失败', error: e);
    }

    // 等待子窗口初始化并注册消息处理器
    await _waitForReady();

    _logOverlayDebug(
      '[悬浮窗服务] show 完成: windowId=$_windowId, _isVisible=$_isVisible, _isReady=$_isReady',
    );
  }

  /// 等待子窗口就绪（通过 ping 探测）
  static Future<void> _waitForReady() async {
    for (int i = 0; i < 10; i++) {
      await Future.delayed(const Duration(milliseconds: 300));
      try {
        final result = await DesktopMultiWindow.invokeMethod(
          _windowId,
          'ping',
          null,
        );
        if (result == 'pong') {
          _isReady = true;
          _logOverlayDebug('[悬浮窗服务] 子窗口就绪: ping 成功 (第${i + 1}次)');
          return;
        }
      } catch (e) {
        _logOverlayDebug('[悬浮窗服务] ping 等待中: 第${i + 1}次, $e');
      }
    }
    _logOverlayWarning('[悬浮窗服务] 子窗口 ping 超时，但继续尝试发送消息');
  }

  /// 关闭悬浮窗
  static Future<void> hide() async {
    _logOverlayDebug(
      '[悬浮窗服务] hide: _isVisible=$_isVisible, windowId=$_windowId',
    );
    if (_window == null) {
      _isVisible = false;
      return;
    }
    try {
      await _window!.close();
    } catch (e) {
      _logOverlayWarning('[悬浮窗服务] close 失败', error: e);
    }
    _window = null;
    _windowId = -1;
    _isVisible = false;
    _isReady = false;
  }

  /// 发送文本到悬浮窗
  static Future<void> updateText(String text) async {
    if (!_isVisible || _windowId <= 0) return;
    try {
      await DesktopMultiWindow.invokeMethod(_windowId, 'updateText', text);
    } catch (e) {
      _logOverlayWarning('[悬浮窗服务] updateText 失败', error: e);
    }
  }

  /// 发送播放状态到悬浮窗
  static Future<void> setPlaying(bool playing) async {
    if (!_isVisible || _windowId <= 0) return;
    try {
      await DesktopMultiWindow.invokeMethod(_windowId, 'setPlaying', playing);
    } catch (e) {
      _logOverlayWarning('[悬浮窗服务] setPlaying 失败', error: e);
    }
  }
}

/// 悬浮窗子窗口的 App（在独立进程中运行）
class LyricsOverlayApp extends StatelessWidget {
  final WindowController windowController;

  const LyricsOverlayApp({super.key, required this.windowController});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Colors.transparent,
      ),
      home: _LyricsWindowBody(windowController: windowController),
    );
  }
}

class _LyricsWindowBody extends StatefulWidget {
  final WindowController windowController;

  const _LyricsWindowBody({required this.windowController});

  @override
  State<_LyricsWindowBody> createState() => _LyricsWindowBodyState();
}

class _LyricsWindowBodyState extends State<_LyricsWindowBody> {
  String _currentText = '';
  bool _isPlaying = false;
  double _opacity = 0.92;
  bool _showSettings = false;
  late Rect _frame;
  int _hwnd = 0; // 缓存窗口句柄

  @override
  void initState() {
    // 计算默认位置和尺寸：顶部居中，宽度为屏幕宽度的 60%（400-800px）
    final screenSize = _getScreenSize();
    final defaultWidth = (screenSize.width * 0.6).clamp(400.0, 800.0);
    const defaultHeight = 160.0;
    final x = (screenSize.width - defaultWidth) / 2;
    const y = 50.0;
    _frame = Offset(x, y) & Size(defaultWidth, defaultHeight);
    super.initState();
    _logOverlayDebug('[悬浮窗子窗口] initState: 注册消息处理器');
    // 注册消息处理器（接收主窗口发来的消息）
    DesktopMultiWindow.setMethodHandler(_handleMessage);
    // 设置窗口置顶
    _setupWindow();
  }

  Future<void> _setupWindow() async {
    try {
      // 使用 Win32 API 设置窗口样式（window_manager 在子窗口中不可用）
      await Future.delayed(const Duration(milliseconds: 200));
      _hwnd = GetForegroundWindow();
      if (_hwnd != 0) {
        // 隐藏标题栏和边框
        final style = GetWindowLongPtr(_hwnd, GWL_STYLE);
        SetWindowLongPtr(
          _hwnd,
          GWL_STYLE,
          style & ~WS_CAPTION & ~WS_THICKFRAME,
        );
        // 置顶 + 刷新窗口框架
        SetWindowPos(
          _hwnd,
          HWND_TOPMOST,
          0,
          0,
          0,
          0,
          SWP_NOMOVE | SWP_NOSIZE | SWP_FRAMECHANGED,
        );
        // 设置初始透明度
        _applyOpacity(_opacity);
        _logOverlayDebug('[悬浮窗子窗口] setupWindow 完成: hwnd=$_hwnd');
      } else {
        _logOverlayWarning('[悬浮窗子窗口] setupWindow 警告: GetForegroundWindow 返回 0');
      }
    } catch (e) {
      _logOverlayWarning('[悬浮窗子窗口] setupWindow 失败', error: e);
    }
  }

  /// 使用 Win32 API 设置窗口透明度
  void _applyOpacity(double opacity) {
    if (_hwnd == 0) return;
    try {
      final alpha = (opacity * 255).toInt();
      final exStyle = GetWindowLongPtr(_hwnd, GWL_EXSTYLE);
      SetWindowLongPtr(_hwnd, GWL_EXSTYLE, exStyle | WS_EX_LAYERED);
      SetLayeredWindowAttributes(_hwnd, 0, alpha, LWA_ALPHA);
      _logOverlayDebug('[悬浮窗子窗口] 透明度设置: $opacity (alpha=$alpha)');
    } catch (e) {
      _logOverlayWarning('[悬浮窗子窗口] 透明度设置失败', error: e);
    }
  }

  Future<dynamic> _handleMessage(MethodCall call, int fromWindowId) async {
    _logOverlayDebug(
      '[悬浮窗子窗口] 收到消息: method=${call.method}, fromWindowId=$fromWindowId, arguments=${call.arguments}, mounted=$mounted',
    );

    // ping 响应（不需要 mounted）
    if (call.method == 'ping') {
      _logOverlayDebug('[悬浮窗子窗口] 响应 ping -> pong');
      return 'pong';
    }

    if (!mounted) {
      _logOverlayDebug('[悬浮窗子窗口] 跳过: mounted=false');
      return;
    }
    switch (call.method) {
      case 'updateText':
        final text = call.arguments as String? ?? '';
        _logOverlayDebug(
          '[悬浮窗子窗口] updateText: textLen=${text.length}, text="${text.length > 30 ? text.substring(0, 30) : text}"',
        );
        setState(() => _currentText = text);
        break;
      case 'setPlaying':
        final playing = call.arguments as bool? ?? false;
        _logOverlayDebug('[悬浮窗子窗口] setPlaying: $_isPlaying -> $playing');
        setState(() => _isPlaying = playing);
        break;
      default:
        _logOverlayWarning('[悬浮窗子窗口] 未知方法: ${call.method}');
    }
  }

  @override
  void dispose() {
    DesktopMultiWindow.setMethodHandler(null);
    super.dispose();
  }

  // Legado 主题色 - 浅蓝渐变
  static const _bgColor1 = Color(0xFFBBDEFB); // 浅蓝色
  static const _bgColor2 = Color(0xFF90CAF9); // 稍深蓝色
  static const _accentColor = Color(0xFF1565C0); // 深蓝色图标
  static const _textPrimary = Color(0xDE000000); // black 87%
  static const _textSecondary = Color(0x99000000); // black 60%

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: GestureDetector(
        onPanUpdate: (details) {
          // 不调用 setState，直接更新窗口位置，避免重建 UI
          _frame = _frame.shift(details.delta);
          widget.windowController.setFrame(_frame);
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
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
    );
  }

  Widget _buildTitleBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Colors.black.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          // 播放/暂停按钮
          _iconBtn(
            icon: _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
            color: _accentColor,
            onPressed: () =>
                _sendControl(_isPlaying ? 'tts_pause' : 'tts_play'),
          ),
          // 停止按钮
          _iconBtn(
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
          _iconBtn(
            icon: _showSettings ? Icons.keyboard_arrow_up : Icons.tune,
            color: _textSecondary,
            onPressed: () => setState(() => _showSettings = !_showSettings),
          ),
          _iconBtn(
            icon: Icons.close_rounded,
            color: _textSecondary,
            onPressed: () {
              _sendControl('overlay_closed'); // 通知主窗口
              widget.windowController.close();
            },
          ),
        ],
      ),
    );
  }

  /// 发送控制命令到主窗口（主窗口 ID 固定为 0）
  void _sendControl(String action) {
    _logOverlayDebug('[悬浮窗子窗口] 发送控制: $action');
    try {
      DesktopMultiWindow.invokeMethod(0, action, null);
    } catch (e) {
      _logOverlayWarning('[悬浮窗子窗口] 发送控制失败', error: e);
    }
  }

  Widget _iconBtn({
    required IconData icon,
    required VoidCallback onPressed,
    Color? color,
  }) {
    return SizedBox(
      width: 28,
      height: 28,
      child: IconButton(
        icon: Icon(icon, color: color ?? Colors.black54, size: 18),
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _sliderRow('透明度', _opacity, 0.3, 1.0, (v) {
            setState(() => _opacity = v);
            _applyOpacity(v);
          }),
        ],
      ),
    );
  }

  Widget _sliderRow(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
    return Row(
      children: [
        SizedBox(
          width: 40,
          child: Text(
            label,
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderThemeData(
              thumbColor: _accentColor,
              activeTrackColor: _accentColor,
              inactiveTrackColor: Colors.black.withValues(alpha: 0.15),
              trackHeight: 2,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            ),
            child: Slider(
              value: value,
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ),
        SizedBox(
          width: 36,
          child: Text(
            value.round().toString(),
            style: const TextStyle(color: _textSecondary, fontSize: 10),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}
