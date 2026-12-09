import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/model/local_book/local_book_reader_service.dart';
import 'package:legado_windows/model/progress_write_queue.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/bookmark_provider.dart';
import 'package:legado_windows/providers/bookshelf_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/providers/replace_rule_provider.dart';
import 'package:legado_windows/providers/tts_provider.dart';
import 'package:legado_windows/ui/reader/page_entities/page_flip_style.dart';
import 'package:legado_windows/ui/reader/page_entities/read_config.dart';
import 'package:legado_windows/ui/reader/page_entities/text_char.dart';
import 'package:legado_windows/ui/reader/page_entities/text_line.dart';
import 'package:legado_windows/ui/reader/page_entities/text_page.dart';
import 'package:legado_windows/ui/reader/painter/text_page_painter.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/reader/read_view.dart';
import 'package:legado_windows/ui/reader/reading_session_controller.dart';
import 'package:legado_windows/ui/reader/simulation/simulation_curl_geometry.dart';
import 'package:legado_windows/ui/reader/simulation/simulation_page_painter.dart';
import 'package:legado_windows/ui/reader/widgets/reader_chrome.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:legado_windows/ui/theme/moon_theme.dart';
import 'package:legado_windows/utils/path_utils.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import '../../helpers/reader_lifecycle.dart';

const _viewSize = Size(800, 600);
const _startHandle = ValueKey('reader-selection-start-handle');
const _endHandle = ValueKey('reader-selection-end-handle');
const _renderKey = ValueKey('simulation-widget-render');
const _config = ReadConfig(
  fontSize: 20,
  pagePaddingHorizontal: 40,
  pagePaddingVertical: 40,
  enableJustify: false,
  enableIndent: false,
  useThemeBackground: false,
  flipStyle: PageFlipStyle.simulation,
);

TextPage _page(int index, {bool link = false, int lineCount = 4}) => TextPage(
  pageIndex: index,
  chapterIndex: 0,
  pageWidth: _viewSize.width,
  pageHeight: _viewSize.height,
  lines: [
    for (var line = 0; line < lineCount; line++)
      TextLine(
        lineHeight: 40,
        lineWidth: 700,
        startOffset: line * 35,
        chars: [
          for (var i = 0; i < 35; i++)
            TextChar(
              char: String.fromCharCode(65 + (i + line * 5 + index) % 26),
              width: 20,
              height: 24,
              isLink: link,
              linkTarget: link ? 'chapter.xhtml#note' : null,
            ),
        ],
      ),
  ],
);

/// Observe the existing painter's public inputs, without private State calls.
dynamic _painter(WidgetTester tester) => tester
    .widget<CustomPaint>(
      find
          .descendant(
            of: find.byType(ReadView),
            matching: find.byType(CustomPaint),
          )
          .first,
    )
    .painter!;

bool _isCurl(WidgetTester tester) =>
    _painter(tester).runtimeType.toString() == '_AnimationPainter';

class _ViewFixture {
  _ViewFixture({this.style = PageFlipStyle.simulation, bool link = false})
    : page = _page(1, link: link);

  TextPage page;
  TextPage? next = _page(2);
  TextPage? previous = _page(0);
  ReadConfig config = _config;
  PageFlipStyle style;
  Size size = _viewSize;
  BoundaryPageResolver? resolver;
  final requests = ValueNotifier<SimulationTurnRequest?>(null);
  final invalidations = ValueNotifier(0);
  final links = <String>[];
  int forwards = 0;
  int backwards = 0;
  int menus = 0;

  int get commits => forwards + backwards;

