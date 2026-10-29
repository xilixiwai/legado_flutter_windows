import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/data/dao/http_tts_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/model/online_tts_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'restores the persisted online engine before binding its definition',
    () async {
      SharedPreferences.setMockInitialValues({
        'tts_engine_mode': 'online',
        'tts_online_engine': 'Test online engine',
      });
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await HttpTtsDao(database).importHttpTts([
        const OnlineTtsEngine(
          name: 'Test online engine',
          url: 'https://example.com/tts',
        ).toDbCompanion(),
      ]);

      final provider = TtsProvider(database);
      addTearDown(provider.dispose);
      await provider.initialization;

      expect(provider.engineMode, TtsEngineMode.online);
      expect(provider.currentOnlineEngine, 'Test online engine');
    },
  );

  test(
    'online TTS engines stay in the application settings database',
    () async {
      SharedPreferences.setMockInitialValues({});
      final publicDatabase = AppDatabase.forTesting(NativeDatabase.memory());
      final privateDatabase = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(publicDatabase.close);
      addTearDown(privateDatabase.close);

      final provider = TtsProvider(publicDatabase);
      addTearDown(provider.dispose);
      await provider.initialization;
      await provider.saveOnlineEngine(
        const OnlineTtsEngine(
          name: 'Shared online engine',
          url: 'https://example.com/tts',
        ),
      );
      await provider.setEngineMode(
        TtsEngineMode.online,
        engineName: 'Shared online engine',
      );

      expect(provider.currentOnlineEngine, 'Shared online engine');
      expect(
        OnlineTtsService.engines.map((engine) => engine.name),
        contains('Shared online engine'),
      );
      expect(
        await HttpTtsDao(publicDatabase).getEnabledHttpTts(),
        hasLength(1),
      );
      expect(await HttpTtsDao(privateDatabase).getEnabledHttpTts(), isEmpty);
    },
  );

  test('Windows online TTS uses file-backed audio sources', () {
    expect(
      TtsProvider.shouldUseFileSourceForOnlineTts(isWindows: true),
      isTrue,
    );
    expect(
      TtsProvider.shouldUseFileSourceForOnlineTts(isWindows: false),
      isFalse,
    );
  });

  test('audio resource disposal keeps stop before dispose', () async {
    final calls = <String>[];

    await disposeTtsAudioResource(
      stop: () async => calls.add('stop'),
      dispose: () async => calls.add('dispose'),
    );

    expect(calls, <String>['stop', 'dispose']);
  });

  test('audio resource still disposes when stop fails', () async {
    var disposed = false;

    await expectLater(
      disposeTtsAudioResource(
        stop: () async => throw StateError('stop failed'),
        dispose: () async => disposed = true,
      ),
      throwsStateError,
    );

    expect(disposed, isTrue);
  });

  test(
    'stale online TTS temp audio is removed without touching fresh files',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'legado-tts-cleanup-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final now = DateTime(2026, 8, 5, 12);
      final stale = File(
        '${directory.path}${Platform.pathSeparator}online-stale.mp3',
      );
      final fresh = File(
        '${directory.path}${Platform.pathSeparator}online-fresh.mp3',
      );
      final unrelated = File(
        '${directory.path}${Platform.pathSeparator}keep.txt',
      );
      await stale.writeAsBytes(<int>[1]);
      await fresh.writeAsBytes(<int>[2]);
      await unrelated.writeAsString('keep');
      await stale.setLastModified(now.subtract(const Duration(days: 2)));
      await fresh.setLastModified(now.subtract(const Duration(hours: 2)));

      final removed = await TtsProvider.cleanupStaleOnlineTtsTempFiles(
        directory,
        now: now,
      );

      expect(removed, 1);
      expect(await stale.exists(), isFalse);
      expect(await fresh.exists(), isTrue);
      expect(await unrelated.exists(), isTrue);
    },
  );

  test(
    'native audio operations stay serialized under rapid scheduling',
    () async {
      final queue = TtsSerializedOperationQueue();
      var active = 0;
      var maxActive = 0;
      var completed = 0;

      final operations = List<Future<void>>.generate(200, (_) {
        return queue.run(() async {
          active++;
          if (active > maxActive) maxActive = active;
          await Future<void>.delayed(const Duration(milliseconds: 1));
          completed++;
          active--;
        });
      });

      await Future.wait(operations);
      await queue.drained;
      expect(completed, 200);
      expect(maxActive, 1);
      expect(active, 0);
    },
  );

  test(
    'sentence seek interrupts stale synthesis without waiting for it',
    () async {
      final signal = TtsSentenceNavigationSignal();
      final synthesis = Completer<String>();
      final revision = signal.revision;
      final stopwatch = Stopwatch()..start();

      final waiting = signal.waitFor<String>(
        synthesis.future,
        revision: revision,
      );
      signal.interrupt();
      final result = await waiting;
      stopwatch.stop();

      expect(result.interrupted, isTrue);
      expect(result.value, isNull);
      expect(stopwatch.elapsed, lessThan(const Duration(milliseconds: 100)));

      // The abandoned synthesis may still finish in the background, but it must
      // no longer be selected for playback.
      synthesis.complete('stale sentence audio');
      await Future<void>.delayed(Duration.zero);
    },
  );

  test('sentence synthesis result is preserved when no seek occurs', () async {
    final signal = TtsSentenceNavigationSignal();
    final result = await signal.waitFor<String>(
      Future<String>.value('current sentence audio'),
      revision: signal.revision,
    );

    expect(result.interrupted, isFalse);
    expect(result.value, 'current sentence audio');
  });

  test(
    'engine switch resumes from the current sentence instead of the start',
    () {
      final remaining = TtsProvider.buildEngineSwitchResumeText(
        sentences: const [
          'first sentence.',
          'current sentence.',
          'next sentence.',
        ],
        currentSentenceIndex: 1,
        fallbackText: 'full original text',
      );

      expect(remaining, 'current sentence.\nnext sentence.');
      expect(remaining, isNot(contains('first sentence.')));
    },
  );

  test('engine switch clamps a completed index to the final sentence', () {
    final remaining = TtsProvider.buildEngineSwitchResumeText(
      sentences: const ['first', 'final'],
      currentSentenceIndex: 99,
      fallbackText: 'fallback',
    );

    expect(remaining, 'final');
  });

  test('engine switch uses original text before sentence parsing is ready', () {
    final remaining = TtsProvider.buildEngineSwitchResumeText(
      sentences: const [],
      currentSentenceIndex: 0,
      fallbackText: '  original text  ',
    );

    expect(remaining, 'original text');
  });

  test('online TTS drops punctuation-only segments before synthesis', () {
    final segments = TtsProvider.splitOnlineTtsSegmentsForTesting(
      '他说：“你好！”\n“！”\n”\nNext 42。',
    );

    expect(segments, contains('他说：“你好！'));
    expect(segments, contains('Next 42。'));
    expect(segments, isNot(contains('”')));
    expect(
      segments.every(
        (segment) => RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(segment),
      ),
      isTrue,
    );
  });

  test('paused online TTS restarts when its playback loop has ended', () {
    expect(
      TtsProvider.shouldRestartOnlinePlayback(
        engineMode: TtsEngineMode.online,
        state: TtsState.paused,
        playbackLoopActive: false,
      ),
      isTrue,
    );
    expect(
      TtsProvider.shouldRestartOnlinePlayback(
        engineMode: TtsEngineMode.online,
        state: TtsState.paused,
        playbackLoopActive: true,
      ),
      isFalse,
    );
    expect(
      TtsProvider.shouldRestartOnlinePlayback(
        engineMode: TtsEngineMode.local,
        state: TtsState.paused,
        playbackLoopActive: false,
      ),
      isFalse,
    );
  });

  test('移除离线高音质引擎后，老偏好回落到系统 TTS 并清掉遗留键', () async {
    SharedPreferences.setMockInitialValues({
      'tts_engine_mode': 'localHq',
      'tts_offline_hq_model_path': r'D:\SomeUser\TtsModel\kokoro',
      'tts_offline_hq_sid': 45,
    });
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);

    final provider = TtsProvider(database);
    addTearDown(provider.dispose);
    await provider.initialization;

    // 'localHq' 不再是合法枚举值，firstWhere 的 orElse 会落回系统 TTS。
    expect(provider.engineMode, TtsEngineMode.local);

    // 模型路径是用户本机的绝对路径，不清掉会跟着备份和迁移一直走。
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('tts_offline_hq_model_path'), isFalse);
    expect(prefs.containsKey('tts_offline_hq_sid'), isFalse);
  });

  group('朗读失败必须变成可见提示', () {
    test('403 判定为需要立即停止整章朗读', () {
      expect(
        TtsProvider.shouldAbortOnlinePlayback(
          OnlineTtsFailureKind.edgeForbidden,
        ),
        isTrue,
      );
      for (final kind in <OnlineTtsFailureKind?>[
        OnlineTtsFailureKind.network,
        OnlineTtsFailureKind.httpStatus,
        OnlineTtsFailureKind.invalidAudio,
        OnlineTtsFailureKind.emptyAudio,
        null,
      ]) {
        expect(
          TtsProvider.shouldAbortOnlinePlayback(kind),
          isFalse,
          reason: '只有 403 才应该直接停下，$kind 仍可继续下一句',
        );
      }
    });

    test('403 的提示指向用户能执行的下一步', () {
      final message = TtsProvider.buildSynthesisFailureMessage(
        const OnlineTtsFailure(OnlineTtsFailureKind.edgeForbidden, 'HTTP 403'),
      );

      expect(message, contains('403'));
      // 只说"失败了"没用，必须告诉用户改哪个开关。
      expect(message, contains('代理'));
      expect(message, contains('系统语音'));
    });

    test('每一种失败原因都给得出中文提示', () {
      for (final kind in OnlineTtsFailureKind.values) {
        final message = TtsProvider.buildSynthesisFailureMessage(
          OnlineTtsFailure(kind, 'upstream detail'),
        );
        expect(message.trim(), isNotEmpty, reason: '$kind 没有提示文案');
        expect(
          message.trim().length,
          greaterThan(10),
          reason: '$kind 的提示太短，用户看不出发生了什么',
        );
        // 提示必须落到界面上，不能带换行或空白占位。
        expect(message, isNot(contains('\n')));
      }
      expect(TtsProvider.buildSynthesisFailureMessage(null), isNotEmpty);
    });

    test('Edge 直连 403 时朗读不再静默：留下失败记录并退出播放态', () async {
      SharedPreferences.setMockInitialValues({
        'tts_engine_mode': 'online',
        'tts_online_engine': 'Edge 契约引擎',
      });
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await HttpTtsDao(database).importHttpTts([
        const OnlineTtsEngine(
          name: 'Edge 契约引擎',
          url: OnlineTtsService.edgeBuiltinUrl,
          protocol: 'edge',
          voice: 'zh-CN-YunxiNeural',
        ).toDbCompanion(),
      ]);

      // 在线播放会在合成成功后创建原生播放器；这个用例注定拿不到音频，
      // 把通道探针置空即可，不需要真实媒体栈。
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      for (final channel in const [
        MethodChannel('xyz.luan/audioplayers'),
        MethodChannel('xyz.luan/audioplayers.global'),
      ]) {
        messenger.setMockMethodCallHandler(channel, (call) async => null);
      }

      OnlineTtsService.edgeSynthesisOverride =
          ({
            required String text,
            required String voice,
            required double speed,
            required double pitch,
          }) async => const OnlineTtsResult.failed(
            OnlineTtsFailure(OnlineTtsFailureKind.edgeForbidden, 'HTTP 403'),
          );
      addTearDown(() => OnlineTtsService.edgeSynthesisOverride = null);

      final provider = TtsProvider(database);
      addTearDown(provider.dispose);
      await provider.initialization;

      await provider.speakText('第一句。第二句。');

      expect(provider.lastFailure, isNotNull);
      expect(provider.lastFailure!.source, TtsFailureSource.synthesis);
      expect(provider.lastFailure!.cause, OnlineTtsFailureKind.edgeForbidden);
      expect(provider.lastFailure!.message, contains('403'));
      // 修复前这里既不置错也不退出播放态，界面表现为"点了没反应"。
      expect(provider.state, TtsState.stopped);
      expect(provider.isPreparing, isFalse);
    });
  });
}
