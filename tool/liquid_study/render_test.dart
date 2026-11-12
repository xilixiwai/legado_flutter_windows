// Real Flutter raster output. No HTML, painted UI stand-ins or fake covers.
// Run from the isolated worktree with Flutter's test command.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:crypto/crypto.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/bookshelf/liquid_study_book_card.dart';
import 'study_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const outputRoot = String.fromEnvironment(
    'LIQUID_STUDY_OUTPUT',
    defaultValue: 'build/liquid-study',
  );
  const output = '$outputRoot/screens';
  final records = <Map<String, dynamic>>[];

  testWidgets(
    'three independent shelves, identical real data and raster conditions',
    (tester) async {
      debugDisableShadows = false;
      addTearDown(() {
        debugDisableShadows = true;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
      await tester.runAsync(() async {
        for (final (family, file) in [
          ('Segoe UI', 'segoeui.ttf'),
          ('Microsoft YaHei UI', 'msyh.ttc'),
          ('Roboto', 'msyh.ttc'),
        ]) {
          final bytes = await File('C:/Windows/Fonts/$file').readAsBytes();
          await (FontLoader(
            family,
          )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
        }
        final manifest =
            jsonDecode(await rootBundle.loadString('FontManifest.json'))
                as List;
        for (final entry in manifest) {
          final loader = FontLoader(entry['family']);
          for (final font in entry['fonts']) {
            loader.addFont(rootBundle.load(font['asset']));
          }
          await loader.load();
        }
        await Directory(output).create(recursive: true);
      });
      final items = (await tester.runAsync(loadStudyItems))!;
      expect(items.length, 11);

      Future<void> save(StudyAppState app, String name, {Rect? crop}) async {
        final boundary =
            app.captureKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final dpr = tester.view.devicePixelRatio;
        await tester.runAsync(() async {
          final full = await boundary.toImage(pixelRatio: dpr);
          ui.Image out = full;
          if (crop != null) {
            final bounded = crop.intersect(Offset.zero & boundary.size);
            final src = Rect.fromLTWH(
              bounded.left * dpr,
              bounded.top * dpr,
              bounded.width * dpr,
              bounded.height * dpr,
            );
            final recorder = ui.PictureRecorder();
            ui.Canvas(
              recorder,
            ).drawImageRect(full, src, Offset.zero & src.size, ui.Paint());
            out = await recorder.endRecording().toImage(
              src.width.round(),
              src.height.round(),
            );
          }
          final bytes = (await out.toByteData(
            format: ui.ImageByteFormat.png,
          ))!.buffer.asUint8List();
          await File('$output/$name.png').writeAsBytes(bytes);
          records.add({
            'file': '$name.png',
            'logicalViewport': [boundary.size.width, boundary.size.height],
            'dpr': dpr,
            'physicalPixels': [out.width, out.height],
            'textScale': tester.platformDispatcher.textScaleFactor,
            'sha256': sha256.convert(bytes).toString(),
            'crop': crop == null
                ? null
                : [crop.left, crop.top, crop.width, crop.height],
          });
          if (!identical(out, full)) out.dispose();
          full.dispose();
        });
      }

      for (final design in StudyDesign.values) {
        for (final dark in [false, true]) {
          tester.view.devicePixelRatio = 2;
          tester.view.physicalSize = const Size(2560, 1600);
          final key = GlobalKey<StudyAppState>();
          await tester.pumpWidget(
            StudyApp(
              key: key,
              items: items,
              initialDesign: design,
              initialDark: dark,
              reviewControls: false,
            ),
          );
          await tester.runAsync(() async {
            for (final item in items) {
              await precacheImage(item.cover!, key.currentContext!);
            }
          });
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '${design.name} overflow during normal render',
          );
          final name = '${design.name}-${dark ? 'dark' : 'light'}';
          await save(key.currentState!, '$name-shelf');
          if (design == StudyDesign.codex) {
            await save(
              key.currentState!,
              '$name-navigation',
              crop: const Rect.fromLTWH(8, 8, 200, 784),
            );
          }
          final card = design == StudyDesign.codex
              ? find.byKey(ValueKey('study-card-${items.first.book.bookUrl}'))
              : find.byKey(const ValueKey('comparison-card-0'));
          expect(card, findsOneWidget);
          final cardRect = tester.getRect(card);
          await save(
            key.currentState!,
            '$name-card',
            crop: cardRect.inflate(12),
          );
          final pointer = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await pointer.addPointer(location: const Offset(-10, -10));
          await pointer.moveTo(cardRect.center);
          if (design == StudyDesign.glm) {
            key.currentState!.setComparisonHover(0);
          }
          await tester.pump(const Duration(milliseconds: 150));
          await save(
            key.currentState!,
            '$name-hover',
            crop: cardRect
                .expandToInclude(
                  cardRect.shift(Offset(cardRect.width * 2 + 40, 0)),
                )
                .inflate(12),
          );
          await pointer.moveTo(const Offset(-10, -10));
          await pointer.removePointer();
          if (design == StudyDesign.glm) {
            key.currentState!.setComparisonHover(null);
          }
          if (design == StudyDesign.codex) {
            await tester.tap(find.byKey(const ValueKey('study-multiselect')));
            await tester.pump();
            for (final index in [0, 2]) {
              await tester.tap(
                find.byKey(ValueKey('study-card-${items[index].book.bookUrl}')),
              );
              await tester.pump();
            }
            expect(
              key.currentState!.pageKey.currentState!.selectedIds.length,
              2,
            );
          } else {
            key.currentState!.show(
              variant: design,
              night: dark,
              selection: true,
            );
          }
          await tester.pumpAndSettle();
          await save(key.currentState!, '$name-selection');
          await save(
            key.currentState!,
            '$name-states',
            crop: cardRect
                .expandToInclude(
                  cardRect.shift(Offset(cardRect.width * 2 + 40, 0)),
                )
                .inflate(12),
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
        }
      }

      for (final (viewport, scale, suffix) in [
        (const Size(640, 720), 1.0, 'narrow'),
        (const Size(640, 720), 1.25, 'narrow-dpi150-text125'),
        (const Size(1280, 800), 1.25, 'dpi150-text125'),
      ]) {
        for (final dark in [false, true]) {
          tester.view.devicePixelRatio = 1.5;
          tester.view.physicalSize = viewport * 1.5;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          final key = GlobalKey<StudyAppState>();
          await tester.pumpWidget(
            StudyApp(
              key: key,
              items: items,
              initialDark: dark,
              reviewControls: false,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '$viewport / 150% DPI / text $scale',
          );
          await save(
            key.currentState!,
            'codex-${dark ? 'dark' : 'light'}-$suffix',
          );
          await tester.drag(
            find.byKey(const ValueKey('study-grid')),
            const Offset(0, -420),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await save(
            key.currentState!,
            'codex-${dark ? 'dark' : 'light'}-$suffix-scrolled',
          );
          await tester.pumpWidget(const SizedBox.shrink());
        }
      }
      await tester.runAsync(
        () => File('$outputRoot/render-evidence.json').writeAsString(
          const JsonEncoder.withIndent('  ').convert({
            'renderer': 'Flutter test engine / native widgets',
            'wide': '1280x800 logical / DPR 2 / text scale 1.0',
            'narrow': '640x720 logical / DPR 1.5 / text scale 1.25',
            'books': items
                .map((i) => {'title': i.book.name, 'author': i.book.author})
                .toList(),
            'images': records,
          }),
        ),
      );
      expect(find.byType(LiquidStudyBookCard), findsNothing);
      debugDisableShadows = true;
    },
  );
}
