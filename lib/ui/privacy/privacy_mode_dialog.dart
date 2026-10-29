import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/privacy_mode_provider.dart';
import '../../utils/logger.dart';

class PrivacyModeDialog {
  PrivacyModeDialog._();

  static Future<void> show(BuildContext context) async {
    final privacyMode = context.read<PrivacyModeProvider>();
    if (privacyMode.isPrivateMode) {
      final shouldLock = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('退出隐私模式'),
          content: const Text('退出后会立即回到公共资料库。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('退出'),
            ),
          ],
        ),
      );
      if (shouldLock == true) privacyMode.lock();
      return;
    }

    if (!privacyMode.hasPassword) {
      await _setPasswordAndUnlock(context, privacyMode);
      return;
    }

    // 密码校验在对话框内部完成：错误与异常都就地显示在输入框下方，不会因为
    // 立刻重新弹出对话框而被遮住，也不会出现“关掉窗口却什么都没发生”。
    while (true) {
      if (!context.mounted || privacyMode.isPrivateMode) return;
      final outcome = await showDialog<_UnlockOutcome>(
        context: context,
        builder: (_) => _UnlockPrivacyDialog(unlock: privacyMode.unlock),
      );
      if (!context.mounted) return;
      if (outcome == null || outcome == _UnlockOutcome.cancelled) return;
      if (outcome == _UnlockOutcome.unlocked) return;

      final shouldClear = await _confirmClearVault(context);
      if (!shouldClear || !context.mounted) continue;
      try {
        await privacyMode.clearVaultAndPassword();
      } catch (error, stackTrace) {
        LogHelper.error(
          '清空隐私资料库失败',
          error: error,
          stackTrace: stackTrace,
        );
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('清空隐私资料库失败: ${_describeError(error)}')));
        continue;
      }
      if (!context.mounted) return;
      await _setPasswordAndUnlock(context, privacyMode);
      return;
    }
  }

  static Future<void> _setPasswordAndUnlock(
    BuildContext context,
    PrivacyModeProvider privacyMode,
  ) async {
    final password = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _SetPrivacyPasswordDialog(),
    );
    if (password == null) return;
    try {
      await privacyMode.setPasswordAndUnlock(password);
    } catch (error, stackTrace) {
      LogHelper.error('设置隐私密码失败', error: error, stackTrace: stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('设置隐私密码失败: ${_describeError(error)}')));
    }
  }

  static Future<bool> _confirmClearVault(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => const _ClearPrivacyVaultDialog(),
        ) ??
        false;
  }
}

/// 只取异常的类型与简短描述用于界面提示；不写入密码、哈希或盐。
String _describeError(Object error) {
  final text = error.toString();
  return text.length > 160 ? '${text.substring(0, 160)}…' : text;
}

enum _UnlockOutcome { unlocked, forgotPassword, cancelled }

class _UnlockPrivacyDialog extends StatefulWidget {
  const _UnlockPrivacyDialog({required this.unlock});

  /// 密码校验入口。返回 false 表示密码不匹配；抛出异常表示校验过程本身失败
  /// （例如后台 isolate 不可用、凭据无法解析），两者要给用户不同的反馈。
  final Future<bool> Function(String password) unlock;

  @override
  State<_UnlockPrivacyDialog> createState() => _UnlockPrivacyDialogState();
}

class _UnlockPrivacyDialogState extends State<_UnlockPrivacyDialog> {
  final _controller = TextEditingController();
  bool _obscureText = true;
  bool _submitting = false;
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // 校验期间按钮已禁用；这里再挡一次，避免回车与点击并发触发两次解锁。
    if (_submitting) return;
    final password = _controller.text;
    if (password.isEmpty) {
      setState(() => _errorText = '请输入密码');
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    final bool matched;
    try {
      matched = await widget.unlock(password);
    } catch (error, stackTrace) {
      LogHelper.error('隐私模式解锁失败', error: error, stackTrace: stackTrace);
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorText = '解锁失败：${_describeError(error)}';
      });
      return;
    }

    if (!mounted) return;
    if (matched) {
      Navigator.pop(context, _UnlockOutcome.unlocked);
      return;
    }
    setState(() {
      _submitting = false;
      _errorText = '密码错误，请重试';
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('开启隐私模式'),
      content: SizedBox(
        width: 340,
        child: TextField(
          controller: _controller,
          autofocus: true,
          obscureText: _obscureText,
          enabled: !_submitting,
          enableSuggestions: false,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: '隐私密码',
            errorText: _errorText,
            suffixIcon: IconButton(
              tooltip: _obscureText ? '显示密码' : '隐藏密码',
              icon: Icon(_obscureText ? Icons.visibility : Icons.visibility_off),
              onPressed: _submitting
                  ? null
                  : () => setState(() => _obscureText = !_obscureText),
            ),
          ),
          onChanged: (_) {
            if (_errorText != null) setState(() => _errorText = null);
          },
          onSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting
              ? null
              : () =>
                    Navigator.pop(context, _UnlockOutcome.forgotPassword),
          child: const Text('忘记密码'),
        ),
        TextButton(
          onPressed: _submitting
              ? null
              : () => Navigator.pop(context, _UnlockOutcome.cancelled),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('开启'),
        ),
      ],
    );
  }
}

class _SetPrivacyPasswordDialog extends StatefulWidget {
  const _SetPrivacyPasswordDialog();

  @override
  State<_SetPrivacyPasswordDialog> createState() =>
      _SetPrivacyPasswordDialogState();
}

class _SetPrivacyPasswordDialogState extends State<_SetPrivacyPasswordDialog> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscureText = true;
  String? _errorText;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    final password = _passwordController.text;
    if (password.length < 6) {
      setState(() => _errorText = '密码至少需要 6 个字符');
      return;
    }
    if (password != _confirmController.text) {
      setState(() => _errorText = '两次输入的密码不一致');
      return;
    }
    Navigator.pop(context, password);
  }

  @override
  Widget build(BuildContext context) {
    final visibilityIcon = IconButton(
      tooltip: _obscureText ? '显示密码' : '隐藏密码',
      icon: Icon(_obscureText ? Icons.visibility : Icons.visibility_off),
      onPressed: () => setState(() => _obscureText = !_obscureText),
    );
    return AlertDialog(
      title: const Text('设置隐私密码'),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _passwordController,
              autofocus: true,
              obscureText: _obscureText,
              enableSuggestions: false,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: '新密码',
                errorText: _errorText,
                suffixIcon: visibilityIcon,
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirmController,
              obscureText: _obscureText,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(labelText: '确认密码'),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _submit, child: const Text('设置并开启')),
      ],
    );
  }
}

class _ClearPrivacyVaultDialog extends StatefulWidget {
  const _ClearPrivacyVaultDialog();

  @override
  State<_ClearPrivacyVaultDialog> createState() =>
      _ClearPrivacyVaultDialogState();
}

class _ClearPrivacyVaultDialogState extends State<_ClearPrivacyVaultDialog> {
  final _confirmationController = TextEditingController();

  @override
  void dispose() {
    _confirmationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isConfirmed = _confirmationController.text == '清空';
    return AlertDialog(
      title: const Text('清空隐私资料库'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('此操作会永久删除私密书籍、书源、阅读记录和私密缓存，公共资料不会受影响。'),
            const SizedBox(height: 16),
            TextField(
              controller: _confirmationController,
              decoration: const InputDecoration(labelText: '输入“清空”确认'),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (isConfirmed) Navigator.pop(context, true);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('取消'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: isConfirmed ? () => Navigator.pop(context, true) : null,
          child: const Text('清空并重设'),
        ),
      ],
    );
  }
}
