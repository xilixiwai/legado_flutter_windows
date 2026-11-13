// Real production MainPage + BookshelfPage + Providers + isolated in-memory DAO.
// Covers are the original study fixtures, seeded into Flutter's image cache.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/book_dao.dart';
import 'package:legado_windows/data/database/app_database.dart' hide Book;
import 'package:legado_windows/data/entities/book.dart';
import 'package:legado_windows/main.dart';
import 'package:legado_windows/ui/bookshelf/liquid_study_book_card.dart';
import 'package:legado_windows/model/temp_progress_manager.dart';
import 'package:legado_windows/providers/privacy_mode_provider.dart';
import 'package:legado_windows/providers/read_config_provider.dart';
import 'package:legado_windows/ui/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const stage = String.fromEnvironment(
    'INTEGRATION_STAGE',
    defaultValue: 'after',
  );
  const root = 'build/liquid-integration';
  testWidgets('production shelves, same real covers, geometry, fonts and DPI', (
    tester,
  ) async {
    debugDisableShadows = false;
    addTearDown(() {
      debugDisableShadows = true;
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      ReadConfigProvider.clearAppearancePreload();
    });
    final manifest = (await tester.runAsync(() async {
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
          jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
      for (final entry in fonts) {
        final loader = FontLoader(entry['family']);
        for (final font in entry['fonts']) {
          loader.addFont(rootBundle.load(font['asset']));
        }
        await loader.load();
      }
      await Directory('$root/$stage').create(recursive: true);
      return jsonDecode(
            await File(
              'tool/liquid_study/fixtures/manifest.json',
            ).readAsString(),
          )
          as Map<String, dynamic>;
    }))!;
    final records = <Map<String, dynamic>>[];
    for (final profile in AppVisualProfile.values) {
      for (final dark in [false, true]) {
        tester.view.devicePixelRatio = 2;
        tester.view.physicalSize = const Size(2560, 1600);
        tester.platformDispatcher.textScaleFactorTestValue = 1;
        SharedPreferences.setMockInitialValues({
          'app_visual_profile': profile.name,
          'app_dark_mode': dark,
          'bookshelf_grid_columns': 6,
          'bookshelf_sort_mode': 0,
        });
        ReadConfigProvider.clearAppearancePreload();
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final rows = manifest['books'] as List;
        await tester.runAsync(() async {
          for (var i = 0; i < rows.length; i++) {
            final row = rows[i];
            final bytes = await File(
              'tool/liquid_study/fixtures/${row['cover']}',
            ).readAsBytes();
            expect(sha256.convert(bytes).toString(), row['coverSha256']);
            final url = 'https://integration.invalid/cover-$i';
            PaintingBinding.instance.imageCache.putIfAbsent(
              CachedNetworkImageProvider(url),
              () => MultiFrameImageStreamCompleter(
                codec: ui.instantiateImageCodec(bytes),
                scale: 1,
              ),
            );
            await BookDao(db).insertOrUpdateEntity(
              Book(
                bookUrl: row['isOnline']
                    ? 'https://integration.invalid/book-$i'
                    : 'local://integration-$i',
                origin: row['isOnline']
                    ? 'https://integration.invalid'
                    : 'loc_book',
                name: row['title'],
                author: row['author'],
                coverUrl: url,
                latestChapterTitle: row['status'],
                totalChapterNum: row['totalChapters'],
                type: row['type'],
                order: i,
              ),
            );
          }
        });
        final privacy = PrivacyModeProvider(
          preferences: await SharedPreferences.getInstance(),
          pbkdf2Iterations: 1,
        );
        await tester.runAsync(privacy.initialize);
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: ChangeNotifierProvider.value(
              value: privacy,
              child: AppDataScope(
                database: db,
                tempProgress: TempProgressManager.forTesting(
                  '$root/temp-progress.json',
                ),
              ),
            ),
          ),
        );
        for (var i = 0; i < 8; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(tester.takeException(), isNull);
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final name = '${profile.name}-${dark ? 'dark' : 'light'}';
        Future<void> save(String name) async {
          await tester.runAsync(() async {
            final dpr = tester.view.devicePixelRatio;
            final picture = await boundary.toImage(pixelRatio: dpr);
            final bytes = (await picture.toByteData(
              format: ui.ImageByteFormat.png,
            ))!.buffer.asUint8List();
            await File('$root/$stage/$name.png').writeAsBytes(bytes);
            records.add({
              'name': name,
              'logical': [boundary.size.width, boundary.size.height],
              'dpr': dpr,
              'textScale': tester.platformDispatcher.textScaleFactor,
              'sha256': sha256.convert(bytes).toString(),
            });
            picture.dispose();
          });
        }

        await save(name);
        if (profile.name == 'optical') {
          final pointer = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await pointer.addPointer(location: const Offset(-10, -10));
          await pointer.moveTo(
            tester.getCenter(find.byType(LiquidStudyBookCard).first),
          );
          await tester.pump(const Duration(milliseconds: 300));
          await save('$name-hover');
          await pointer.removePointer();
          await tester.tap(find.byKey(const ValueKey('study-multiselect')));
          await tester.pump();
          await tester.tap(find.byType(LiquidStudyBookCard).first);
          await tester.pump(const Duration(milliseconds: 300));
          await save('$name-selection');
          await tester.tap(find.text('完成'));
          await tester.pump(const Duration(milliseconds: 300));
          tester.view.devicePixelRatio = 1.5;
          tester.view.physicalSize = const Size(960, 1080);
          tester.platformDispatcher.textScaleFactorTestValue = 1.25;
          await tester.pump(const Duration(milliseconds: 300));
          await save('$name-narrow-dpi150-text125');
          await tester.drag(
            find.byKey(const ValueKey('shelf-grid')),
            const Offset(0, -1000),
          );
          await tester.pumpAndSettle();
          await save('$name-narrow-dpi150-text125-scrolled');
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        privacy.dispose();
        await tester.runAsync(db.close);
        PaintingBinding.instance.imageCache.clear();
      }
    }
    await tester.runAsync(
      () => File(
        '$root/$stage/manifest.json',
      ).writeAsString(const JsonEncoder.withIndent('  ').convert(records)),
    );
    debugDisableShadows = true;
  });
}
