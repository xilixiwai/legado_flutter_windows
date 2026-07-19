import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/privacy_mode_provider.dart';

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

    while (context.mounted && !privacyMode.isPrivateMode) {
      final request = await showDialog<_PrivacyUnlockRequest>(
        context: context,
        builder: (_) => const _UnlockPrivacyDialog(),
      );
      if (!context.mounted || request == null) return;

      if (request.forgotPassword) {
        final shouldClear = await _confirmClearVault(context);
        if (!shouldClear || !context.mounted) continue;
        try {
          await privacyMode.clearVaultAndPassword();
        } catch (error) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('清空隐私资料库失败: $error')));
          continue;
        }
        if (!context.mounted) return;
        await _setPasswordAndUnlock(context, privacyMode);
        return;
      }

      final unlocked = await privacyMode.unlock(request.password!);
      if (unlocked || !context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('密码错误，请重试')));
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
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('设置隐私密码失败: $error')));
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

class _PrivacyUnlockRequest {
  const _PrivacyUnlockRequest.password(this.password) : forgotPassword = false;
  const _PrivacyUnlockRequest.forgot() : password = null, forgotPassword = true;

  final String? password;
  final bool forgotPassword;
}

class _UnlockPrivacyDialog extends StatefulWidget {
  const _UnlockPrivacyDialog();

  @override
  State<_UnlockPrivacyDialog> createState() => _UnlockPrivacyDialogState();
}

class _UnlockPrivacyDialogState extends State<_UnlockPrivacyDialog> {
  final _controller = TextEditingController();
  bool _obscureText = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('开启隐私模式'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        obscureText: _obscureText,
        enableSuggestions: false,
        autocorrect: false,
        decoration: InputDecoration(
          labelText: '隐私密码',
          suffixIcon: IconButton(
            tooltip: _obscureText ? '显示密码' : '隐藏密码',
            icon: Icon(_obscureText ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _obscureText = !_obscureText),
          ),
        ),
        onSubmitted: (value) {
          if (value.isNotEmpty) {
            Navigator.pop(context, _PrivacyUnlockRequest.password(value));
          }
        },
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.pop(context, const _PrivacyUnlockRequest.forgot()),
          child: const Text('忘记密码'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () {
            final password = _controller.text;
            if (password.isNotEmpty) {
              Navigator.pop(context, _PrivacyUnlockRequest.password(password));
            }
          },
          child: const Text('开启'),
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
