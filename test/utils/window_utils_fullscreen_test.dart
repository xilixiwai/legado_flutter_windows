import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/utils/window_utils.dart';

/// 全屏切换的降级契约。
///
/// 这两个方法会在没有 `window_manager` 平台通道的进程里被调到——听书悬浮窗
/// 是独立子进程，那里没注册插件（`initWindow` 的 catch 就是为它写的）。
/// 抛异常会把调用方的 `dispose` 打断，所以必须自己咽掉。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('window_manager');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  group('没有平台通道时', () {
    test('toggleFullScreen 不抛异常，返回 false', () async {
      // 不装 mock handler：invokeMethod 会抛 MissingPluginException
      expect(await WindowUtils.toggleFullScreen(), isFalse);
    });

    test('exitFullScreen 不抛异常', () async {
      await expectLater(WindowUtils.exitFullScreen(), completes);
    });
  });

  group('有平台通道时', () {
    test('toggleFullScreen 读当前态再取反，不是直接设 true', () async {
      var fullScreen = false;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'isFullScreen':
            return fullScreen;
          case 'setFullScreen':
            fullScreen = call.arguments['isFullScreen'] as bool;
            return null;
        }
        return null;
      });

      expect(await WindowUtils.toggleFullScreen(), isTrue);
      expect(fullScreen, isTrue);
      // 第二次按 F11 必须切回来——只设 true 的写法在这里会失败
      expect(await WindowUtils.toggleFullScreen(), isFalse);
      expect(fullScreen, isFalse);
      expect(calls, contains('isFullScreen'));
    });

    test('exitFullScreen 幂等：已经不在全屏也不出错', () async {
      var fullScreen = false;
      final setCalls = <bool>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'isFullScreen') return fullScreen;
        if (call.method == 'setFullScreen') {
          final value = call.arguments['isFullScreen'] as bool;
          setCalls.add(value);
          fullScreen = value;
        }
        return null;
      });

      await WindowUtils.exitFullScreen();
      await WindowUtils.exitFullScreen();
      expect(fullScreen, isFalse);
      expect(setCalls, [false, false]);
    });

    test('setFullScreen 失败时返回窗口的真实状态，不返回意图状态', () async {
      // 这条是关键：调用方用返回值记「本页是否弄进过全屏」，
      // 记错了退出时的还原就会走错——说在全屏而窗口不在，或反过来。
      var fullScreen = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'isFullScreen') return fullScreen;
        if (call.method == 'setFullScreen') {
          throw PlatformException(code: 'boom');
        }
        return null;
      });

      expect(await WindowUtils.toggleFullScreen(), isFalse);

      // 反方向：窗口已在全屏，切换失败后应仍报 true
      fullScreen = true;
      expect(await WindowUtils.toggleFullScreen(), isTrue);
    });
  });
}
