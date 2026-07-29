import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../privacy/privacy_vault_storage.dart';

/// 控制应用内私密资料库的解锁会话。
///
/// 密码只保存带随机盐的 PBKDF2-HMAC-SHA256 校验值，应用重启后不会恢复
/// 解锁状态。该模式提供应用内资料隔离，不对 SQLite 文件本身加密。
class PrivacyModeProvider extends ChangeNotifier {
  PrivacyModeProvider({
    this.preferences,
    PrivacyVaultStorage? vaultStorage,
    this.pbkdf2Iterations = _defaultPbkdf2Iterations,
  }) : _vaultStorage = vaultStorage ?? const FilePrivacyVaultStorage() {
    if (pbkdf2Iterations <= 0) {
      throw ArgumentError.value(
        pbkdf2Iterations,
        'pbkdf2Iterations',
        'PBKDF2 迭代次数必须大于 0',
      );
    }
  }

  static const int _defaultPbkdf2Iterations = 120000;
  static const String _passwordHashKey = 'privacy_password_hash_v1';
  static const String _passwordSaltKey = 'privacy_password_salt_v1';

  final PrivacyVaultStorage _vaultStorage;
  final int pbkdf2Iterations;
  SharedPreferences? preferences;

  bool _isInitialized = false;
  bool _hasPassword = false;
  bool _isPrivateMode = false;

  bool get isInitialized => _isInitialized;
  bool get hasPassword => _hasPassword;
  bool get isPrivateMode => _isPrivateMode;

  Future<void> initialize() async {
    if (_isInitialized) return;
    final resolvedPreferences =
        preferences ?? await SharedPreferences.getInstance();
    preferences = resolvedPreferences;
    _hasPassword =
        (resolvedPreferences.getString(_passwordHashKey)?.isNotEmpty ??
            false) &&
        (resolvedPreferences.getString(_passwordSaltKey)?.isNotEmpty ?? false);
    _isInitialized = true;
    notifyListeners();
  }

  Future<void> setPasswordAndUnlock(String password) async {
    _ensureInitialized();
    _validatePassword(password);

    final salt = _createSalt();
    final hash = await _derivePasswordHash(password, salt);
    final resolvedPreferences = preferences!;
    await resolvedPreferences.setString(_passwordSaltKey, salt);
    await resolvedPreferences.setString(_passwordHashKey, hash);

    _hasPassword = true;
    _isPrivateMode = true;
    notifyListeners();
  }

  Future<bool> unlock(String password) async {
    _ensureInitialized();
    if (!_hasPassword) return false;

    final resolvedPreferences = preferences!;
    final salt = resolvedPreferences.getString(_passwordSaltKey);
    final savedHash = resolvedPreferences.getString(_passwordHashKey);
    if (salt == null || savedHash == null) return false;

    late final bool isMatch;
    try {
      final derivedHash = await _derivePasswordHash(password, salt);
      isMatch = _constantTimeEquals(
        base64Decode(derivedHash),
        base64Decode(savedHash),
      );
    } on FormatException {
      return false;
    }
    if (!isMatch) return false;

    _isPrivateMode = true;
    notifyListeners();
    return true;
  }

  void lock() {
    if (!_isPrivateMode) return;
    _isPrivateMode = false;
    notifyListeners();
  }

  /// 忘记密码后的恢复操作。
  ///
  /// 调用方必须确认当前处于公共模式，再明确征得用户同意后执行。它会
  /// 删除私密数据库和私密缓存，并移除旧密码校验值；公共资料不会受影响。
  Future<void> clearVaultAndPassword() async {
    _ensureInitialized();
    if (_isPrivateMode) {
      throw StateError('退出隐私模式后才能清空私密资料库');
    }

    await _vaultStorage.clear();
    final resolvedPreferences = preferences!;
    await resolvedPreferences.remove(_passwordHashKey);
    await resolvedPreferences.remove(_passwordSaltKey);
    _hasPassword = false;
    notifyListeners();
  }

  void _ensureInitialized() {
    if (!_isInitialized) {
      throw StateError('隐私模式尚未初始化');
    }
  }

  void _validatePassword(String password) {
    if (password.length < 6) {
      throw ArgumentError.value(password, 'password', '密码至少需要 6 个字符');
    }
    if (password.length > 128) {
      throw ArgumentError.value(password, 'password', '密码不能超过 128 个字符');
    }
  }

  String _createSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64Encode(bytes);
  }

  Future<String> _derivePasswordHash(String password, String salt) async {
    // Capture only sendable values. Referring to an instance field here can
    // capture the ChangeNotifier listener chain, which may indirectly retain
    // Drift database objects and BuildContext values that an isolate cannot send.
    final saltBytes = base64Decode(salt);
    final iterations = pbkdf2Iterations;
    final bytes = await Isolate.run(
      () => _derivePbkdf2Sha256(password, saltBytes, iterations),
    );
    return base64Encode(bytes);
  }
}

List<int> _derivePbkdf2Sha256(String password, List<int> salt, int iterations) {
  final hmac = Hmac(sha256, utf8.encode(password));
  final output = <int>[];
  const derivedLength = 32;

  for (var blockIndex = 1; output.length < derivedLength; blockIndex++) {
    final input = Uint8List(salt.length + 4)
      ..setRange(0, salt.length, salt)
      ..buffer.asByteData().setUint32(salt.length, blockIndex);
    var current = hmac.convert(input).bytes;
    final block = List<int>.from(current);

    for (var iteration = 1; iteration < iterations; iteration++) {
      current = hmac.convert(current).bytes;
      for (var index = 0; index < block.length; index++) {
        block[index] ^= current[index];
      }
    }
    output.addAll(block);
  }

  return output.sublist(0, derivedLength);
}

bool _constantTimeEquals(List<int> left, List<int> right) {
  if (left.length != right.length) return false;
  var difference = 0;
  for (var index = 0; index < left.length; index++) {
    difference |= left[index] ^ right[index];
  }
  return difference == 0;
}
