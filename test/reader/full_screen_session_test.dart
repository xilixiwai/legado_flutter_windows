import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/full_screen_session.dart';

/// `FullScreenSession` 的状态机。
///
/// 这个类存在的唯一理由是「进了全屏必须能出来」，所以测试全部围绕这一点：
/// 记录不能和窗口脱节、close 一定还原、close 之后不能再进全屏。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('window_manager');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// 装一个假窗口，返回它的全屏状态引用与 `setFullScreen` 的调用序列。
  ///
  /// [failSet] 为真时 `setFullScreen` 抛异常，用来模拟切不动的窗口。
  ({List<bool> setCalls, bool Function() isFullScreen}) mockWindow({
    bool initial = false,
    bool failSet = false,
  }) {
    var fullScreen = initial;
    final setCalls = <bool>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'isFullScreen':
          return fullScreen;
        case 'setFullScreen':
          final value = call.arguments['isFullScreen'] as bool;
          setCalls.add(value);
          if (failSet) throw PlatformException(code: 'boom');
          fullScreen = value;
          return null;
      }
      return null;
    });
    return (setCalls: setCalls, isFullScreen: () => fullScreen);
  }

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('初始不在全屏', () {
    expect(FullScreenSession().isFullScreen, isFalse);
  });

  test('toggle 进全屏，再 toggle 出来', () async {
    final win = mockWindow();
    final session = FullScreenSession();

    await session.toggle();
    expect(session.isFullScreen, isTrue);
    expect(win.isFullScreen(), isTrue);

    await session.toggle();
    expect(session.isFullScreen, isFalse);
    expect(win.isFullScreen(), isFalse);
    // 第二次是 setFullScreen(false) 而不是又一次 true——直接设 true 的写法这里会红
    expect(win.setCalls, [true, false]);
  });

  test('close 把窗口还原', () async {
    final win = mockWindow();
    final session = FullScreenSession();

    await session.toggle();
    session.close();

    expect(session.isFullScreen, isFalse);
    expect(win.setCalls, [true, false]);
  });

  test('没进过全屏时 close 不碰窗口', () async {
    // 用户进阅读页之前就已经全屏的情况：退出页面不该把他踢出全屏。
    final win = mockWindow(initial: true);
    FullScreenSession().close();

    expect(win.setCalls, isEmpty);
    expect(win.isFullScreen(), isTrue);
  });

  test('close 幂等，重复调用不重复还原', () async {
    final win = mockWindow();
    final session = FullScreenSession();

    await session.toggle();
    session.close();
    session.close();
    session.close();

    expect(win.setCalls, [true, false]);
  });

  test('close 之后 toggle 不再把窗口弄进全屏', () async {
    final win = mockWindow();
    final session = FullScreenSession();

    session.close();
    await session.toggle();

    expect(session.isFullScreen, isFalse);
    expect(win.isFullScreen(), isFalse);
    expect(win.setCalls, isEmpty);
  });

  test('切换途中被 close：落地后补一次退出全屏', () async {
    final win = mockWindow();
    final session = FullScreenSession();

    // 不 await：模拟 toggle 还在飞的时候页面被销毁
    final pending = session.toggle();
    session.close();
    await pending;

    // close 时 isFullScreen 还是 false（toggle 没落地），所以 close 自己不会还原，
    // 必须由 toggle 的落地分支补。少了那个分支这条会红：窗口停在全屏。
    expect(win.isFullScreen(), isFalse);
    expect(win.setCalls, [true, false]);
    expect(session.isFullScreen, isFalse);
  });

  test('切不动的窗口：记录跟着真实状态走，不跟意图走', () async {
    // 记错的后果是退出时还原走反方向，所以这条比「能不能进全屏」更重要。
    final win = mockWindow(failSet: true);
    final session = FullScreenSession();

    await session.toggle();

    expect(session.isFullScreen, isFalse, reason: '窗口没进全屏，记录也不能说在');
    expect(win.setCalls, [true], reason: '尝试过一次');

    // 记录是 false，close 就不该再发还原指令
    session.close();
    expect(win.setCalls, [true]);
  });

  test('没有平台通道时全程不抛异常', () async {
    // 听书悬浮窗子进程里没注册 window_manager。
    final session = FullScreenSession();
    await expectLater(session.toggle(), completes);
    expect(session.isFullScreen, isFalse);
    expect(session.close, returnsNormally);
  });
}
