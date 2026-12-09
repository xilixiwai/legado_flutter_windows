import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/web_service_book_binding.dart';
import 'package:legado_windows/model/web_service_progress_sync_controller.dart';

WebServiceBookProgress _progress(
  int charPos, {
  int chapterIndex = 1,
  int? time,
}) => WebServiceBookProgress(
  chapterIndex: chapterIndex,
  charPos: charPos,
  durChapterTime: time ?? charPos,
  chapterTitle: 'chapter $chapterIndex',
);

void main() {
  // These tests use the binding's fake clock only; they create no widgets,
  // databases, HTTP connections, or real-time sleeps.
  testWidgets('page debounce sends only the newest snapshot', (tester) async {
    final sent = <WebServiceBookProgress>[];
    final controller = WebServiceProgressSyncController(
      send: (progress) async {
        sent.add(progress);
        return true;
      },
    );
    addTearDown(controller.dispose);

    controller.observe(_progress(100));
    await tester.pump(const Duration(milliseconds: 400));
    controller.observe(_progress(200));
    await tester.pump(const Duration(milliseconds: 599));
    expect(sent, isEmpty);
    expect(controller.status, WebServiceProgressSyncStatus.syncing);
    await tester.pump(const Duration(milliseconds: 1));

    expect(sent, [_progress(200)]);
    expect(controller.lastAcknowledged, _progress(200));
    expect(controller.pendingProgress, isNull);
    expect(controller.status, WebServiceProgressSyncStatus.synced);
  });

  testWidgets('continuous page changes are capped by max wait', (tester) async {
    final sent = <WebServiceBookProgress>[];
    final controller = WebServiceProgressSyncController(
      send: (progress) async {
        sent.add(progress);
        return true;
      },
    );
    addTearDown(controller.dispose);

    controller.observe(_progress(0));
    for (var i = 1; i <= 4; i++) {
      await tester.pump(const Duration(milliseconds: 450));
      controller.observe(_progress(i));
      expect(sent, isEmpty);
    }
    await tester.pump(const Duration(milliseconds: 199));
    expect(sent, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(sent, [_progress(4)]);
    expect(controller.status, WebServiceProgressSyncStatus.synced);
  });

  testWidgets('chapter changes bypass debounce without overlap', (
    tester,
  ) async {
    final sent = <WebServiceBookProgress>[];
    final gates = <Completer<bool>>[];
    var active = 0;
    var maxActive = 0;
    final controller = WebServiceProgressSyncController(
      send: (progress) async {
        sent.add(progress);
        active++;
        if (active > maxActive) maxActive = active;
        final gate = Completer<bool>();
        gates.add(gate);
        try {
          return await gate.future;
        } finally {
          active--;
        }
      },
    );
    addTearDown(controller.dispose);

    controller.observe(_progress(10), chapterChanged: true);
    expect(sent, [_progress(10)]);
    controller.observe(_progress(20, chapterIndex: 9));
    controller.observe(_progress(30, chapterIndex: 9));
    controller.observe(_progress(40, chapterIndex: 9));
    expect(sent, [_progress(10)]);
    expect(controller.pendingProgress, _progress(40, chapterIndex: 9));

    gates.first.complete(true);
    await tester.pump();
    expect(sent, [_progress(10), _progress(40, chapterIndex: 9)]);
    expect(controller.lastAcknowledged, _progress(10));
    expect(controller.status, WebServiceProgressSyncStatus.syncing);
    gates.last.complete(true);
    await tester.pump();
    expect(maxActive, 1);
    expect(controller.lastAcknowledged, _progress(40, chapterIndex: 9));
    expect(controller.status, WebServiceProgressSyncStatus.synced);
  });

  testWidgets('eligible pending slot keeps latest under a slow request', (
    tester,
  ) async {
    final sent = <WebServiceBookProgress>[];
    final gates = <Completer<bool>>[];
    final controller = WebServiceProgressSyncController(
      send: (progress) {
        sent.add(progress);
        final gate = Completer<bool>();
        gates.add(gate);
        return gate.future;
      },
    );
    addTearDown(controller.dispose);

    controller.observe(_progress(1), chapterChanged: true);
    controller.observe(_progress(2));
    await tester.pump(const Duration(milliseconds: 600));
    controller.observe(_progress(3));
    controller.observe(_progress(4));
    expect(sent, [_progress(1)]);
    expect(controller.pendingProgress, _progress(4));
    gates.first.complete(true);
    await tester.pump();
    expect(sent, [_progress(1), _progress(4)]);
    gates.last.complete(true);
    await tester.pump();
    expect(controller.pendingProgress, isNull);
  });

  testWidgets('flush bypasses debounce and waits for latest acknowledgement', (
    tester,
  ) async {
    final gate = Completer<bool>();
    final sent = <WebServiceBookProgress>[];
    final controller = WebServiceProgressSyncController(
      send: (progress) {
        sent.add(progress);
        return gate.future;
      },
    );
    addTearDown(controller.dispose);

    controller.observe(_progress(1200));
    bool? flushed;
    unawaited(
      controller.flush(timeout: const Duration(seconds: 1)).then((value) {
        flushed = value;
      }),
    );
    expect(sent, [_progress(1200)]);
    await tester.pump(const Duration(milliseconds: 999));
    expect(flushed, isNull);
    gate.complete(true);
    await tester.pump();
    expect(flushed, isTrue);
    expect(controller.status, WebServiceProgressSyncStatus.synced);
  });

  testWidgets(
    'flush drains a new latest snapshot arriving during the request',
    (tester) async {
      final sent = <WebServiceBookProgress>[];
      final gates = <Completer<bool>>[];
      final controller = WebServiceProgressSyncController(
        send: (progress) {
          sent.add(progress);
          final gate = Completer<bool>();
          gates.add(gate);
          return gate.future;
        },
      );
      addTearDown(controller.dispose);

      controller.observe(_progress(1));
      bool? flushed;
      unawaited(
        controller.flush(timeout: const Duration(seconds: 1)).then((value) {
          flushed = value;
        }),
      );
      controller.observe(_progress(2));
      controller.observe(_progress(3));
      gates.first.complete(true);
      await tester.pump();
      expect(sent, [_progress(1), _progress(3)]);
      expect(flushed, isNull);
      expect(controller.lastAcknowledged, _progress(1));
      gates.last.complete(true);
      await tester.pump();
      expect(flushed, isTrue);
      expect(controller.lastAcknowledged, _progress(3));
    },
  );

  testWidgets(
    'negative response retains latest and requires an explicit retry',
    (tester) async {
      final sent = <WebServiceBookProgress>[];
      final gates = <Completer<bool>>[];
      final controller = WebServiceProgressSyncController(
        send: (progress) {
          sent.add(progress);
          final gate = Completer<bool>();
          gates.add(gate);
          return gate.future;
        },
      );
      addTearDown(controller.dispose);

      controller.observe(_progress(10), chapterChanged: true);
      controller.observe(_progress(20));
      bool? flushed;
      unawaited(
        controller.flush(timeout: const Duration(seconds: 1)).then((value) {
          flushed = value;
        }),
      );
      gates.first.complete(false);
      await tester.pump();
      expect(flushed, isFalse);
      expect(controller.status, WebServiceProgressSyncStatus.failed);
      expect(controller.lastAcknowledged, isNull);
      expect(controller.pendingProgress, _progress(20));
      await tester.pump(const Duration(seconds: 10));
      controller.observe(_progress(20));
      await tester.pump(const Duration(seconds: 10));
      expect(sent, [_progress(10)]);

      unawaited(
        controller.flush(timeout: const Duration(seconds: 1)).then((value) {
          flushed = value;
        }),
      );
      expect(sent, [_progress(10), _progress(20)]);
      gates.last.complete(true);
      await tester.pump();
      expect(flushed, isTrue);
      expect(controller.lastAcknowledged, _progress(20));
    },
  );

  testWidgets('synchronous throw and async error become failed state', (
    tester,
  ) async {
    for (final synchronous in [true, false]) {
      final controller = WebServiceProgressSyncController(
        send: (progress) {
          if (synchronous) throw StateError('offline');
          return Future<bool>.error(StateError('offline'));
        },
      );
      addTearDown(controller.dispose);
      controller.observe(_progress(1));
      bool? flushed;
      unawaited(
        controller.flush(timeout: const Duration(seconds: 1)).then((value) {
          flushed = value;
        }),
      );
      await tester.pump();
      expect(flushed, isFalse);
      expect(controller.isInFlight, isFalse);
      expect(controller.status, WebServiceProgressSyncStatus.failed);
      expect(controller.pendingProgress, _progress(1));
    }
  });

  testWidgets('hung request bounds flush and never releases its serial slot', (
    tester,
  ) async {
    final sent = <WebServiceBookProgress>[];
    final gates = <Completer<bool>>[];
    final controller = WebServiceProgressSyncController(
      send: (progress) {
        sent.add(progress);
        final gate = Completer<bool>();
        gates.add(gate);
        return gate.future;
      },
    );
    addTearDown(controller.dispose);

    controller.observe(_progress(10));
    bool? firstFlush;
    unawaited(
      controller.flush(timeout: const Duration(milliseconds: 75)).then((value) {
        firstFlush = value;
      }),
    );
    controller.observe(_progress(20));
    await tester.pump(const Duration(milliseconds: 74));
    expect(firstFlush, isNull);
    await tester.pump(const Duration(milliseconds: 1));
    expect(firstFlush, isFalse);
    expect(controller.status, WebServiceProgressSyncStatus.failed);
    expect(controller.isInFlight, isTrue);
    expect(controller.pendingProgress, _progress(20));

    bool? secondFlush;
    unawaited(
      controller.flush(timeout: const Duration(milliseconds: 75)).then((value) {
        secondFlush = value;
      }),
    );
    await tester.pump(const Duration(milliseconds: 75));
    expect(secondFlush, isFalse);
    expect(sent, [_progress(10)]);
    expect(controller.isInFlight, isTrue);
    gates.first.complete(true);
    await tester.pump();
    expect(controller.isInFlight, isFalse);
    expect(controller.lastAcknowledged, _progress(10));
    expect(controller.status, WebServiceProgressSyncStatus.failed);
    expect(controller.pendingProgress, _progress(20));
    await tester.pump(const Duration(seconds: 10));
    expect(sent, [_progress(10)]);

    bool? finalFlush;
    unawaited(
      controller.flush(timeout: const Duration(seconds: 1)).then((value) {
        finalFlush = value;
      }),
    );
    expect(sent, [_progress(10), _progress(20)]);
    gates.last.complete(true);
    await tester.pump();
    expect(finalFlush, isTrue);
    expect(controller.status, WebServiceProgressSyncStatus.synced);
  });

  testWidgets(
    'late success confirms identical retained snapshot without resend',
    (tester) async {
      final gate = Completer<bool>();
      var sends = 0;
      final controller = WebServiceProgressSyncController(
        send: (progress) {
          sends++;
          return gate.future;
        },
      );
      addTearDown(controller.dispose);

      controller.observe(_progress(10));
      bool? flushed;
      unawaited(
        controller.flush(timeout: const Duration(milliseconds: 1)).then((
          value,
        ) {
          flushed = value;
        }),
      );
      await tester.pump(const Duration(milliseconds: 1));
      expect(flushed, isFalse);
      expect(controller.pendingProgress, _progress(10));
      gate.complete(true);
      await tester.pump();
      expect(sends, 1);
      expect(controller.pendingProgress, isNull);
      expect(controller.lastAcknowledged, _progress(10));
      expect(controller.status, WebServiceProgressSyncStatus.synced);
      expect(await controller.flush(timeout: Duration.zero), isTrue);
    },
  );

  testWidgets('new observation resumes failure with newest position only', (
    tester,
  ) async {
    final sent = <WebServiceBookProgress>[];
    final controller = WebServiceProgressSyncController(
      send: (progress) async {
        sent.add(progress);
        return sent.length > 1;
      },
    );
    addTearDown(controller.dispose);

    controller.observe(_progress(10), chapterChanged: true);
    await tester.pump();
    expect(controller.status, WebServiceProgressSyncStatus.failed);
    controller.observe(_progress(20));
    controller.observe(_progress(30));
    await tester.pump(const Duration(milliseconds: 600));
    expect(sent, [_progress(10), _progress(30)]);
    expect(controller.lastAcknowledged, _progress(30));
    expect(controller.status, WebServiceProgressSyncStatus.synced);
  });

  testWidgets(
    'returning to an acknowledged position resends after another write',
    (tester) async {
      final sent = <WebServiceBookProgress>[];
      final gates = <Completer<bool>>[];
      final controller = WebServiceProgressSyncController(
        send: (progress) {
          sent.add(progress);
          final gate = Completer<bool>();
          gates.add(gate);
          return gate.future;
        },
      );
      addTearDown(controller.dispose);

      final first = _progress(10);
      controller.observe(first, chapterChanged: true);
      gates.first.complete(true);
      await tester.pump();
      controller.observe(_progress(20), chapterChanged: true);
      controller.observe(first);
      await tester.pump(const Duration(milliseconds: 600));
      gates[1].complete(true);
      await tester.pump();
      expect(sent, [first, _progress(20), first]);
      expect(controller.status, WebServiceProgressSyncStatus.syncing);
      gates.last.complete(true);
      await tester.pump();
      expect(controller.lastAcknowledged, first);
      expect(controller.status, WebServiceProgressSyncStatus.synced);
    },
  );

  testWidgets('timestamp participates in snapshot identity', (tester) async {
    final sent = <WebServiceBookProgress>[];
    final controller = WebServiceProgressSyncController(
      send: (progress) async {
        sent.add(progress);
        return true;
      },
    );
    addTearDown(controller.dispose);

    controller.observe(_progress(10, time: 1), chapterChanged: true);
    await tester.pump();
    controller.observe(_progress(10, time: 2));
    await tester.pump(const Duration(milliseconds: 600));
    expect(sent, [_progress(10, time: 1), _progress(10, time: 2)]);
  });

  testWidgets(
    'dispose cancels timers and resolves waiters without late sends',
    (tester) async {
      final gate = Completer<bool>();
      var sends = 0;
      var notifications = 0;
      final controller = WebServiceProgressSyncController(
        send: (progress) {
          sends++;
          return gate.future;
        },
        onChanged: () => notifications++,
      );
      controller.observe(_progress(10));
      bool? flushed;
      unawaited(
        controller.flush(timeout: const Duration(seconds: 1)).then((value) {
          flushed = value;
        }),
      );
      controller.observe(_progress(20));
      controller.dispose();
      controller.dispose();
      final afterDispose = notifications;
      await tester.pump();
      expect(flushed, isFalse);
      gate.complete(true);
      await tester.pump(const Duration(seconds: 10));
      controller.observe(_progress(30), chapterChanged: true);
      expect(await controller.flush(timeout: Duration.zero), isFalse);
      expect(controller.isInFlight, isFalse);
      expect(sends, 1);
      expect(notifications, afterDispose);
    },
  );

  testWidgets('dispose also cancels a debounce before any request begins', (
    tester,
  ) async {
    var sends = 0;
    final controller = WebServiceProgressSyncController(
      send: (progress) async {
        sends++;
        return true;
      },
    );
    controller.observe(_progress(1));
    controller.dispose();
    await tester.pump(const Duration(seconds: 10));
    expect(sends, 0);
  });

  test('rejects invalid scheduling bounds', () {
    Future<bool> send(WebServiceBookProgress progress) async => true;
    expect(
      () =>
          WebServiceProgressSyncController(send: send, debounce: Duration.zero),
      throwsArgumentError,
    );
    expect(
      () => WebServiceProgressSyncController(
        send: send,
        debounce: const Duration(seconds: 3),
        maxWait: const Duration(seconds: 2),
      ),
      throwsArgumentError,
    );
    final controller = WebServiceProgressSyncController(send: send);
    addTearDown(controller.dispose);
    expect(
      () => controller.flush(timeout: const Duration(milliseconds: -1)),
      throwsArgumentError,
    );
  });
}
