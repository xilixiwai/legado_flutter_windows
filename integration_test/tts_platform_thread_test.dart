import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:integration_test/integration_test.dart';

/// flutter_tts 的完成回调必须回到平台线程。
///
/// 原生侧的语音完成通知来自后台线程（WinRT 的 MediaPlayer.MediaEnded，
/// SAPI 路径则是 RegisterWaitForSingleObject 的线程池线程）。在那里直接调
/// MethodChannel::InvokeMethod / MethodResult::Success 会让引擎打出
/// 「sent a message from native to Flutter on a non-platform thread」，
/// 并且按引擎的说法可能丢消息或崩溃。
///
/// 这个用例跑真实插件：如果投递链路断了，`awaitSpeakCompletion` 的 future
/// 就永远不返回，或者 onComplete 回调收不到。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('朗读完成回调能穿过平台线程边界回到 Dart', (tester) async {
    final tts = FlutterTts();
    await tts.awaitSpeakCompletion(true);
    // 别真在测试机上大声朗读。
    await tts.setVolume(0);

    final completed = Completer<void>();
    tts.setCompletionHandler(() {
      if (!completed.isCompleted) completed.complete();
    });
    final errors = <String>[];
    tts.setErrorHandler((message) {
      errors.add(message.toString());
      if (!completed.isCompleted) completed.complete();
    });

    // speak 在 awaitSpeakCompletion(true) 下要等到播完才返回——这条路径本身
    // 就要求 MethodResult 在平台线程上完成。
    final speakResult = await tts
        .speak('测试朗读回调')
        .timeout(
          const Duration(seconds: 20),
          onTimeout: () => throw StateError(
            'speak 未在 20 秒内返回：MethodResult 可能没能在平台线程上完成',
          ),
        );
    expect(speakResult, 1, reason: 'speak 应返回成功');

    // onComplete 通知走的是 InvokeMethod，同样必须回到平台线程。
    await completed.future.timeout(
      const Duration(seconds: 20),
      onTimeout: () =>
          throw StateError('未收到 onComplete/onError：通知没能回到平台线程'),
    );
    expect(errors, isEmpty, reason: '朗读不应报错: $errors');
  });
}
