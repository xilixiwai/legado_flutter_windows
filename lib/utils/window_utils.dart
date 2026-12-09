import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import '../model/progress_write_queue.dart';
import '../model/temp_progress_manager.dart';
import 'logger.dart';
import 'close_diagnostics.dart';

class WindowUtils {
  @visibleForTesting
  static WindowListener createCloseGuardForTesting() => _WindowCloseGuard();
  static const double _minWidth = 800;
  static const double _minHeight = 600;
  static const double _defaultWidth = 1200;
  static const double _defaultHeight = 800;

  static bool _preventCloseInstalled = false;
  static final List<WebServiceProgressSyncRegistration> _webServiceSyncStack =
      [];

  static WebServiceProgressSyncRegistration? get _activeWebServiceSync =>
      _webServiceSyncStack.isEmpty ? null : _webServiceSyncStack.last;

  /// Registers the currently visible reader's Web Service progress bridge.
  ///
  /// [capture] must synchronously freeze the last visible position. The close
  /// guard invokes it before starting any asynchronous persistence work, then
  /// awaits [flush] with a bounded deadline. A token is returned so a reader
  /// that is replaced cannot unregister a newer reader's bridge.
  static WebServiceProgressSyncRegistration registerWebServiceProgressSync({
    required void Function() capture,
    required Future<bool> Function(Duration timeout) flush,
  }) {
    final registration = WebServiceProgressSyncRegistration._(
      capture: capture,
      flush: flush,
    );
    _webServiceSyncStack.add(registration);
    return registration;
  }

  static void _unregisterWebServiceProgressSync(
    WebServiceProgressSyncRegistration registration,
  ) {
    _webServiceSyncStack.remove(registration);
  }

  @visibleForTesting
  static void resetWebServiceProgressSyncForTesting() {
    _webServiceSyncStack.clear();
  }

  static Future<void> initWindow({bool customTitleBar = false}) async {
    try {
      await windowManager.ensureInitialized();
      // Apply before runApp; ready-to-show must not overwrite a later theme.
      await windowManager.setTitleBarStyle(
        customTitleBar ? TitleBarStyle.hidden : TitleBarStyle.normal,
      );

      const windowOptions = WindowOptions(
        size: Size(_defaultWidth, _defaultHeight),
        minimumSize: Size(_minWidth, _minHeight),
        center: true,
        title: 'Legado 阅读',
      );

      // ready-to-show 依赖 Flutter 首帧，不能在 runApp 之前同步等待。
      unawaited(_showMainWindow(windowOptions));
      unawaited(_installCloseGuard());
    } catch (e) {
      // 子窗口中 window_manager 未注册，跳过初始化
      LogHelper.warning('[WindowUtils] initWindow 跳过（可能是子窗口）', error: e);
    }
  }