  Future<void> mount(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _viewSize;
    addTearDown(tester.view.reset);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      requests.dispose();
      invalidations.dispose();
    });
    await rebuild(tester);
  }

  Future<void> rebuild(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox.fromSize(
            size: size,
            child: RepaintBoundary(
              key: _renderKey,
              child: ReadView(
                key: const ValueKey('simulation-test-view'),
                page: page,
                nextPage: next,
                previousPage: previous,
                config: config,
                flipStyle: style,
                simulationTurnRequests: requests,
                turnInvalidations: invalidations,
                resolveNextBoundaryPage: resolver,
                onNextPage: () {
                  forwards++;
                },
                onPreviousPage: () {
                  backwards++;
                },
                onToggleMenu: () => menus++,
                onLinkTap: links.add,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Explicit increasing timestamps make release velocity and the hold timer
/// describe the same real pointer events sent to the reader's Listener.
class _Input {
  _Input(this.tester);
  final WidgetTester tester;
  Duration clock = const Duration(seconds: 1);
  int pointer = 0;
  Offset position = Offset.zero;
  bool down = false;

  Offset global(Offset local) =>
      tester.getTopLeft(find.byType(ReadView)) + local;

  Future<void> press(Offset local) => pressGlobal(global(local));

  Future<void> pressGlobal(Offset point) async {
    expect(down, isFalse);
    down = true;
    pointer++;
    position = point;
    clock += const Duration(milliseconds: 1);
    await tester.sendEventToBinding(
      PointerDownEvent(
        pointer: pointer,
        position: point,
        timeStamp: clock,
        buttons: kPrimaryButton,
      ),
    );
    await tester.pump();
  }

  Future<void> move(Offset local, {int milliseconds = 16}) =>
      moveGlobal(global(local), milliseconds: milliseconds);

  Future<void> moveGlobal(Offset point, {int milliseconds = 16}) async {
    final delta = point - position;
    position = point;
    clock += Duration(milliseconds: milliseconds);
    await tester.sendEventToBinding(
      PointerMoveEvent(
        pointer: pointer,
        position: point,
        delta: delta,
        timeStamp: clock,
        buttons: kPrimaryButton,
      ),
    );
    await tester.pump(Duration(milliseconds: milliseconds));
  }

  Future<void> wait(int milliseconds) async {
    clock += Duration(milliseconds: milliseconds);
    await tester.pump(Duration(milliseconds: milliseconds));
  }

  Future<void> release({int milliseconds = 1}) async {
    clock += Duration(milliseconds: milliseconds);
    await tester.sendEventToBinding(
      PointerUpEvent(pointer: pointer, position: position, timeStamp: clock),
    );
    down = false;
    await tester.pump();
  }

  Future<void> cancel() async {
    clock += const Duration(milliseconds: 1);
    await tester.sendEventToBinding(
      PointerCancelEvent(
        pointer: pointer,
        position: position,
        timeStamp: clock,
      ),
    );
    down = false;
    await tester.pump();
  }

  Future<void> tap(Offset local) async {
    await press(local);
    await release(milliseconds: 10);
  }

  Future<void> tapGlobal(Offset point) async {
    await pressGlobal(point);
    await release(milliseconds: 10);
  }
}

Future<Uint8List> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_renderKey),
  );
  final image = (await tester.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
  try {
    final bytes = (await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    return Uint8List.fromList(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
  } finally {
    image.dispose();
  }
}

Future<void> _holdAndSelect(
  WidgetTester tester,
  _Input input, {
  Offset start = const Offset(100, 60),
  Offset end = const Offset(300, 100),
}) async {
  await input.press(start);
  await input.wait(261);
  expect(_painter(tester).selectionStartLine, isNotNull);
  await input.move(end);
  await input.release();
  expect(find.byKey(_startHandle), findsOneWidget);
  expect(find.byKey(_endHandle), findsOneWidget);
  expect(find.byTooltip('复制'), findsOneWidget);
}

void _expectRollback(WidgetTester tester) {
  expect(_isCurl(tester), isTrue);
  final dynamic painter = _painter(tester);
  expect(painter.simulationCurve, same(Curves.easeOutCubic));
  final corner = painter.simulationCorner as SimulationCorner;
  final target = Offset(
    corner.isLeft ? 0 : _viewSize.width,
    corner.isTop ? 0 : _viewSize.height,
  );
  expect(painter.simulationSettleTarget, target);
  final controller = painter.animation as AnimationController;
  expect(
    controller.duration,
    estimateSimulationCurlSettleDuration(
      _viewSize,
      currentTouch: painter.simulationSettleFrom as Offset,
      targetTouch: target,
    ),
  );
}

class _ReaderHarness {
  _ReaderHarness(this.tester);
  final WidgetTester tester;
  Directory? root;
  String? originalRoot;
  bool? originalPrivate;
  AppDatabase? database;
  TempProgressManager? progress;
  BookshelfProvider? shelf;
  ReadConfigProvider? config;
  ReplaceRuleProvider? rules;
  TtsProvider? tts;
  final session = ReadingSessionController(elapsedMilliseconds: () => 0);
  final gates = <int, Completer<void>>{};
  final entered = <int>[];
  bool closed = false;

  ReadView get view => tester.widget<ReadView>(find.byType(ReadView));

  Future<void> waitFor(bool Function() ready, String reason) async {
    for (var i = 0; i < 400 && !ready(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(ready(), isTrue, reason: reason);
  }

  Future<void> open() async {
    addTearDown(close);
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('flutter_tts'),
      (call) async =>
          call.method == 'getLanguages' || call.method == 'getVoices'
          ? <dynamic>[]
          : 1,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (call) async => call.method == 'isFocused',
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _viewSize;
    addTearDown(tester.view.reset);
    expect(ProgressWriteQueue.pendingCount, 0);
    ProgressWriteQueue.resetForTesting();
    originalRoot = PathUtils.projectRoot;
    originalPrivate = PathUtils.isUsingPrivateStorage;
    late Book book;
    await tester.runAsync(() async {
      root = await Directory.systemTemp.createTemp('simulation-reader-');
      PathUtils.init(projectRoot: root!.path);
      PathUtils.usePrivateStorage(false);
      database = AppDatabase.forTesting(NativeDatabase.memory());
      progress = TempProgressManager.forTesting('${root!.path}/progress.json');
      await progress!.ensureLoaded();
      final parts = [
        for (var chapter = 0; chapter < 3; chapter++)
          '第${chapter + 1}章 仿真翻页\n\n${List.generate(90, (line) => '山海之间的故事慢慢展开，清风翻动纸页。第$chapter章第$line段的正文继续，行间有足够文字验证真实分页与进度。').join('\n\n')}\n',
      ];
      final file = await File(
        '${root!.path}/sample.txt',
      ).writeAsString(parts.join());
      book = Book(
        bookUrl: 'local://${file.path}',
        origin: 'local',
        name: '仿真键盘测试',
        charset: 'UTF-8',
      );
      var offset = 0;
      await LocalBookReaderService(database!).saveChaptersToDb(book.bookUrl, [
        for (var i = 0; i < parts.length; i++)
          ChapterInfo(
            title: '第${i + 1}章 仿真翻页',
            startByte: offset,
            endByte: offset += utf8.encode(parts[i]).length,
          ),
      ]);
      await BookDao(database!).insertOrUpdateEntity(book);
      shelf = BookshelfProvider(database!, tempProgress: progress!);
      await shelf!.loadBooks();
      config = ReadConfigProvider();
      await config!.load();
      await config!.setAppVisualProfile(AppVisualProfile.moonHiddenSea);
      await config!.updateGlobalConfig(_config);
      rules = ReplaceRuleProvider(database!);
      await rules!.loadRules();
      tts = TtsProvider(database!);
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AppDatabase>.value(value: database!),
          ChangeNotifierProvider<BookshelfProvider>.value(value: shelf!),
          ChangeNotifierProvider<ReadConfigProvider>.value(value: config!),
          ChangeNotifierProvider<ReplaceRuleProvider>.value(value: rules!),
          ChangeNotifierProvider<TtsProvider>.value(value: tts!),
          ChangeNotifierProvider(create: (_) => BookmarkProvider(database!)),
        ],
        child: MaterialApp(
          theme: AppTheme.light(profile: AppVisualProfile.moonHiddenSea),
          builder: (_, child) => MoonSceneScope(
            needsTextBacking: false,
            panelOpacity: config!.uiAppearance.panelOpacity,
            child: child!,
          ),
          home: ReadPage(
            book: book,
            useIsolate: false,
            sessionForTesting: session,
            beforeChapterContentLoadForTesting: (chapter) async {
              final gate = gates[chapter];
              if (gate != null) {
                entered.add(chapter);
                await gate.future;
              }
            },
          ),
        ),
      ),
    );
    await waitFor(
      () =>
          find.byType(ReadView).evaluate().length == 1 &&
          find
              .byKey(const ValueKey('reader-chapter-loading'))
              .evaluate()
              .isEmpty,
      '真实本地目录、正文及分页必须就绪',
    );
    expect(view.flipStyle, PageFlipStyle.simulation);
    expect(view.nextPage, isNotNull);
    await tester.pump();
  }

  Future<void> close() async {
    if (closed) return;
    closed = true;
    for (final gate in gates.values) {
      if (!gate.isCompleted) gate.complete();
    }
    try {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await pumpReaderTestTask(tester, session.end(), '仿真测试阅读会话必须排空');
      await pumpReaderTestTask(
        tester,
        ProgressWriteQueue.flush(),
        '仿真测试的全局进度队列必须排空',
      );
      if (progress != null) {
        await pumpReaderTestTask(
          tester,
          progress!.persistNow(),
          '仿真测试临时进度必须完成落盘',
        );
      }
      if (database != null) await flushReaderTestSession(tester, database!);
    } finally {
      progress?.resetForTesting();
      shelf?.dispose();
      config?.dispose();
      rules?.dispose();
      tts?.dispose();
      try {
        if (database != null) {
          await closeReaderTestDatabase(tester, database!);
        }
      } finally {
        if (originalRoot != null) {
          PathUtils.init(projectRoot: originalRoot!);
          PathUtils.usePrivateStorage(originalPrivate!);
        }
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          null,
        );
        messenger.setMockMethodCallHandler(
          const MethodChannel('window_manager'),
          null,
        );
        final directory = root;
        if (directory != null) {
          await tester.runAsync(() async {
            expect(
              directory.absolute.path.startsWith(
                Directory.systemTemp.absolute.path,
              ),
              isTrue,
            );
            await directory.delete(recursive: true);
          });
        }
      }
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manager = windowManager;

  test('折痕阴影与高光不得污染纸卷外的下一页', () async {
    final geometry = SimulationCurlGeometry.compute(
      size: _viewSize,
      touch: const Offset(320, 360),
      corner: SimulationCorner.bottomRight,
    );
    final painter = TextPagePainter(
      page: _page(0, lineCount: 0),
      config: _config.copyWith(backgroundColor: Colors.white),
    );
    final recorder = ui.PictureRecorder();
    SimulationPagePainter(
      geometry: geometry,
      fromPainter: painter,
      toPainter: painter,
    ).paint(Canvas(recorder), _viewSize);
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(800, 600);
      try {
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        // e-h crosses g=(560,480) inside the destination reveal, about 67 DIP
        // away from the actual d-i paper edge; crease strokes must stay off it.
        const sample = Offset(560.5, 480.5);
        const offset = (480 * 800 + 560) * 4;
        expect(
          {
            'revealed': geometry.nextRevealPath.contains(sample),
            'paperBack': geometry.curledBackPath.contains(sample),
            'rgba': bytes.buffer.asUint8List(bytes.offsetInBytes + offset, 4),
          },
          {
            'revealed': true,
            'paperBack': false,
            'rgba': [255, 255, 255, 255],
          },
          reason: '纸卷外的目标页必须保持原色，不能被 e-h 阴影／高光覆盖',
        );
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  });

  for (final scenario in [
    (
      point: const Offset(720, 80),
      corner: SimulationCorner.topRight,
      forward: true,
    ),
    (
      point: const Offset(720, 500),
      corner: SimulationCorner.bottomRight,
      forward: true,
    ),
    (
      point: const Offset(80, 80),
      corner: SimulationCorner.topLeft,
      forward: false,
    ),
    (
      point: const Offset(80, 500),
      corner: SimulationCorner.bottomLeft,
      forward: false,
    ),
  ]) {
    testWidgets('${scenario.corner.name} 点击斜卷且只提交一次', (tester) async {
      final fixture = _ViewFixture();
      await fixture.mount(tester);
      final input = _Input(tester);
      await input.tap(scenario.point);
      expect(_isCurl(tester), isTrue);
      expect(_painter(tester).simulationCorner, scenario.corner);
      expect(_painter(tester).isForward, scenario.forward);
      expect(fixture.commits, 0);
      await tester.pump(const Duration(milliseconds: 100));
      expect(_painter(tester).progress, greaterThan(0));
      expect(fixture.commits, 0);
      await tester.pump(simulationTapCurlDuration);
      expect(fixture.forwards, scenario.forward ? 1 : 0);
      expect(fixture.backwards, scenario.forward ? 0 : 1);
      await tester.pump(const Duration(seconds: 1));
      expect(fixture.commits, 1);
    });
  }

  for (final scenario in [
    (start: const Offset(600, 500), dx: 28.0, forward: false),
    (start: const Offset(200, 80), dx: -28.0, forward: true),
  ]) {
    testWidgets('实际 dx=${scenario.dx} 决定拖页方向且内部起手平滑', (tester) async {
      final fixture = _ViewFixture();
      await fixture.mount(tester);
      final input = _Input(tester);
      await input.press(scenario.start);
      await input.move(scenario.start + Offset(scenario.dx, 0));
      expect(_isCurl(tester), isTrue);
      final dynamic first = _painter(tester);
      expect(first.isForward, scenario.forward);
      final touch = first.simulationTouch as Offset;
      final edgeX = scenario.forward ? _viewSize.width : 0.0;
      expect((touch.dx - edgeX).abs(), lessThan(45));
      await input.move(scenario.start + Offset(scenario.dx * 3, -15));
      expect(_painter(tester).simulationTouch, isNot(touch));
      expect(_painter(tester).isForward, scenario.forward);
      await input.cancel();
      _expectRollback(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(fixture.commits, 0);
    });
  }

  testWidgets('实时跟手更新实际绘制帧并在达标释放后提交', (tester) async {
    final fixture = _ViewFixture();
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.press(const Offset(680, 500));
    await input.move(const Offset(640, 480));
    final first = await _pixels(tester);
    final touch = _painter(tester).simulationTouch;
    await input.move(const Offset(480, 400));
    expect(_painter(tester).simulationTouch, isNot(touch));
    final second = await _pixels(tester);
    expect(listEquals(first, second), isFalse, reason: '移动必须改变已经绘制的中间帧');
    expect(fixture.commits, 0);
    await input.wait(120);
    await input.release();
    expect(_painter(tester).simulationCurve, same(Curves.easeOutCubic));
    expect(fixture.commits, 0);
    await tester.pump(const Duration(milliseconds: 400));
    expect(fixture.forwards, 1);
    expect(fixture.backwards, 0);
  });

  testWidgets('右侧向右达标拖动提交上一页', (tester) async {
    final fixture = _ViewFixture();
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.press(const Offset(600, 500));
    await input.move(const Offset(700, 480));
    await input.wait(120);
    await input.release();
    await tester.pump(const Duration(milliseconds: 400));
    expect(fixture.backwards, 1);
    expect(fixture.forwards, 0);
  });

  testWidgets('短距离快速水平释放可按速度提交', (tester) async {
    final fixture = _ViewFixture();
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.press(const Offset(700, 500));
    await input.move(const Offset(690, 500), milliseconds: 5);
    await input.move(const Offset(675, 500), milliseconds: 5);
    await input.move(const Offset(660, 500), milliseconds: 5);
    await input.move(const Offset(645, 500), milliseconds: 5);
    await input.release();
    await tester.pump(const Duration(milliseconds: 400));
    expect(fixture.forwards, 1);
  });

  testWidgets('短慢拖使用估算时长与 easeOutCubic 回弹', (tester) async {
    final fixture = _ViewFixture();
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.press(const Offset(700, 500));
    await input.move(const Offset(665, 495), milliseconds: 120);
    await input.wait(150);
    await input.release();
    _expectRollback(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(fixture.commits, 0);
    await tester.pump(); // Release the completed rollback painter after paint.
    expect(_isCurl(tester), isFalse);
  });

  testWidgets('拖过阈值后反向越过起点必须回正', (tester) async {
    final fixture = _ViewFixture();
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.press(const Offset(650, 500));
    await input.move(const Offset(510, 450));
    await input.move(const Offset(680, 480));
    await input.release();
    if (_isCurl(tester)) _expectRollback(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(fixture.commits, 0);
  });

  testWidgets('PointerCancel 对长且快速的拖页始终平滑回弹', (tester) async {
    final fixture = _ViewFixture();
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.press(const Offset(700, 500));
    await input.move(const Offset(560, 430));
    await input.cancel();
    _expectRollback(tester);
    await tester.pump(const Duration(milliseconds: 20));
    expect(_isCurl(tester), isTrue);
    expect(fixture.commits, 0);
    await tester.pump(const Duration(milliseconds: 400));
    expect(fixture.commits, 0);
  });

  testWidgets('垂直主轴与死区内移动不提前启动仿真', (tester) async {
    final fixture = _ViewFixture();
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.press(const Offset(650, 400));
    await input.move(const Offset(636, 405));
    expect(_isCurl(tester), isFalse);
    await input.move(const Offset(620, 480));
    expect(_isCurl(tester), isFalse);
    await input.release();
    await tester.pump(const Duration(milliseconds: 500));
    expect(fixture.commits, 0);
  });

  for (final style in PageFlipStyle.values) {
    testWidgets('${style.name} 长按静止触发选字，扩选和空白点按不翻页', (tester) async {
      final fixture = _ViewFixture(style: style);
      await fixture.mount(tester);
      final input = _Input(tester);
      await input.press(const Offset(100, 60));
      await input.wait(259);
      expect(_painter(tester).selectionStartLine, isNull);
      await input.wait(2);
      expect(_painter(tester).selectionStartLine, 0);
      expect(_painter(tester).selectionStartChar, 3);
      expect(_painter(tester).selectionEndChar, 4);
      await input.move(const Offset(300, 100));
      expect(_painter(tester).selectionEndLine, 1);
      expect(_painter(tester).selectionEndChar, 13);
      expect(_isCurl(tester), isFalse);
      await input.release();
      expect(find.byTooltip('复制'), findsOneWidget);
      final selected = _painter(tester).selectionEndChar;
      await input.press(const Offset(720, 400));
      await input.move(const Offset(540, 400));
      await input.release();
      expect(_painter(tester).selectionEndChar, selected);
      expect(fixture.commits, 0);
      await input.tap(const Offset(720, 500));
      expect(find.byKey(_startHandle), findsNothing);
      expect(_painter(tester).selectionStartLine, isNull);
      expect(fixture.commits, 0);
      await input.tap(const Offset(720, 500));
      await tester.pump(const Duration(milliseconds: 800));
      expect(fixture.forwards, 1, reason: '退出选字后原模式仍能点击翻页');
    });
  }

  testWidgets('长按阈值期内 14px 手抖保留原始锚点', (tester) async {
    final fixture = _ViewFixture();
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.press(const Offset(100, 60));
    await input.move(const Offset(114, 60), milliseconds: 120);
    expect(_isCurl(tester), isFalse);
    await input.wait(141);
    expect(_painter(tester).selectionStartChar, 3);
    await input.move(const Offset(300, 100));
    expect(_painter(tester).selectionEndLine, 1);
    await input.release();
    expect(fixture.commits, 0);
  });

  testWidgets('起止手柄分别拖动并跨越端点，复制仍按规范化范围', (tester) async {
    final fixture = _ViewFixture();
    await fixture.mount(tester);
    final input = _Input(tester);
    String? copied;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await _holdAndSelect(
      tester,
      input,
      start: const Offset(100, 140),
      end: const Offset(300, 140),
    );
    await input.pressGlobal(tester.getCenter(find.byKey(_startHandle)));
    await input.move(const Offset(400, 170));
    expect(_painter(tester).selectionStartLine, 2);
    expect(_painter(tester).selectionStartChar, 18);
    expect(_painter(tester).selectionEndChar, 13);
    expect(_isCurl(tester), isFalse);
    await input.release();
    await input.pressGlobal(tester.getCenter(find.byKey(_endHandle)));
    await input.move(const Offset(140, 170));
    expect(_painter(tester).selectionEndLine, 2);
    expect(_painter(tester).selectionEndChar, 5);
    await input.release();
    expect(fixture.commits, 0);
    await input.tapGlobal(tester.getCenter(find.byTooltip('复制')));
    expect(copied, fixture.page.lines[2].plainTextRange(5, 18));
    expect(find.byKey(_startHandle), findsNothing);
    expect(fixture.commits, 0);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('选字态与手柄拖动阻断键盘请求和滚轮', (tester) async {
    final fixture = _ViewFixture();
    await fixture.mount(tester);
    final input = _Input(tester);
    await _holdAndSelect(
      tester,
      input,
      start: const Offset(100, 140),
      end: const Offset(300, 140),
    );
    fixture.requests.value = const SimulationTurnRequest(
      forward: true,
      serial: 1,
    );
    input.clock += const Duration(milliseconds: 1);
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: input.global(const Offset(720, 500)),
        scrollDelta: const Offset(0, 200),
        timeStamp: input.clock,
      ),
    );
    await input.pressGlobal(tester.getCenter(find.byKey(_startHandle)));
    await input.move(const Offset(200, 170));
    fixture.requests.value = const SimulationTurnRequest(
      forward: false,
      serial: 2,
    );
    await input.release();
    await tester.pump(const Duration(seconds: 1));
    expect(_isCurl(tester), isFalse);
    expect(fixture.commits, 0);
    expect(find.byKey(_startHandle), findsOneWidget);
  });

  testWidgets('EPUB 链接点击优先于左右翻页区', (tester) async {
    final fixture = _ViewFixture(link: true);
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.tap(const Offset(100, 60));
    await input.tap(const Offset(700, 60));
    await tester.pump(const Duration(seconds: 1));
    expect(fixture.links, ['chapter.xhtml#note', 'chapter.xhtml#note']);
    expect(fixture.commits, 0);
    expect(_isCurl(tester), isFalse);
  });

  testWidgets('未提交点击卷页可由新的长按抢占并平滑复位', (tester) async {
    final fixture = _ViewFixture();
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.tap(const Offset(720, 500));
    await input.wait(30);
    expect(_isCurl(tester), isTrue);
    await input.press(const Offset(100, 60));
    await input.wait(261);
    expect(_painter(tester).selectionStartChar, 3);
    _expectRollback(tester);
    await input.move(const Offset(300, 100));
    expect(_painter(tester).selectionEndLine, 1);
    await input.release();
    await tester.pump(const Duration(milliseconds: 500));
    expect(fixture.commits, 0);
    expect(find.byKey(_endHandle), findsOneWidget);
  });

  testWidgets('边界 resolver 等待中长按可抢占且迟到结果不翻页', (tester) async {
    final pending = Completer<TextPage?>();
    final fixture = _ViewFixture()
      ..next = null
      ..resolver = () => pending.future;
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.tap(const Offset(720, 500));
    await input.press(const Offset(100, 60));
    await input.wait(261);
    expect(_painter(tester).selectionStartChar, 3);
    pending.complete(_page(2));
    await tester.pump();
    await input.move(const Offset(300, 100));
    await input.release();
    await tester.pump(const Duration(milliseconds: 600));
    expect(_isCurl(tester), isFalse);
    expect(fixture.commits, 0);
    expect(find.byKey(_endHandle), findsOneWidget);
  });

  testWidgets('快速明确拖页先取得归属，之后停留不会变成长按', (tester) async {
    final fixture = _ViewFixture();
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.press(const Offset(650, 60));
    await input.move(const Offset(550, 60));
    await input.wait(400);
    expect(_isCurl(tester), isTrue);
    expect(_painter(tester).selectionStartLine, isNull);
    fixture.requests.value = const SimulationTurnRequest(
      forward: false,
      serial: 1,
    );
    expect(_painter(tester).isForward, isTrue);
    await input.release();
    await tester.pump(const Duration(milliseconds: 400));
    expect(fixture.forwards, 1);
    expect(fixture.backwards, 0);
  });

  for (final change in ['resize', 'config', 'page', 'freeze']) {
    testWidgets('$change 使活动仿真失效且不迟到提交', (tester) async {
      final fixture = _ViewFixture();
      await fixture.mount(tester);
      final input = _Input(tester);
      await input.tap(const Offset(720, 500));
      await input.wait(70);
      expect(_isCurl(tester), isTrue);
      switch (change) {
        case 'resize':
          fixture.size = const Size(650, 500);
          break;
        case 'config':
          fixture.config = fixture.config.copyWith(fontSize: 22);
          break;
        case 'page':
          fixture.page = _page(3);
          break;
        case 'freeze':
          fixture.invalidations.value++;
          break;
      }
      await fixture.rebuild(tester);
      expect(_isCurl(tester), isFalse);
      await tester.pump(const Duration(seconds: 1));
      expect(fixture.commits, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('dispose 活动卷页和 pending 长按均不残留计时或迟到回调', (tester) async {
    final fixture = _ViewFixture();
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.tap(const Offset(720, 500));
    await input.wait(30);
    await input.press(const Offset(100, 60));
    await input.wait(100);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
    expect(fixture.commits, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('旧边界 resolver 完成不能解锁新请求或迟到提交', (tester) async {
    final fixture = _ViewFixture()..next = null;
    final first = Completer<TextPage?>();
    final second = Completer<TextPage?>();
    var requests = 0;
    fixture.resolver = () => ++requests == 1 ? first.future : second.future;
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.tap(const Offset(720, 500));
    expect(requests, 1);
    fixture.invalidations.value++;
    await tester.pump();
    await input.tap(const Offset(720, 500));
    expect(requests, 2);
    first.complete(_page(2));
    await tester.pump();
    await input.tap(const Offset(720, 500));
    expect(requests, 2, reason: '旧 finally 不得清除新 resolver 的输入锁');
    expect(fixture.commits, 0);
    second.complete(_page(2));
    await tester.pump();
    await tester
        .pump(); // The Future continuation schedules the replacement painter.
    expect(_isCurl(tester), isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    expect(fixture.forwards, 1);
  });

  testWidgets('滚动模式仍由垂直拖动滚过页边界', (tester) async {
    final fixture = _ViewFixture(style: PageFlipStyle.scroll);
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.press(const Offset(650, 400));
    for (var i = 1; i <= 4; i++) {
      await input.move(Offset(650, 400 - i * 40));
    }
    await input.release();
    await tester.pump();
    expect(fixture.forwards, 1);
    expect(fixture.backwards, 0);
  });

  for (final reverse in [false, true]) {
    testWidgets('跨行选区按行顺序高亮，与字符索引大小无关 reverse=$reverse', (tester) async {
      final fixture = _ViewFixture()
        ..config = _config.copyWith(
          textColor: Colors.transparent,
          backgroundColor: Colors.white,
        );
      await fixture.mount(tester);
      final input = _Input(tester);
      await input.press(
        reverse ? const Offset(100, 100) : const Offset(400, 60),
      );
      await input.wait(261);
      await input.move(
        reverse ? const Offset(400, 60) : const Offset(100, 100),
      );
      final pixels = await _pixels(tester);
      List<int> pixel(int x, int y) =>
          pixels.sublist((y * 800 + x) * 4, (y * 800 + x) * 4 + 4);
      expect(pixel(430, 45), isNot([255, 255, 255, 255]));
      expect(pixel(100, 45), [255, 255, 255, 255]);
      expect(pixel(70, 85), isNot([255, 255, 255, 255]));
      expect(pixel(200, 85), [255, 255, 255, 255]);
      await input.release();
      expect(fixture.commits, 0);
    });
  }

  for (final style in [
    PageFlipStyle.cover,
    PageFlipStyle.slide,
    PageFlipStyle.simulation,
  ]) {
    testWidgets('${style.name} 完成帧保留目标页绘制，帧后仅提交一次', (tester) async {
      // Ahem renders all letters alike, so use different line counts to make
      // the source and destination visibly distinct in the raster assertion.
      final fixture = _ViewFixture(style: style)..next = _page(2, lineCount: 1);
      await fixture.mount(tester);
      final oldPixels = await _pixels(tester);
      final input = _Input(tester);
      await input.tap(const Offset(720, 500));
      final controller = _painter(tester).animation as AnimationController;
      // InterpolationSimulation reports done strictly after its duration.
      await tester.pump(controller.duration! + const Duration(milliseconds: 1));
      expect(_isCurl(tester), isTrue, reason: '完成帧必须保留动画终态而非闪回源页');
      expect(_painter(tester).progress, 1);
      expect(controller.status, AnimationStatus.completed);
      expect(_painter(tester).toPage, same(fixture.next));
      final completedPixels = await _pixels(tester);
      expect(listEquals(oldPixels, completedPixels), isFalse);
      expect(fixture.forwards, 1);
      fixture.page = fixture.next!;
      fixture.next = _page(3);
      await fixture.rebuild(tester);
      expect(_isCurl(tester), isFalse);
      expect(_painter(tester).page, same(fixture.page));
      await tester.pump(const Duration(seconds: 1));
      expect(fixture.commits, 1);
    });
  }

  testWidgets('resize 与动画完成同帧时仍须撤销提交', (tester) async {
    final fixture = _ViewFixture();
    await fixture.mount(tester);
    final input = _Input(tester);
    await input.tap(const Offset(720, 500));
    await input.wait(40);
    tester.view.physicalSize = const Size(780, 580);
    await tester.pump(simulationTapCurlDuration);
    expect(fixture.commits, 0);
    expect(_isCurl(tester), isFalse);
  });

  testWidgets('真实 ReadPage 的五类按键走仿真动画且连续请求不堆叠', (tester) async {
    expect(manager, same(windowManager));
    final harness = _ReaderHarness(tester);
    await harness.open();
    var expected = harness.view.page.pageIndex;
    for (final scenario in [
      (key: LogicalKeyboardKey.arrowRight, forward: true),
      (key: LogicalKeyboardKey.space, forward: true),
      (key: LogicalKeyboardKey.pageDown, forward: true),
      (key: LogicalKeyboardKey.arrowLeft, forward: false),
      (key: LogicalKeyboardKey.pageUp, forward: false),
    ]) {
      final before = harness.view.page;
      await tester.sendKeyEvent(scenario.key);
      await tester.pump();
      expect(harness.view.page, same(before));
      expect(_isCurl(tester), isTrue);
      expect(_painter(tester).isForward, scenario.forward);
      expect(
        _painter(tester).simulationCorner,
        scenario.forward
            ? SimulationCorner.bottomRight
            : SimulationCorner.bottomLeft,
      );
      expect(
        (_painter(tester).animation as AnimationController).duration,
        simulationKeyboardCurlDuration,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pump(const Duration(milliseconds: 70));
      expect(harness.view.page, same(before));
      await tester.pump(const Duration(milliseconds: 300));
      expected += scenario.forward ? 1 : -1;
      await harness.waitFor(
        () => harness.view.page.pageIndex == expected,
        '按键动画完成后仅提交一个真实页码变化',
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(harness.view.page.pageIndex, expected);
      expect(_isCurl(tester), isFalse);
    }
    expect(tester.takeException(), isNull);
    await harness.close();
  });

  testWidgets('真实 ReadPage 切章冻结取消活动 curl 并保持旧页至新章发布', (tester) async {
    expect(manager, same(windowManager));
    final harness = _ReaderHarness(tester);
    await harness.open();
    harness.view.onToggleMenu!();
    await tester.pump();
    final nextChapter = tester
        .widget<ReaderBottomToolbar>(find.byType(ReaderBottomToolbar))
        .onNext!;
    harness.view.onToggleMenu!();
    await tester.pump();
    final original = harness.view;
    final gate = Completer<void>();
    harness.gates[1] = gate;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(_isCurl(tester), isTrue);
    nextChapter();
    await harness.waitFor(
      () => harness.entered.contains(1),
      '真实切章必须经过受控内容读取边界',
    );
    expect(harness.view.page, same(original.page));
    expect(harness.view.key, original.key);
    expect(_isCurl(tester), isFalse);
    await tester.pump(const Duration(milliseconds: 800));
    expect(harness.view.page, same(original.page));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(const Duration(milliseconds: 400));
    expect(harness.view.page, same(original.page));
    gate.complete();
    await harness.waitFor(
      () =>
          harness.view.page.chapterIndex == 1 &&
          find
              .byKey(const ValueKey('reader-chapter-loading'))
              .evaluate()
              .isEmpty,
      '释放内容后原子发布新章',
    );
    expect(harness.view.page.pageIndex, 0);
    await tester.pump(const Duration(milliseconds: 800));
    expect(harness.view.page.chapterIndex, 1);
    expect(harness.view.page.pageIndex, 0);
    expect(tester.takeException(), isNull);
    await harness.close();
  });
}
