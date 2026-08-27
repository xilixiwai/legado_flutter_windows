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

  /// 切换全屏，返回切换后的状态。
  ///
  /// 读当前态再取反，而不是直接设 true——调用方（漫画阅读器 F11）是个开关，
  /// 只设 true 会让第二次按键无效。
  ///
  /// 失败时返回入参的反面**未生效**的那一侧，也就是原状态，让调用方的记录
  /// 与窗口实际状态保持一致。全屏切不动时最怕的是记录说「在全屏」而窗口不在，
  /// 那样退出时的还原就会走错。
  static Future<bool> toggleFullScreen() async {
    try {
      final current = await windowManager.isFullScreen();
      await windowManager.setFullScreen(!current);
      return !current;
    } catch (e) {
      LogHelper.warning('[WindowUtils] 切换全屏失败', error: e);
      try {
        return await windowManager.isFullScreen();
      } catch (_) {
        return false;
      }
    }
  }

  /// 退出全屏。幂等，已经不在全屏时调用无副作用。
  ///
  /// 给页面 `dispose` 用：只要页面把窗口弄进过全屏，退出页面就必须还原，
  /// 否则用户退回书架还卡在全屏里。`dispose` 是同步的，这里发出去不等结果。
  static Future<void> exitFullScreen() async {
    try {
      await windowManager.setFullScreen(false);
    } catch (e) {
      LogHelper.warning('[WindowUtils] 退出全屏失败', error: e);
    }
  }

  static bool isDesktop() {
    return Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  }
}
