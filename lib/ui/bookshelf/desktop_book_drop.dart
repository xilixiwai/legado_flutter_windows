import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../utils/logger.dart';

/// The Windows window sends file paths only; validation and insertion remain
/// in the existing bookshelf import flow. The listener follows the data scope.
class DesktopBookDrop extends StatefulWidget {
  const DesktopBookDrop({
    required this.child,
    required this.importFiles,
    required this.isImporting,
    required this.onMessage,
    super.key,
  });

  final Widget child;
  final Future<(int, int)> Function(List<File>) importFiles;
  final bool Function() isImporting;
  final ValueChanged<String> onMessage;

  @override
  State<DesktopBookDrop> createState() => _DesktopBookDropState();
}

class _DesktopBookDropState extends State<DesktopBookDrop> {
  static const _channel = MethodChannel('legado/book_drop');
  static _DesktopBookDropState? _owner;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows) {
      _owner = this;
      _channel.setMethodCallHandler(_handleDrop);
      unawaited(_setEnabled(true));
    }
  }

  Future<void> _setEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setEnabled', enabled);
    } on MissingPluginException {
      // Widget tests and non-Windows embedders do not own a native window.
    } catch (error) {
      LogHelper.warning('设置窗口文件拖入失败', error: error);
    }
  }

  @override
  void dispose() {
    if (Platform.isWindows && identical(_owner, this)) {
      _owner = null;
      _channel.setMethodCallHandler(null);
      unawaited(_setEnabled(false));
    }
    super.dispose();
  }

  Future<void> _handleDrop(MethodCall call) async {
    if (call.method != 'filesDropped' || !mounted) return;
    final arguments = call.arguments;
    if (arguments is! List || arguments.any((path) => path is! String)) return;
    if (arguments.isEmpty) return;
    if (_busy || widget.isImporting()) {
      widget.onMessage('正在导入书籍，请完成后再次拖入');
      return;
    }
    _busy = true;
    try {
      final files = <File>[];
      var unsupported = 0;
      var folders = 0;
      for (final path in arguments.cast<String>()) {
        if (await FileSystemEntity.isDirectory(path)) {
          folders++;
        } else if (!const {
          '.txt',
          '.epub',
        }.contains(p.extension(path).toLowerCase())) {
          unsupported++;
        } else {
          files.add(File(path));
        }
      }
      if (!mounted) return;
      // A manual import may have started while file attributes were read.
      if (widget.isImporting()) {
        widget.onMessage('正在导入书籍，请完成后再次拖入');
        return;
      }
      final (success, fail) = files.isEmpty
          ? (0, 0)
          : await widget.importFiles(files);
      if (!mounted) return;
      widget.onMessage(
        [
          if (success > 0) '已处理 $success 本（已在书架的文件保留原数据）',
          if (fail > 0) '$fail 个文件导入失败，请检查文件是否存在、为空或可读取',
          if (unsupported > 0) '$unsupported 个文件格式不支持，仅支持 TXT、EPUB',
          if (folders > 0) '已忽略 $folders 个文件夹，请拖入书籍文件',
        ].join('；'),
      );
    } catch (error) {
      LogHelper.error('拖入书籍导入失败', error: error);
      if (mounted) widget.onMessage('导入失败，请检查文件是否可读取后重试；已有书籍保留');
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
