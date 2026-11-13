// Development-only native entrypoint. Seeds synthetic business data in an
// isolated directory, then reuses the previous sandbox's production main.
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:legado_windows/data/dao/book_source_dao.dart';
import 'package:legado_windows/data/dao/subscription_source_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';

import '../liquid_integration/native_main.dart' as integration;

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final root = Directory.current.absolute.path;
  if (!File('$root/.liquid-integration-sandbox').existsSync()) {
    throw StateError('Use tool/optical_business/run_development.ps1.');
  }
  Directory('$root/data').createSync(recursive: true);
  final db = AppDatabase.forTesting(
    NativeDatabase(File('$root/data/legado.db')),
  );
  try {
    final sources = BookSourceDao(db);
    if ((await sources.getAllBookSources()).isEmpty) {
      for (var i = 0; i < 60; i++) {
        await sources.insertBookSource(
          BookSourcesCompanion.insert(
            bookSourceUrl: 'https://fixture.invalid/source/$i',
            bookSourceName: i == 0 ? '山海书库' : '阅读书源 ${i + 1}',
            bookSourceGroup: Value(i.isEven ? '文学 · 人文' : '科学 · 随笔'),
            enabled: Value(i % 3 != 1),
            customOrder: Value(i),
            exploreUrl: Value(
              jsonEncode([
                {'title': '精选分类', 'url': ''},
                {'title': '热门推荐', 'url': '/popular'},
              ]),
            ),
          ),
        );
      }
    }
    final subscriptions = SubscriptionSourceDao(db);
    if ((await subscriptions.getAllSources()).isEmpty) {
      for (var i = 0; i < 24; i++) {
        await subscriptions.insertSource(
          SubscriptionSourcesCompanion.insert(
            sourceUrl: 'https://fixture.invalid/sub/$i',
            sourceName: Value(i == 0 ? '每日阅读 · 文学与生活' : '专题订阅 ${i + 1}'),
            enabled: Value(i % 3 != 1),
            customOrder: Value(i),
            lastUpdateTime: const Value(1700000000000),
          ),
        );
      }
    }
  } finally {
    await db.close();
  }
  await integration.main(args);
}
