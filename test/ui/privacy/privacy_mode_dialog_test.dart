import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/ui/privacy/privacy_mode_dialog.dart';

/// 校验过程抛异常（例如后台 isolate 起不来），用来区分“密码不匹配”与“解锁失败”。
class _ThrowingUnlockProvider extends PrivacyModeProvider {
  _ThrowingUnlockProvider({required super.preferences, super.pbkdf2Iterations});

  @override
  Future<bool> unlock(String password) async {
    throw StateError('模拟后台 isolate 不可用');
  }
}

/// 可控的校验入口，用来验证校验期间不会重复提交。
class _GatedUnlockProvider extends PrivacyModeProvider {
  _GatedUnlockProvider({required super.preferences, super.pbkdf2Iterations});

  final List<String> calls = <String>[];
  final Completer<bool> gate = Completer<bool>();

  @override
  Future<bool> unlock(String password) {
    calls.add(password);
    return gate.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpHost(WidgetTester tester, PrivacyModeProvider target) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<PrivacyModeProvider>.value(
        value: target,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => PrivacyModeDialog.show(context),
                  child: const Text('打开隐私模式'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> openDialog(
    WidgetTester tester,
    PrivacyModeProvider target,
  ) async {
    await pumpHost(tester, target);
    await tester.tap(find.text('打开隐私模式'));
    await tester.pumpAndSettle();
    expect(find.text('开启隐私模式'), findsOneWidget);
  }

  /// PBKDF2 走的是真实后台 isolate，flutter_test 的 fake async 不会推进它，
  /// 必须用 runAsync 让真实事件循环跑一段，再 pump 把结果刷进界面。
  Future<void> driveRealAsync(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  /// 造一个已有密码、当前处于公共模式的状态。
  Future<PrivacyModeProvider> readyProvider(WidgetTester tester) async {
    late PrivacyModeProvider instance;
    await tester.runAsync(() async {
      instance = PrivacyModeProvider(
        preferences: await SharedPreferences.getInstance(),
        pbkdf2Iterations: 1,
      );
      await instance.initialize();
      await instance.setPasswordAndUnlock('secret123');
      instance.lock();
    });
    expect(instance.hasPassword, isTrue);
    expect(instance.isPrivateMode, isFalse);
    return instance;
  }

  Finder dialogTextField() => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(TextField),
  );

  Finder inDialog(String text) =>
      find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

  testWidgets('空密码给出提示且不关闭对话框', (tester) async {
    final provider = await readyProvider(tester);
    addTearDown(provider.dispose);
    await openDialog(tester, provider);

    await tester.tap(find.text('开启'));
    await tester.pumpAndSettle();

    expect(inDialog('请输入密码'), findsOneWidget);
    expect(find.text('开启隐私模式'), findsOneWidget);
    expect(provider.isPrivateMode, isFalse);
  });

  testWidgets('错误密码就地提示“密码错误，请重试”且对话框保持打开', (tester) async {
    final provider = await readyProvider(tester);
    addTearDown(provider.dispose);
    await openDialog(tester, provider);

    await tester.enterText(dialogTextField(), 'wrong-password');
    await tester.tap(find.text('开启'));
    await driveRealAsync(tester);

    expect(inDialog('密码错误，请重试'), findsOneWidget);
    expect(find.text('开启隐私模式'), findsOneWidget);
    // 提示必须在对话框里，而不是被下一层遮住的 SnackBar。
    expect(find.byType(SnackBar), findsNothing);
    expect(provider.isPrivateMode, isFalse);

    await tester.enterText(dialogTextField(), 'secret123');
    await tester.pumpAndSettle();
    expect(inDialog('密码错误，请重试'), findsNothing);
  });

  testWidgets('正确密码解锁成功并关闭对话框', (tester) async {
    final provider = await readyProvider(tester);
    addTearDown(provider.dispose);
    await openDialog(tester, provider);

    await tester.enterText(dialogTextField(), 'secret123');
    await tester.tap(find.text('开启'));
    await driveRealAsync(tester);

    expect(provider.isPrivateMode, isTrue);
    expect(find.text('开启隐私模式'), findsNothing);
  });

  testWidgets('取消与点击遮罩都不改变隐私模式', (tester) async {
    final provider = await readyProvider(tester);
    addTearDown(provider.dispose);
    await openDialog(tester, provider);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('开启隐私模式'), findsNothing);
    expect(provider.isPrivateMode, isFalse);

    await tester.tap(find.text('打开隐私模式'));
    await tester.pumpAndSettle();
    expect(find.text('开启隐私模式'), findsOneWidget);

    // 点遮罩等价于 ESC，走同一条“返回 null”的取消路径。
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.text('开启隐私模式'), findsNothing);
    expect(provider.isPrivateMode, isFalse);
  });

  testWidgets('解锁过程抛异常时给出可诊断提示，而不是沉默', (tester) async {
    late _ThrowingUnlockProvider throwing;
    await tester.runAsync(() async {
      throwing = _ThrowingUnlockProvider(
        preferences: await SharedPreferences.getInstance(),
        pbkdf2Iterations: 1,
      );
      await throwing.initialize();
      await throwing.setPasswordAndUnlock('secret123');
      throwing.lock();
    });
    addTearDown(throwing.dispose);

    await openDialog(tester, throwing);
    await tester.enterText(dialogTextField(), 'secret123');
    await tester.tap(find.text('开启'));
    await tester.pumpAndSettle();

    expect(inDialog('解锁失败：Bad state: 模拟后台 isolate 不可用'), findsOneWidget);
    expect(find.text('开启隐私模式'), findsOneWidget);
    expect(throwing.isPrivateMode, isFalse);
  });

  testWidgets('校验期间禁止重复提交', (tester) async {
    late _GatedUnlockProvider gated;
    await tester.runAsync(() async {
      gated = _GatedUnlockProvider(
        preferences: await SharedPreferences.getInstance(),
        pbkdf2Iterations: 1,
      );
      await gated.initialize();
      await gated.setPasswordAndUnlock('secret123');
      gated.lock();
    });
    addTearDown(gated.dispose);

    await openDialog(tester, gated);
    await tester.enterText(dialogTextField(), 'secret123');
    await tester.tap(find.text('开启'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    // 按钮已被禁用，重复点击不应再次发起校验。
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    await tester.pump();

    gated.gate.complete(false);
    // Completer 是在真实 zone 里建的，回调要走 runAsync 才推得动；随后两帧
    // 刷新界面即可（这里不用 pumpAndSettle，光标闪烁会让 settle 一直等）。
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(gated.calls, hasLength(1));
    expect(inDialog('密码错误，请重试'), findsOneWidget);
  });
}
