import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/subscription/book_source_import_bridge.dart';
import 'package:webview_windows/webview_windows.dart';

const link =
    'yuedu://booksource/importonline?src=https://example.com/source.json';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('DOM 与原生重复事件只执行一次；后续点击仍可更新同一书源', () async {
    final pending = Completer<int>();
    var calls = 0;
    final successes = <int>[];
    final bridge = BookSourceImportBridge(
      importOnline: (_) {
        calls++;
        return calls == 1 ? pending.future : Future.value(1);
      },
      onImported: successes.add,
      onError: (e, _) => fail('$e'),
    );
    addTearDown(bridge.dispose);
    final first = bridge.importLink(link);
    await bridge.importLink(link);
    bridge.handleMessage(jsonEncode({'type': 'bookSourceImport', 'url': link}));
    expect(calls, 1);
    pending.complete(2);
    await first;
    await bridge.importLink(link);
    expect(calls, 2);
    expect(successes, [2, 1]);
  });

  test('失败后相同链接可重试，不永久锁住', () async {
    var calls = 0;
    final errors = <Object>[];
    final successes = <int>[];
    final bridge = BookSourceImportBridge(
      importOnline: (_) async {
        if (++calls == 1) throw const FormatException('invalid JSON');
        return 1;
      },
      onImported: successes.add,
      onError: (e, _) => errors.add(e),
    );
    addTearDown(bridge.dispose);
    await bridge.importLink(link);
    await bridge.importLink(link);
    expect(calls, 2);
    expect(errors.single, isFormatException);
    expect(successes, [1]);
  });

  test('释放后不导入，也不将异步结果发送给已关闭页面', () async {
    final pending = Completer<int>();
    var calls = 0;
    final bridge = BookSourceImportBridge(
      importOnline: (_) {
        calls++;
        return pending.future;
      },
      onImported: (_) => fail('disposed callback'),
      onError: (_, _) => fail('disposed callback'),
    );
    final first = bridge.importLink(link);
    bridge.dispose();
    pending.complete(1);
    await first;
    await bridge.importLink(link);
    expect(calls, 1);
  });

  test('普通导航、其他协议和无效消息不触发书源导入', () async {
    final bridge = BookSourceImportBridge(
      importOnline: (_) => throw StateError('unexpected import'),
      onImported: (_) => fail('unexpected success'),
      onError: (e, _) => fail('$e'),
    );
    addTearDown(bridge.dispose);
    for (final value in [
      'https://example.com',
      'mailto:a@b.com',
      'yuedu://rss/importonline?src=x',
    ]) {
      await bridge.importLink(value);
    }
    for (final value in [
      null,
      42,
      '{bad',
      [],
      {'type': 'bookSourceImport', 'url': 42},
      {'type': 'subscriptionNavigation', 'url': link},
    ]) {
      bridge.handleMessage(value);
    }
    expect(BookSourceImportBridge.decodeMessage('{bad'), isNull);
  });

  test('真实插件通道安装 opt-in，原生事件与 DOM 消息共用导入门禁', () async {
    const plugin = MethodChannel('io.jns.webview.win');
    const instance = MethodChannel('io.jns.webview.win/77');
    const events = MethodChannel('io.jns.webview.win/77/events');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(
      plugin,
      (call) async => call.method == 'initialize' ? {'textureId': 77} : null,
    );
    messenger.setMockMethodCallHandler(instance, (call) async {
      calls.add(call);
      return call.method == 'addScriptToExecuteOnDocumentCreated'
          ? 'script-1'
          : null;
    });
    messenger.setMockMethodCallHandler(events, (_) async => null);
    final imported = Completer<int>();
    final controller = WebviewController();
    await controller.initialize();
    final bridge = BookSourceImportBridge(
      importOnline: (value) async {
        expect(value, link);
        return 1;
      },
      onImported: imported.complete,
      onError: imported.completeError,
    );
    try {
      await bridge.install(controller);
      expect(
        calls
            .singleWhere((c) => c.method == 'setNavigationInterceptionPrefixes')
            .arguments,
        [
          'yuedu://booksource/importonline?',
          'legado://booksource/importonline?',
        ],
      );
      final data = const StandardMethodCodec().encodeSuccessEnvelope({
        'type': 'navigationIntercepted',
        'value': link,
      });
      await messenger.handlePlatformMessage(
        'io.jns.webview.win/77/events',
        data,
        (_) {},
      );
      expect(await imported.future, 1);
      expect(
        calls.any((c) => c.method == 'stop' || c.method == 'goBack'),
        isFalse,
      );
    } finally {
      bridge.dispose();
      await controller.dispose();
      messenger.setMockMethodCallHandler(plugin, null);
      messenger.setMockMethodCallHandler(instance, null);
      messenger.setMockMethodCallHandler(events, null);
    }
  });

  test('WebView 请求通道传递 method、headers、body 且旧 loadUrl 仍只传 URL', () async {
    const plugin = MethodChannel('io.jns.webview.win');
    const instance = MethodChannel('io.jns.webview.win/81');
    const events = MethodChannel('io.jns.webview.win/81/events');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(
      plugin,
      (call) async => call.method == 'initialize' ? {'textureId': 81} : null,
    );
    messenger.setMockMethodCallHandler(instance, (call) async {
      calls.add(call);
      return null;
    });
    messenger.setMockMethodCallHandler(events, (_) async => null);
    final controller = WebviewController();
    try {
      await controller.initialize();
      await controller.loadUrl('https://example.test/ordinary');
      final body = Uint8List.fromList([0x7b, 0x7d]);
      await controller.loadRequest(
        url: 'https://example.test/post',
        method: 'POST',
        headers: const {'Content-Type': 'application/json'},
        body: body,
      );

      expect(calls[0].method, 'loadUrl');
      expect(calls[0].arguments, 'https://example.test/ordinary');
      expect(calls[1].method, 'loadRequest');
      final arguments = calls[1].arguments as Map<dynamic, dynamic>;
      expect(arguments['url'], 'https://example.test/post');
      expect(arguments['method'], 'POST');
      expect(arguments['headers'], const {'Content-Type': 'application/json'});
      expect(arguments['body'], orderedEquals(body));
    } finally {
      await controller.dispose();
      messenger.setMockMethodCallHandler(plugin, null);
      messenger.setMockMethodCallHandler(instance, null);
      messenger.setMockMethodCallHandler(events, null);
    }
  });
}
