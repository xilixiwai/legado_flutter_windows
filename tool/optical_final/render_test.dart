// This test entry point lives in tool/ to keep screenshot output opt-in.
// ignore_for_file: invalid_use_of_visible_for_testing_member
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
import 'package:legado_windows/ui/theme/optical_business.dart';
import 'package:legado_windows/ui/book_info/book_info_page.dart';
import 'package:legado_windows/ui/book_info/chapter_list_page.dart';
import 'package:legado_windows/ui/search/search_result_page.dart';
import 'package:legado_windows/ui/reader/read_page.dart';
import 'package:legado_windows/ui/reader/reader_drawer.dart';
import 'package:legado_windows/ui/source/book_source_edit_page.dart';
import 'fixture.dart';

Future<void> settleFinal(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(const Duration(milliseconds: 150));
  }
}

void main() {
  const stage = String.fromEnvironment('FINAL_STAGE', defaultValue: 'after');
  const captures = String.fromEnvironment('FINAL_CAPTURE');
  testWidgets(
    'real detail search directory settings and source URL rendering',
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
        for (final entry
            in jsonDecode(await rootBundle.loadString('FontManifest.json'))
                as List) {
          final loader = FontLoader(entry['family']);
          for (final font in entry['fonts']) {
            loader.addFont(rootBundle.load(font['asset']));
          }
          await loader.load();
        }
        await Directory('build/optical-final/$stage').create(recursive: true);
      });
      final records = <Map<String, dynamic>>[];
      if (captures.isNotEmpty) {
        final previous = await tester.runAsync(
          () => File('build/optical-final/$stage/manifest.json').readAsString(),
        );
        records.addAll(
          (jsonDecode(previous!) as List).map(
            (r) => Map<String, dynamic>.from(r),
          ),
        );
      }
      for (final profile in AppVisualProfile.values) {
        for (final dark in [false, true]) {
          tester.view.devicePixelRatio = 1.5;
          tester.view.physicalSize = const Size(1920, 1200);
          tester.platformDispatcher.textScaleFactorTestValue = 1;
          final f = FinalFixture();
          await tester.runAsync(() => f.initialize(profile, dark));
          final base = '${profile.name}-${dark ? 'dark' : 'light'}';
          var key = GlobalKey();
          Future<void> mount(Widget home) async {
            await tester.pumpWidget(const SizedBox());
            await tester.pump();
            key = GlobalKey();
            await tester.pumpWidget(
              RepaintBoundary(key: key, child: f.page(home)),
            );
            await settleFinal(tester);
          }

          Future<void> save(String name, {Finder? field}) async {
            if (captures.isNotEmpty && !captures.split(',').contains(name)) {
              return;
            }
            await tester.pump();
            expect(tester.takeException(), isNull, reason: '$base-$name');
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final record = <String, dynamic>{
              'name': '$base-$name',
              'logical': [boundary.size.width, boundary.size.height],
              'dpr': tester.view.devicePixelRatio,
              'textScale': tester.platformDispatcher.textScaleFactor,
            };
            if (field != null) {
              final d = tester
                  .widget<InputDecorator>(
                    find
                        .descendant(
                          of: field,
                          matching: find.byType(InputDecorator),
                        )
                        .first,
                  )
                  .decoration;
              final rect = tester.getRect(field);
              record.addAll({
                'fieldRect': [rect.left, rect.top, rect.width, rect.height],
                'fill': d.fillColor?.toARGB32().toRadixString(16),
                'businessScope': OpticalBusiness.active(tester.element(field)),
              });
            }
            await tester.runAsync(() async {
              final image = await boundary.toImage(pixelRatio: 1.5);
              final bytes = (await image.toByteData(
                format: ui.ImageByteFormat.png,
              ))!.buffer.asUint8List();
              await File(
                'build/optical-final/$stage/$base-$name.png',
              ).writeAsBytes(bytes);
              record['sha256'] = sha256.convert(bytes).toString();
              image.dispose();
            });
            records.removeWhere((r) => r['name'] == record['name']);
            records.add(record);
          }

          final optical = profile == AppVisualProfile.optical;
          for (final narrow in optical ? [false, true] : [false]) {
            tester.view.physicalSize = narrow
                ? const Size(960, 1080)
                : const Size(1920, 1200);
            tester.platformDispatcher.textScaleFactorTestValue = narrow
                ? 1.25
                : 1;
            final suffix = narrow ? '-narrow125' : '';
            await mount(const BookInfoPage());
            await save('detail$suffix');
            if (optical && !narrow) {
              await tester.drag(
                find.byType(CustomScrollView),
                const Offset(0, -360),
              );
              await settleFinal(tester);
              await save('detail-scrolled');
            }
            f.search.presentation('results');
            await mount(
              Scaffold(
                body: SearchResultPage(
                  results: f.search.searchResults,
                  hasMore: false,
                ),
              ),
            );
            await save('results$suffix');
            await tester.tap(find.byTooltip('切换为网格视图'));
            await tester.pumpAndSettle();
            await save('results-grid$suffix');
            await mount(
              const ChapterListPage(book: finalBook, currentChapterIndex: 3),
            );
            await save('directory$suffix');
            if (optical) {
              await tester.tap(find.byTooltip('正序'));
              await tester.pumpAndSettle();
              await save('directory-reversed$suffix');
              f.chapters.toggleOrder();
            }
            await mount(
              Scaffold(
                body: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: narrow ? 340 : 420,
                    child: ReaderDrawer(
                      chapters: finalChapters,
                      currentChapterIndex: 3,
                      bookmarks: const [],
                      onClose: () {},
                      onChapterTap: (_) {},
                      onBookmarkTap: (_) {},
                      onBookmarkDelete: (_) {},
                    ),
                  ),
                ),
              ),
            );
            await save('reader-directory$suffix');
            if (optical) {
              await tester.tap(find.text('搜索'));
              await tester.pumpAndSettle();
              await tester.tap(find.byType(TextField));
              await tester.pump();
              await save('reader-directory-search$suffix');
            }
            await mount(
              Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: ElevatedButton(
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          useSafeArea: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => readerSettingsPanelForTest(
                            config: f.config.globalConfig,
                            onPreview: (_) {},
                          ),
                        );
                      },
                      child: const Text('打开阅读设置'),
                    ),
                  ),
                ),
              ),
            );
            await tester.tap(find.text('打开阅读设置'));
            await tester.pumpAndSettle();
            await save('settings-theme$suffix');
            await tester.tap(find.text('排版'));
            await tester.pumpAndSettle();
            await save('settings-typography$suffix');
            if (optical && !narrow) {
              await tester.tap(
                find.byKey(const ValueKey('paragraph-source-行距')),
              );
              await tester.pumpAndSettle();
              await save('settings-dropdown');
              await tester.tap(find.text('使用原书段落样式').last);
              await tester.pumpAndSettle();
            }
            await tester.tap(find.text('更多'));
            await tester.pumpAndSettle();
            await save('settings-behavior$suffix');
          }
          if (optical) {
            tester.view.physicalSize = const Size(1920, 1200);
            tester.platformDispatcher.textScaleFactorTestValue = 1;
            await tester.runAsync(f.sources.loadSources);
            final source = f.sources.sources.first;
            await mount(
              OpticalBusinessPage(
                backdrop: true,
                child: BookSourceEditPage(source: source),
              ),
            );
            final url = find.byType(TextFormField).first;
            await save('source-url', field: url);
            final mouse = await tester.createGesture(
              kind: PointerDeviceKind.mouse,
            );
            await mouse.addPointer(location: const Offset(-10, -10));
            await mouse.moveTo(tester.getCenter(url));
            await tester.pump(const Duration(milliseconds: 300));
            await save('source-url-hover', field: url);
            await mouse.removePointer();
            await tester.tap(url);
            await tester.pump(const Duration(milliseconds: 300));
            await save('source-url-focus', field: url);
            await tester.enterText(url, 'https://fixture.invalid/verified-url');
            await tester.pump();
            await save('source-url-input', field: url);
            FocusManager.instance.primaryFocus?.unfocus();
            await tester.pump();
            final type = find.byType(DropdownButtonFormField<int>);
            await tester.ensureVisible(type);
            await tester.tap(type);
            await tester.pumpAndSettle();
            await save('source-type-open');
            await tester.tap(find.text('图片').last);
            await tester.pumpAndSettle();
            await save('source-type-selected');
            f.detail.mode = 'error';
            await mount(const BookInfoPage());
            await save('detail-error');
            f.detail.mode = 'loading';
            await mount(const BookInfoPage());
            await save('detail-loading');
            f.detail.mode = 'normal';
            for (final state in ['empty', 'error', 'loading']) {
              f.chapters.mode = state;
              await mount(const ChapterListPage(book: finalBook));
              await save('directory-$state');
            }
            await mount(
              const Scaffold(
                body: SearchResultPage(results: [], errorMessage: '隔离请求失败'),
              ),
            );
            await save('results-error');
          }
          await tester.pumpWidget(const SizedBox());
          await tester.pump();
          await tester.runAsync(f.dispose);
        }
      }
      await tester.runAsync(
        () => File(
          'build/optical-final/$stage/manifest.json',
        ).writeAsString(jsonEncode(records)),
      );
      debugDisableShadows = true;
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );
}
