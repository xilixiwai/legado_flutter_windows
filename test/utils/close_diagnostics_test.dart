import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:provider/provider.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/settings/settings_page.dart';
import 'package:legado_windows/utils/close_diagnostics.dart';
import 'package:legado_windows/utils/logger.dart';
import 'package:legado_windows/utils/window_utils.dart';
import 'package:legado_windows/model/progress_write_queue.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../helpers/reader_lifecycle.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final events = <Map<String, dynamic>>[];
  final calls = <String>[];

  setUp(() async {
    events.clear();
    calls.clear();
    SharedPreferences.setMockInitialValues({});
    messenger.setMockMethodCallHandler(CloseDiagnostics.channel, (call) async {
      calls.add(call.method);
      if (call.method == 'event') {
        events.add(
          jsonDecode(call.arguments as String) as Map<String, dynamic>,
        );
      }
      return call.method == 'configure'
          ? {
              'runId': 'test-run',
              'path': 'test-only.jsonl',
              'qpc': 123,
              'qpcFrequency': 10000000,
            }
          : null;
    });
    await CloseDiagnostics.initialize();
  });

  tearDown(() async {
    await CloseDiagnostics.setEnabled(false);
    messenger.setMockMethodCallHandler(CloseDiagnostics.channel, null);
  });

  Future<void> settleEvents() => Future<void>.delayed(Duration.zero);

  test('default off emits no diagnostic events or heartbeat I/O', () async {
    expect(CloseDiagnostics.enabled, isFalse);
    CloseDiagnostics.event('ignored');
    CloseDiagnostics.start('ignored').finish();
    await Future<void>.delayed(const Duration(milliseconds: 550));
    expect(events, isEmpty);
    expect(calls, ['configure']);
  });

  test(
    'independent preference works with DEBUG and modules disabled',
    () async {
      LogConfig.isDebugMode = false;
      for (final option in DebugFlags.options) {
        DebugFlags.setValue(option.key, false);
      }
      await CloseDiagnostics.setEnabled(true);
      CloseDiagnostics.closeRequested(duplicate: false);
      await settleEvents();
      expect(events.any((e) => e['event'] == 'dart_close'), isTrue);
      expect(
        (await SharedPreferences.getInstance()).getBool(
          CloseDiagnostics.preferenceKey,
        ),
        isTrue,
      );
      expect(CloseDiagnostics.runId, 'test-run');
      expect(CloseDiagnostics.filePath, 'test-only.jsonl');
    },
  );

  test(
    'timeout records running task and subsequent actual completion',
    () async {
      await CloseDiagnostics.setEnabled(true);
      final original = Completer<void>();
      final span = CloseDiagnostics.start('delayed_write');
      span.observe(original.future);
      span.waitTimedOut();
      CloseDiagnostics.snapshot();
      original.complete();
      await settleEvents();
      final timeout = events.singleWhere(
        (e) => e['event'] == 'delayed_write' && e['phase'] == 'wait_end',
      );
      final end = events.singleWhere(
        (e) => e['event'] == 'delayed_write' && e['phase'] == 'end',
      );
      expect(timeout['originalStillRunning'], isTrue);
      expect(timeout['cancelled'], isFalse);
      expect(end['afterTimeout'], isTrue);
      expect(end['result'], 'completed_future');
      expect(end['taskId'], timeout['taskId']);
      expect(end['elapsedUs'], greaterThanOrEqualTo(0));
    },
  );

  test(
    'observation preserves original future and redacts error payload',
    () async {
      await CloseDiagnostics.setEnabled(true);
      final original = Completer<int>();
      final observed = CloseDiagnostics.observe(
        'failed_write',
        original.future,
      );
      expect(identical(observed, original.future), isTrue);
      final expectation = expectLater(observed, throwsStateError);
      original.completeError(StateError('SECRET_TOKEN /private/book.txt'));
      await expectation;
      await settleEvents();
      final end = events.singleWhere(
        (e) => e['event'] == 'failed_write' && e['phase'] == 'end',
      );
      expect(end['result'], 'failed');
      expect(end['errorType'], 'StateError');
      expect(jsonEncode(events), isNot(contains('SECRET_TOKEN')));
      expect(jsonEncode(events), isNot(contains('/private/book.txt')));
    },
  );

  test('duplicate close is visible without starting business work', () async {
    await CloseDiagnostics.setEnabled(true);
    CloseDiagnostics.closeRequested(duplicate: false);
    CloseDiagnostics.closeRequested(duplicate: true);
    await settleEvents();
    expect(
      events.where((e) => e['event'] == 'dart_close').map((e) => e['result']),
      ['first', 'duplicate_ignored'],
    );
  });

  test('bridge failure is reported without throwing into shutdown', () async {
    messenger.setMockMethodCallHandler(
      CloseDiagnostics.channel,
      (_) async =>
          throw PlatformException(code: 'disk_denied', message: 'PRIVATE'),
    );
    await CloseDiagnostics.setEnabled(true);
    expect(CloseDiagnostics.writerError, 'PlatformException');
    CloseDiagnostics.event('failed_transport');
    await settleEvents();
    expect(CloseDiagnostics.transportFailures, greaterThan(0));
  });

  testWidgets(
    'settings exposes independent switch with DEBUG off, persists and shows path',
    (tester) async {
      LogConfig.isDebugMode = false;
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final shelf = BookshelfProvider(db);
      final privacy = PrivacyModeProvider();
      final config = ReadConfigProvider();
      try {
        await pumpReaderTestTask(tester, shelf.loadBooks(), '书架初始化应完成');
        await pumpReaderTestTask(tester, shelf.loadGroups(), '书架分组初始化应完成');
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<AppDatabase>.value(value: db),
              ChangeNotifierProvider.value(value: shelf),
              ChangeNotifierProvider.value(value: privacy),
              ChangeNotifierProvider.value(value: config),
            ],
            child: const MaterialApp(home: SettingsPage()),
          ),
        );
        final label = find.text('关闭流程诊断');
        await tester.scrollUntilVisible(
          label,
          400,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(label);
        await tester.pumpAndSettle();
        expect(CloseDiagnostics.enabled, isTrue);
        expect(find.textContaining('test-only.jsonl'), findsOneWidget);
        expect(LogConfig.isDebugMode, isFalse);
        await tester.tap(label);
        await tester.pumpAndSettle();
        expect(CloseDiagnostics.enabled, isFalse);
        expect(
          (await SharedPreferences.getInstance()).getBool(
            CloseDiagnostics.preferenceKey,
          ),
          isFalse,
        );
        expect(tester.takeException(), isNull);
      } finally {
        try {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(Duration.zero);
          await flushReaderTestSession(tester, db);
        } finally {
          shelf.dispose();
          privacy.dispose();
          config.dispose();
          await closeReaderTestDatabase(tester, db);
        }
      }
    },
  );

  test(
    'real guard keeps 3s budget, ignores duplicate and observes late queue completion',
    () async {
      await CloseDiagnostics.setEnabled(true);
      final directory = await Directory.systemTemp.createTemp(
        'close-guard-test-',
      );
      final temp = TempProgressManager();
      temp.resetForTesting();
      TempProgressManager.pathOverrideForTesting =
          '${directory.path}/progress.json';
      ProgressWriteQueue.resetForTesting();
      final blocked = Completer<void>();
      final remoteFlush = Completer<bool>();
      final destroyed = Completer<void>();
      var destroyCount = 0;
      var captureCount = 0;
      var flushCount = 0;
      const windowChannel = MethodChannel('window_manager');
      messenger.setMockMethodCallHandler(windowChannel, (call) async {
        if (call.method == 'destroy') {
          destroyCount++;
          if (!destroyed.isCompleted) destroyed.complete();
        }
        return null;
      });
      final registration = WindowUtils.registerWebServiceProgressSync(
        capture: () => captureCount++,
        flush: (timeout) {
          expect(timeout, const Duration(seconds: 2));
          flushCount++;
          return remoteFlush.future;
        },
      );
      try {
        ProgressWriteQueue.enqueue(() => blocked.future);
        final guard = WindowUtils.createCloseGuardForTesting();
        final watch = Stopwatch()..start();
        guard.onWindowClose();
        guard.onWindowClose();
        await destroyed.future.timeout(const Duration(seconds: 5));
        expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(2900));
        expect(watch.elapsedMilliseconds, lessThan(4500));
        expect(destroyCount, 1);
        expect(captureCount, 1, reason: '关窗请求须先冻结最后可见进度');
        expect(flushCount, 1, reason: '关窗守卫须启动有界远程 flush');
        expect(ProgressWriteQueue.pendingCount, 1);
        expect(
          events.any(
            (e) =>
                e['event'] == 'web_service_progress_flush' &&
                e['result'] == 'failed' &&
                e['phase'] == 'end',
          ),
          isTrue,
          reason: '远程 flush 超时后窗口仍应关闭',
        );
        expect(
          events.any(
            (e) => e['event'] == 'progress_flush' && e['result'] == 'timeout',
          ),
          isTrue,
        );
        expect(
          events.any(
            (e) =>
                e['event'] == 'persistence_waits_finished' &&
                e['result'] == 'timeout_continuing',
          ),
          isTrue,
        );
        blocked.complete();
        await ProgressWriteQueue.flush();
        await settleEvents();
        expect(
          events.any(
            (e) =>
                e['event'] == 'progress_flush' &&
                e['phase'] == 'end' &&
                e['afterTimeout'] == true,
          ),
          isTrue,
        );
      } finally {
        registration.unregister();
        WindowUtils.resetWebServiceProgressSyncForTesting();
        if (!remoteFlush.isCompleted) remoteFlush.complete(false);
        if (!blocked.isCompleted) blocked.complete();
        await ProgressWriteQueue.flush();
        messenger.setMockMethodCallHandler(windowChannel, null);
        TempProgressManager.pathOverrideForTesting = null;
        temp.resetForTesting();
        await directory.delete(recursive: true);
      }
    },
  );
}
