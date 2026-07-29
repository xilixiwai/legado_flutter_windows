import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/privacy/privacy_vault_storage.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryVaultStorage implements PrivacyVaultStorage {
  var clearCount = 0;

  @override
  Future<void> clear() async {
    clearCount++;
  }
}

void main() {
  late SharedPreferences preferences;
  late _MemoryVaultStorage vaultStorage;
  late PrivacyModeProvider provider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    vaultStorage = _MemoryVaultStorage();
    provider = PrivacyModeProvider(
      preferences: preferences,
      vaultStorage: vaultStorage,
      pbkdf2Iterations: 100,
    );
    await provider.initialize();
  });

  test('启动时始终保持公共模式，且不会保存明文密码', () async {
    expect(provider.isPrivateMode, isFalse);
    expect(provider.hasPassword, isFalse);

    await provider.setPasswordAndUnlock('private-password');

    expect(provider.isPrivateMode, isTrue);
    expect(provider.hasPassword, isTrue);
    expect(
      preferences.getString('privacy_password_hash_v1'),
      isNot('private-password'),
    );
    expect(preferences.getString('privacy_password_salt_v1'), isNotEmpty);

    provider.lock();
    final restartedProvider = PrivacyModeProvider(
      preferences: preferences,
      vaultStorage: vaultStorage,
      pbkdf2Iterations: 100,
    );
    await restartedProvider.initialize();
    expect(restartedProvider.hasPassword, isTrue);
    expect(restartedProvider.isPrivateMode, isFalse);
  });

  test('只有正确密码能开启隐私模式', () async {
    await provider.setPasswordAndUnlock('private-password');
    provider.lock();

    expect(await provider.unlock('wrong-password'), isFalse);
    expect(provider.isPrivateMode, isFalse);
    expect(await provider.unlock('private-password'), isTrue);
    expect(provider.isPrivateMode, isTrue);
  });

  test('忘记密码清空私密资料库后可重新设置密码', () async {
    await provider.setPasswordAndUnlock('private-password');
    provider.lock();

    await provider.clearVaultAndPassword();

    expect(vaultStorage.clearCount, 1);
    expect(provider.hasPassword, isFalse);
    expect(provider.isPrivateMode, isFalse);
    expect(preferences.getString('privacy_password_hash_v1'), isNull);
    expect(preferences.getString('privacy_password_salt_v1'), isNull);

    await provider.setPasswordAndUnlock('new-private-password');
    expect(await provider.unlock('new-private-password'), isTrue);
  });

  test('私密会话中不允许直接清空正在使用的资料库', () async {
    await provider.setPasswordAndUnlock('private-password');

    expect(provider.clearVaultAndPassword(), throwsStateError);
    expect(vaultStorage.clearCount, 0);
  });

  test('密码计算不会将 Provider 的监听器链传入 isolate', () async {
    final unsendableCompleter = Completer<void>();
    provider.addListener(() {
      // 模拟界面监听器间接持有的不可跨 isolate 对象。
      if (unsendableCompleter.isCompleted) return;
    });

    await provider.setPasswordAndUnlock('private-password');

    expect(provider.hasPassword, isTrue);
    expect(provider.isPrivateMode, isTrue);
  });
}