  /// 拦截窗口关闭：先等阅读进度写库队列与临时进度文件落盘完成，
  /// 再真正销毁窗口。点标题栏 ✕ 与系统关机都会先走这里。
  ///
  /// 等待带上限，保存失败最多延迟几秒关窗，绝不卡住用户。
  static Future<void> _installCloseGuard() async {
    if (_preventCloseInstalled) return;
    _preventCloseInstalled = true;
    try {
      await windowManager.setPreventClose(true);
      windowManager.addListener(_WindowCloseGuard());
      CloseDiagnostics.event('close_guard_installed', result: 'success');
      LogHelper.info('[WindowUtils] 窗口关闭保存钩子已安装');
    } catch (e) {
      CloseDiagnostics.event(
        'close_guard_install',
        result: 'failed',
        fields: {'errorType': e.runtimeType.toString()},
      );
      LogHelper.warning('[WindowUtils] 关闭钩子安装失败，回退为直接关闭', error: e);
      // 安装失败时必须放开拦截，否则窗口永远关不掉。
      try {
        await windowManager.setPreventClose(false);
      } catch (_) {}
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

/// Lifetime token returned by [WindowUtils.registerWebServiceProgressSync].
class WebServiceProgressSyncRegistration {
  WebServiceProgressSyncRegistration._({
    required this.capture,
    required this.flush,
  });

  final void Function() capture;
  final Future<bool> Function(Duration timeout) flush;
  bool _unregistered = false;

  void unregister() {
    if (_unregistered) return;
    _unregistered = true;
    WindowUtils._unregisterWebServiceProgressSync(this);
  }
}

/// 窗口关闭守卫：拦下第一次关闭请求，等持久化完成后再销毁窗口。
class _WindowCloseGuard with WindowListener {
  bool _destroying = false;

  @override
  void onWindowClose() {
    CloseDiagnostics.closeRequested(duplicate: _destroying);
    CloseDiagnostics.event(
      'temp_progress_state',
      fields: TempProgressManager().diagnosticState,
    );
    if (_destroying) return;
    _destroying = true;
    // Freeze the reader's last visible coordinate synchronously. The actual
    // network flush starts below and may outlive this callback's turn.
    final registration = WindowUtils._activeWebServiceSync;
    if (registration != null) {
      try {
        registration.capture();
      } catch (error) {
        LogHelper.warning('[WindowClose] Web Service 进度快照捕获失败', error: error);
      }
    }
    unawaited(_persistThenDestroy(registration));
  }

  Future<void> _persistThenDestroy(
    WebServiceProgressSyncRegistration? registration,
  ) async {
    var waitTimedOut = false;
    try {
      // Start the remote flush alongside local persistence so a slow phone
      // never extends the existing close budget. Its own timeout is still
      // bounded and the transport remains owned by the controller.
      final remoteFlushSpan = CloseDiagnostics.start(
        'web_service_progress_flush',
      );
      final webServiceFlush = registration == null
          ? Future<bool>.value(true)
          : Future<bool>.sync(
                  () => registration.flush(const Duration(seconds: 2)),
                )
                .timeout(
                  const Duration(seconds: 2),
                  onTimeout: () {
                    waitTimedOut = true;
                    remoteFlushSpan.waitTimedOut();
                    LogHelper.warning(
                      '[WindowClose] Web Service 进度 flush 超时，继续关闭',
                    );
                    return false;
                  },
                )
                .catchError((error) {
                  LogHelper.warning(
                    '[WindowClose] Web Service 进度 flush 失败',
                    error: error,
                  );
                  return false;
                });

      // 阅读进度写库队列 + 临时进度落盘，各自限时，失败不阻断关闭。
      final progressSpan = CloseDiagnostics.start(
        'progress_flush',
        fields: {'pending': ProgressWriteQueue.pendingCount},
      );
      final progress = ProgressWriteQueue.flush();
      progressSpan.observe(progress);
      await progress.timeout(
        const Duration(seconds: 3),
        onTimeout: () {
          waitTimedOut = true;
          progressSpan.waitTimedOut();
          LogHelper.warning('[WindowClose] 进度写库等待超时，放弃等待直接关闭');
        },
      );
      final tempSpan = CloseDiagnostics.start('temp_progress_wait');
      final temp = TempProgressManager.persistAll();
      tempSpan.observe(temp);
      await temp.timeout(
        const Duration(seconds: 2),
        onTimeout: () {
          waitTimedOut = true;
          tempSpan.waitTimedOut();
          LogHelper.warning('[WindowClose] 临时进度落盘超时，放弃等待');
        },
      );
      final webServiceSuccess = await webServiceFlush;
      remoteFlushSpan.finish(
        result: webServiceSuccess ? 'acknowledged' : 'failed',
      );
      if (!webServiceSuccess) waitTimedOut = true;
      CloseDiagnostics.event(
        'persistence_waits_finished',
        result: waitTimedOut ? 'timeout_continuing' : 'completed_futures',
        fields: {
          'pending': ProgressWriteQueue.pendingCount,
          'allWritesSuccessful': 'unknown_see_individual_tasks',
          'webServiceProgressFlushed': webServiceSuccess,
        },
      );
      LogHelper.info('[WindowClose] 退出前持久化等待结束，开始关闭窗口（保存结果见各任务记录）');
    } catch (e) {
      CloseDiagnostics.event(
        'persistence_waits_finished',
        result: 'failed',
        fields: {'errorType': e.runtimeType.toString()},
      );
      LogHelper.warning('[WindowClose] 退出前持久化异常，仍继续关闭', error: e);
    } finally {
      Logger.observePendingWritesForClose();
      CloseDiagnostics.snapshot();
      final destroySpan = CloseDiagnostics.start('window_manager_destroy');
      try {
        await windowManager.destroy();
        destroySpan.finish(result: 'request_returned_not_process_exit');
      } catch (e) {
        destroySpan.finish(
          result: 'failed',
          fields: {'errorType': e.runtimeType.toString()},
        );
        LogHelper.error('[WindowClose] 窗口销毁失败', error: e);
      }
    }
  }
}
