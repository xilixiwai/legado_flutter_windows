import 'package:flutter/material.dart';
import 'logger.dart';

/// 统一错误处理工具
///
/// 提供三种典型场景的标准化处理：
/// - [handle] — 模型/服务层：记录错误 + 返回默认值
/// - [showSnackBar] — UI 层：安全显示用户提示
/// - [setProviderError] — Provider 层：设置错误状态 + 通知
class AppError {
  AppError._();

  /// 模型/服务层：记录错误并返回默认值
  ///
  /// 用法：
  /// ```dart
  /// try { ... } catch (e, st) {
  ///   return AppError.handle([], e, st, tag: 'BookInfo', message: '获取书籍信息失败');
  /// }
  /// ```
  static T handle<T>(
    T fallback,
    Object e,
    StackTrace st, {
    required String tag,
    String? message,
  }) {
    LogHelper.error(
      '[$tag] ${message ?? "操作失败"}',
      error: e,
      stackTrace: st,
    );
    return fallback;
  }

  /// UI 层：安全显示 SnackBar（自动检查 mounted）
  ///
  /// 用法：
  /// ```dart
  /// } catch (e, st) {
  ///   LogHelper.error('[页面] 操作失败', error: e, stackTrace: st);
  ///   AppError.showSnackBar(context, '操作失败: $e');
  /// }
  /// ```
  static void showSnackBar(
    BuildContext context,
    String message, {
    Color? color,
  }) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  /// Provider 层：设置错误状态并通知监听者
  ///
  /// 用法：
  /// ```dart
  /// } catch (e, st) {
  ///   AppError.setProviderError(
  ///     (msg) => _errorMessage = msg,
  ///     notifyListeners,
  ///     e, st,
  ///     tag: 'Bookshelf',
  ///     message: '加载书架失败',
  ///   );
  /// }
  /// ```
  static void setProviderError(
    void Function(String?) setter,
    void Function() notify,
    Object e,
    StackTrace st, {
    required String tag,
    String? message,
  }) {
    setter(message ?? '操作失败: $e');
    LogHelper.error(
      '[$tag] ${message ?? "操作失败"}',
      error: e,
      stackTrace: st,
    );
    notify();
  }
}
