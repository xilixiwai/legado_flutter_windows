import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:crypto/crypto.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const stage = String.fromEnvironment('BUSINESS_STAGE', defaultValue: 'after');
  testWidgets(
    'three real production pages and legacy regression matrix',
    (tester) async {
      debugDisableShadows = false;
      WidgetController.hitTestWarningShouldBeFatal = true;
      addTearDown(() {
        debugDisableShadows = true;
        tester.view.reset();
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
        final fonts =
            jsonDecode(await rootBundle.loadString('FontManifest.json'))
                as List;
        for (final entry in fonts) {
          final loader = FontLoader(entry['family']);
          for (final f in entry['fonts']) {
            loader.addFont(rootBundle.load(f['asset']));
          }
          await loader.load();
        }
        await Directory(
          'build/optical-business/$stage',
        ).create(recursive: true);
      });
      final records = <Map<String, dynamic>>[];
      for (final profile in AppVisualProfile.values) {
        for (final dark in [false, true]) {
          tester.view.devicePixelRatio = 1.5;
          tester.view.physicalSize = const Size(1920, 1200);
          tester.platformDispatcher.textScaleFactorTestValue = 1;
          final f = BusinessFixture();
          await tester.runAsync(() => f.initialize(profile, dark));
          final key = GlobalKey();
          await tester.pumpWidget(RepaintBoundary(key: key, child: f.app()));
          await settleBusiness(tester);
          final base = '${profile.name}-${dark ? 'dark' : 'light'}';
          Future<void> save(String name) async {
            await tester.pump();
            expect(tester.takeException(), isNull);
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            await tester.runAsync(() async {
              final raster = await boundary.toImage(
                pixelRatio: tester.view.devicePixelRatio,
              );
              final bytes = (await raster.toByteData(
                format: ui.ImageByteFormat.png,
              ))!.buffer.asUint8List();
              await File(
                'build/optical-business/$stage/$base-$name.png',
              ).writeAsBytes(bytes);
              raster.dispose();
              records.add({
                'name': '$base-$name',
                'logical': [boundary.size.width, boundary.size.height],
                'dpr': tester.view.devicePixelRatio,
                'textScale': tester.platformDispatcher.textScaleFactor,
                'sha256': sha256.convert(bytes).toString(),
              });
            });
          }

          await navigateBusiness(tester, 1);
          await save('discovery');
          if (profile == AppVisualProfile.optical &&
              stage.startsWith('material-')) {
            await tester.tap(find.byType(TextField).first);
            await tester.pump();
            await save('discovery-focus');
          }
          await tester.tap(find.text('山海书库').first);
          await tester.pump(const Duration(milliseconds: 250));
          await save('discovery-expanded');
          await navigateBusiness(tester, 2);
          await save('sources');
          if (profile == AppVisualProfile.optical &&
              stage.startsWith('material-')) {
            await tester.tap(find.byType(TextField).first);
            await tester.pump();
            await save('sources-search-focus');
            FocusManager.instance.primaryFocus?.unfocus();
            await tester.pump();
            await tester.tap(find.text('已启用').first);
            await tester.pump();
            await save('sources-filter-selected');
            await tester.tap(find.text('全部').first);
            await tester.pump();
          }
          final pointer = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await pointer.addPointer(location: const Offset(-10, -10));
          await pointer.moveTo(tester.getCenter(find.byType(Switch).first));
          await tester.pump(const Duration(milliseconds: 300));
          await save('sources-switch-hover');
          await pointer.removePointer();
          await tester.longPress(find.text('山海书库').first);
          await tester.pump(const Duration(milliseconds: 300));
          await save('sources-selection');
          await tester.tap(find.byTooltip('取消多选'));
          await tester.pump();
          await tester.tap(
            find
                .descendant(
                  of: find.byType(AppBar),
                  matching: find.byTooltip('更多操作'),
                )
                .last,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('导入书源'));
          await tester.pumpAndSettle();
          await save('sources-import');
          await tester.tap(find.text('取消').last);
          await tester.pumpAndSettle();
          await navigateBusiness(tester, 3);
          await save('subscriptions');
          await tester.tap(find.byTooltip('添加订阅源'));
          await tester.pumpAndSettle();
          await save('subscriptions-add');
          if (profile == AppVisualProfile.optical &&
              stage.startsWith('material-')) {
            await tester.tap(find.byType(TextField).last);
            await tester.pump();
            await save('subscriptions-add-focus');
          }
          await tester.tap(find.text('取消').last);
          await tester.pumpAndSettle();
          if (profile == AppVisualProfile.optical && stage != 'before') {
            tester.view.physicalSize = const Size(960, 1080);
            tester.platformDispatcher.textScaleFactorTestValue = 1.25;
            await tester.pump(const Duration(milliseconds: 300));
            for (final (index, label) in [
              (1, 'discovery'),
              (2, 'sources'),
              (3, 'subscriptions'),
            ]) {
              await navigateBusiness(tester, index);
              await save('$label-narrow125');
            }
            f.subscriptions.presentation('loading');
            await tester.pump(const Duration(milliseconds: 200));
            await save('subscriptions-loading');
            f.subscriptions.presentation('error');
            await tester.pump();
            await save('subscriptions-error');
            f.subscriptions.presentation('empty');
            await tester.pump();
            await save('subscriptions-empty');
            f.subscriptions.presentation('normal');
            await navigateBusiness(tester, 1);
            for (final state in ['loading', 'error', 'results']) {
              f.search.presentation(state);
              await tester.pump(const Duration(milliseconds: 300));
              await save('discovery-$state');
            }
            f.search.clearResults();
            await tester.pump();
            await navigateBusiness(tester, 2);
            f.sources.setSearchQuery('没有匹配的书源');
            await tester.pump();
            await save('sources-empty');
            f.sources.presentationLoading(true);
            await tester.pump(const Duration(milliseconds: 200));
            await save('sources-loading');
            f.sources.presentationLoading(false);
            f.sources.setSearchQuery('');
            tester.view.physicalSize = const Size(1920, 1200);
            tester.platformDispatcher.textScaleFactorTestValue = 1;
            await tester.pump();
            await navigateBusiness(tester, 1);
            f.search.presentation('results');
            await tester.pump();
            await save('discovery-results');
            f.search.clearResults();
            await navigateBusiness(tester, 2);
            await tester.tap(find.text('山海书库').first);
            await tester.pumpAndSettle();
            await save('sources-editor');
            if (stage.startsWith('material-')) {
              await tester.tap(find.byType(TextFormField).first);
              await tester.pump();
              await save('sources-editor-focus');
              FocusManager.instance.primaryFocus?.unfocus();
              await tester.pump();
              await tester.tap(find.byType(DropdownButtonFormField<int>).first);
              await tester.pumpAndSettle();
              await save('sources-editor-dropdown');
            }
          }
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          await tester.runAsync(f.dispose);
        }
      }
      await tester.runAsync(
        () => File(
          'build/optical-business/$stage/manifest.json',
        ).writeAsString(const JsonEncoder.withIndent('  ').convert(records)),
      );
      debugDisableShadows = true;
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
