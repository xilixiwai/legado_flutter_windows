import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';
import '../../utils/logger.dart';
import 'app_theme.dart';

/// Outside AnimatedTheme: one native update per appearance change, not per
/// animation frame or reading progress notification. Moon uses a custom caption;
/// other profiles retain the system caption and native resize borders.
class NativeWindowTheme extends StatefulWidget {
  const NativeWindowTheme({
    required this.profile,
    required this.dark,
    required this.child,
    super.key,
  });
  final AppVisualProfile profile;
  final bool dark;
  final Widget child;
  @override
  State<NativeWindowTheme> createState() => _NativeWindowThemeState();
}

class _NativeWindowThemeState extends State<NativeWindowTheme>
    with WidgetsBindingObserver, WindowListener {
  static const _channel = MethodChannel('legado/window_theme');
  Future<void> _titleSync = Future<void>.value();
  bool? _lastFullScreen;
  @override
  void initState() {
    super.initState();
    unawaited(_sync());
    if (Platform.isWindows) {
      WidgetsBinding.instance.addObserver(this);
      windowManager.addListener(this);
      _syncTitleBar();
    }
  }

  @override
  void didUpdateWidget(covariant NativeWindowTheme oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile != widget.profile || oldWidget.dark != widget.dark) {
      unawaited(_sync());
    }
    if (oldWidget.profile != widget.profile) _syncTitleBar();
  }

  @override
  void onWindowLeaveFullScreen() => _syncTitleBar();

  @override
  void didChangeMetrics() => _syncTitleBar(onlyAfterFullScreen: true);

  void _syncTitleBar({bool onlyAfterFullScreen = false}) {
    if (!Platform.isWindows) return;
    _titleSync = _titleSync.then((_) async {
      if (!mounted) return;
      try {
        // The plugin restores the pre-fullscreen caption. Defer changes until
        // leaving fullscreen, and read the latest profile after any queued work.
        final fullScreen = await windowManager.isFullScreen();
        if (!mounted) return;
        final leftFullScreen = _lastFullScreen == true && !fullScreen;
        _lastFullScreen = fullScreen;
        // setTitleBarStyle can cause another metrics notification. A metrics-only
        // check must write only on the actual fullscreen-to-window transition.
        if (fullScreen || (onlyAfterFullScreen && !leftFullScreen)) return;
        await windowManager.setTitleBarStyle(
          widget.profile == AppVisualProfile.moonHiddenSea
              ? TitleBarStyle.hidden
              : TitleBarStyle.normal,
        );
      } on MissingPluginException {
        // Tests and secondary embedders have no main native window.
      } catch (error) {
        LogHelper.warning('[WindowTheme] 窗口标题栏同步失败', error: error);
      }
    });
  }

  @override
  void dispose() {
    if (Platform.isWindows) {
      WidgetsBinding.instance.removeObserver(this);
      windowManager.removeListener(this);
    }
    super.dispose();
  }

  Future<void> _sync() async {
    if (!Platform.isWindows) return;
    final colors = AppTheme.windowFrameColors(widget.profile, widget.dark);
    try {
      await _channel.invokeMethod<void>('setTheme', {
        'dark': widget.dark,
        'caption': colors.caption.toARGB32() & 0xffffff,
        'text': colors.text.toARGB32() & 0xffffff,
        'border': colors.border.toARGB32() & 0xffffff,
        'rounded': widget.profile == AppVisualProfile.moonHiddenSea,
      });
    } on MissingPluginException {
      // Widget tests and secondary embedders have no main native window.
    } catch (error) {
      LogHelper.warning('[WindowTheme] 标题栏主题同步失败', error: error);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
