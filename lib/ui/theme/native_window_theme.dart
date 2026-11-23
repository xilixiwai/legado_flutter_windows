import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../utils/logger.dart';
import 'app_theme.dart';

/// Outside AnimatedTheme: one native update per appearance change, not per
/// animation frame or reading progress notification. The window stays native.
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

class _NativeWindowThemeState extends State<NativeWindowTheme> {
  static const _channel = MethodChannel('legado/window_theme');
  @override
  void initState() {
    super.initState();
    unawaited(_sync());
  }

  @override
  void didUpdateWidget(covariant NativeWindowTheme oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile != widget.profile || oldWidget.dark != widget.dark) {
      unawaited(_sync());
    }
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
