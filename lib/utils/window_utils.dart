import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'logger.dart';

class WindowUtils {
  static const double _minWidth = 800;
  static const double _minHeight = 600;
  static const double _defaultWidth = 1200;
  static const double _defaultHeight = 800;

  static Future<void> initWindow() async {
    try {
      await windowManager.ensureInitialized();

      const windowOptions = WindowOptions(
        size: Size(_defaultWidth, _defaultHeight),
        minimumSize: Size(_minWidth, _minHeight),
        center: true,
        title: 'Legado 阅读',
        titleBarStyle: TitleBarStyle.normal,
      );

      // ready-to-show 依赖 Flutter 首帧，不能在 runApp 之前同步等待。
      unawaited(_showMainWindow(windowOptions));
    } catch (e) {
      // 子窗口中 window_manager 未注册，跳过初始化
      LogHelper.warning('[WindowUtils] initWindow 跳过（可能是子窗口）', error: e);
    }
  }

  static Future<void> _showMainWindow(WindowOptions windowOptions) async {
    try {
      await windowManager.waitUntilReadyToShow(windowOptions, () async {
        await windowManager.show();
        await windowManager.focus();
      });
      // 部分 Windows 环境首次设置不会保留最小尺寸，显示后再强制一次。
      await windowManager.setMinimumSize(const Size(_minWidth, _minHeight));
    } catch (e) {
      LogHelper.warning('[WindowUtils] 显示主窗口失败', error: e);
    }
  }

  static Future<void> setWindowSize(Size size) async {
    await windowManager.setSize(size);
  }

  static Future<void> setMinimumSize(Size size) async {
    await windowManager.setMinimumSize(size);
  }

  static Future<void> centerWindow() async {
    await windowManager.center();
  }

  static Future<void> setFullScreen(bool isFullScreen) async {
    await windowManager.setFullScreen(isFullScreen);
  }

  static Future<void> setTitle(String title) async {
    await windowManager.setTitle(title);
  }

  static bool isDesktop() {
    return Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  }

  static bool isMobile() {
    return Platform.isAndroid || Platform.isIOS;
  }
}
