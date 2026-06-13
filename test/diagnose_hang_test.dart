import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 隔离诊断测试：逐步定位 ReadPage 初始化卡点
void main() {
  late Directory tmpDir;

  setUp(() {
    tmpDir = Directory.systemTemp.createTempSync('diag_');
  });

  tearDown(() {
    tmpDir.deleteSync(recursive: true);
  });

  /// 记录诊断日志到文件（绕过 flutter test 输出缓存）
  void diag(String msg) {
    final f = File('${tmpDir.path}/diag.log');
    f.writeAsStringSync('${DateTime.now().toIso8601String()} $msg\n', mode: FileMode.append);
  }

  test('诊断1: File I/O 是否正常', () async {
    final file = File('${tmpDir.path}/test.txt');
    await file.writeAsString('测试文件内容\n第1章 测试\n内容正文', encoding: utf8);
    final fileSize = await file.length();
    final content = await file.readAsString(encoding: utf8);
    diag('fileSize=$fileSize contentLen=${content.length}');
    expect(fileSize, greaterThan(0));
    expect(content, contains('第1章'));
  });

  testWidgets('诊断2: pumpWidget + postFrameCallback 是否正常', (tester) async {
    bool callbackFired = false;
    bool buildRan = false;

    await tester.pumpWidget(
      _TestWidget(
        onInitState: () {
          diag('诊断2: initState');
          WidgetsBinding.instance.addPostFrameCallback((_) {
            diag('诊断2: postFrameCallback fired');
            callbackFired = true;
          });
        },
        onBuild: () {
          if (!buildRan) {
            diag('诊断2: build');
            buildRan = true;
          }
        },
      ),
    );

    await tester.pump(const Duration(milliseconds: 100));
    diag('诊断2: after pump, callbackFired=$callbackFired');
    expect(callbackFired, isTrue);
  });

  testWidgets('诊断3: FocusNode + autofocus 是否正常', (tester) async {
    final focusNode = FocusNode();
    bool focusGained = false;
    bool callbackFired = false;

    focusNode.addListener(() {
      if (focusNode.hasFocus) {
        diag('诊断3: focusNode gained focus');
        focusGained = true;
      }
    });

    await tester.pumpWidget(
      _FocusTestWidget(
        focusNode: focusNode,
        onInitState: () {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            diag('诊断3: postFrameCallback');
            focusNode.requestFocus();
            callbackFired = true;
          });
        },
      ),
    );

    await tester.pump(const Duration(milliseconds: 100));
    diag('诊断3: after pump, focusGained=$focusGained callbackFired=$callbackFired');
  });

  testWidgets('诊断4: MaterialApp + Stack + CustomPaint 是否正常', (tester) async {
    bool buildDone = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              Center(
                child: CustomPaint(
                  painter: _DummyPainter(),
                  size: Size.infinite,
                  child: const Text('test content'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 100));
    diag('诊断4: MaterialApp+Stack+CustomPaint pump done');
    expect(find.text('test content'), findsOneWidget);
    buildDone = true;
    diag('诊断4: find.text passes');
  });

  testWidgets('诊断5: CircularProgressIndicator 持续动画下 pump 是否正常', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                const Text('正在加载...'),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(seconds: 2));
    diag('诊断5: after pump(2s)');
    await tester.pump(const Duration(seconds: 2));
    diag('诊断5: after pump(4s)');
    expect(find.text('正在加载...'), findsOneWidget);
    diag('诊断5: all done');
  });
}

class _TestWidget extends StatefulWidget {
  final VoidCallback? onInitState;
  final VoidCallback? onBuild;

  const _TestWidget({this.onInitState, this.onBuild});

  @override
  State<_TestWidget> createState() => _TestWidgetState();
}

class _TestWidgetState extends State<_TestWidget> {
  @override
  void initState() {
    super.initState();
    widget.onInitState?.call();
  }

  @override
  Widget build(BuildContext context) {
    widget.onBuild?.call();
    return const Text('test');
  }
}

class _FocusTestWidget extends StatefulWidget {
  final FocusNode focusNode;
  final VoidCallback? onInitState;

  const _FocusTestWidget({required this.focusNode, this.onInitState});

  @override
  State<_FocusTestWidget> createState() => _FocusTestWidgetState();
}

class _FocusTestWidgetState extends State<_FocusTestWidget> {
  @override
  void initState() {
    super.initState();
    widget.onInitState?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: widget.focusNode,
      autofocus: true,
      child: const Text('focus test'),
    );
  }
}

class _DummyPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {}
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
