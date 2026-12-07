import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/reading_session_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';

/// Drive both real IO and the widget test's FakeAsync without cross-zone waits.
Future<void> pumpReaderTestTask(
  WidgetTester tester,
  Future<void> operation,
  String reason,
) async {
  var completed = false;
  Object? failure;
  StackTrace? failureStack;
  final observed = operation.then<void>(
    (_) => completed = true,
    onError: (Object error, StackTrace stack) {
      failure = error;
      failureStack = stack;
      completed = true;
    },
  );
  for (var i = 0; i < 400 && !completed; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(completed, isTrue, reason: reason);
  await observed;
  if (failure != null) {
    Error.throwWithStackTrace(failure!, failureStack!);
  }
}

/// Reader.dispose starts this write asynchronously; finish it before teardown.
Future<void> flushReaderTestSession(
  WidgetTester tester,
  AppDatabase database,
) => pumpReaderTestTask(
  tester,
  ReadingSessionDao.waitForPendingWrites(database),
  '阅读会话写入必须在关闭数据库前完成',
);

/// Only the final test owner closes the DB; reader reopen helpers keep it alive.
Future<void> closeReaderTestDatabase(
  WidgetTester tester,
  AppDatabase database,
) async {
  // Drift creates Timer.run when the last query listener is cancelled. A
  // duration (including zero) advances its fake clock; pump() alone does not.
  Object? failure;
  StackTrace? failureStack;
  try {
    await tester.pump(Duration.zero);
    await flushReaderTestSession(tester, database);
  } catch (error, stack) {
    failure = error;
    failureStack = stack;
  } finally {
    try {
      await pumpReaderTestTask(
        tester,
        database.close(),
        '测试数据库必须完成Drift流收尾并关闭',
      );
    } catch (error, stack) {
      if (failure == null) rethrow;
      Error.throwWithStackTrace(
        TestFailure(
          '阅读会话收尾失败: $failure\n$failureStack\n'
          '数据库关闭也失败: $error\n$stack',
        ),
        failureStack!,
      );
    }
  }
  if (failure != null) {
    Error.throwWithStackTrace(failure, failureStack!);
  }
}
