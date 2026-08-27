import 'dart:async';

import '../../utils/window_utils.dart';

/// 一个页面在全屏里待的这一段时间。
///
/// 存在的理由是「进了全屏必须能出来」这件事有 4 个不显眼的要点，两个阅读页
/// 各写一份的话，其中一份迟早会飘掉：
///
/// 1. 切换是**读当前态再取反**，不是直接设 true——只设 true 会让第二次按键无效；
/// 2. [isFullScreen] 记的是窗口的**真实状态**（由 [WindowUtils.toggleFullScreen]
///    的返回值维护，切换失败时它给的是原状态）。这个记录一旦和窗口脱节，
///    退出时的还原就会走反方向；
/// 3. 还原挂在 [close] 上、由页面的 `dispose` 调用。`dispose` 对每条退出路径
///    （Esc / 返回 / 关窗 / 被替换）都必然执行，所以不需要在每个退出点各写
///    一次还原，也就不存在「漏了某条路」；
/// 4. [toggle] 是异步的，可能在页面销毁之后才落地。那时 [close] 已经跑过、
///    不会再还原，所以要在这里补一次。
///
/// 用法：页面持有一个实例，F11 调 [toggle]，Esc 在 [isFullScreen] 为真时也调
/// [toggle]（退出全屏优先于退出页面），`dispose` 里调 [close]。
class FullScreenSession {
  bool _isFullScreen = false;
  bool _closed = false;

  /// 据本会话所知，窗口是否处于全屏。
  bool get isFullScreen => _isFullScreen;

  /// 切换全屏。退出全屏也走这里，不另开一个方法——状态的更新只留一处，
  /// 少一个能写错的地方。
  ///
  /// [close] 之后调用是安全的：不会再把窗口弄进全屏。
  Future<void> toggle() async {
    if (_closed) return;
    final nowFullScreen = await WindowUtils.toggleFullScreen();
    if (_closed) {
      // 切换途中页面被销毁：close 已经跑过、不会再还原，这里补上。
      if (nowFullScreen) unawaited(WindowUtils.exitFullScreen());
      return;
    }
    _isFullScreen = nowFullScreen;
  }

  /// 页面 `dispose` 时调用。幂等。
  ///
  /// 只在本会话把窗口弄进过全屏时才还原：如果用户进阅读页之前就已经全屏，
  /// [isFullScreen] 是 false，这里什么都不做，不会把他踢出全屏。
  void close() {
    _closed = true;
    if (_isFullScreen) {
      _isFullScreen = false;
      unawaited(WindowUtils.exitFullScreen());
    }
  }
}
