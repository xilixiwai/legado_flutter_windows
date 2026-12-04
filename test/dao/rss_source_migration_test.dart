import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:path/path.dart' as p;
// This project already uses sqlite3 for constructing historical migration fixtures.
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite3;

void main() {
  test(
    'v16 RSS sources migrate to jsLib without losing existing rows',
    () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'rss_source_migrate',
      );
      final dbFile = File(p.join(tempDir.path, 'rss.db'));

      try {
        final bootstrap = AppDatabase.forTesting(NativeDatabase(dbFile));
        await bootstrap.customSelect('SELECT 1').get();
        await bootstrap.close();

        final raw = sqlite3.sqlite3.open(dbFile.path);
        raw.execute('''
        INSERT INTO rss_sources (source_url, source_name, concurrent_rate)
        VALUES ('https://example.com/feed', '旧RSS源', '1000')
      ''');
        raw.execute('ALTER TABLE rss_sources DROP COLUMN js_lib');
        raw.execute('PRAGMA user_version = 16');
        raw.close();

        final migrated = AppDatabase.forTesting(NativeDatabase(dbFile));
        final row = await migrated
            .customSelect(
              'SELECT * FROM rss_sources WHERE source_url = ?',
              variables: [const Variable<String>('https://example.com/feed')],
            )
            .getSingle();
        final columns = await migrated
            .customSelect('PRAGMA table_info(rss_sources)')
            .get();
        final names = columns.map((column) => column.data['name']).toSet();

        expect(migrated.schemaVersion, 20);
        expect(names, contains('js_lib'));
        expect(row.data['source_name'], '旧RSS源');
        expect(row.data['concurrent_rate'], '1000');
        expect(row.data['js_lib'], isNull);

        await migrated.close();
      } finally {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      }
    },
  );

  test(
    'v18 RSS sources gain enabledCookieJar with the Android default',
    () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'rss_source_cookie_migrate',
      );
      final dbFile = File(p.join(tempDir.path, 'rss.db'));

      try {
        final bootstrap = AppDatabase.forTesting(NativeDatabase(dbFile));
        await bootstrap.customSelect('SELECT 1').get();
        await bootstrap.close();

        final raw = sqlite3.sqlite3.open(dbFile.path);
        raw.execute('''
        INSERT INTO rss_sources (source_url, source_name, js_lib)
        VALUES ('https://example.com/feed', '旧RSS源', NULL)
      ''');
        raw.execute('ALTER TABLE rss_sources DROP COLUMN enabled_cookie_jar');
        raw.execute('PRAGMA user_version = 18');
        raw.close();

        final migrated = AppDatabase.forTesting(NativeDatabase(dbFile));
        final row = await migrated
            .customSelect(
              'SELECT * FROM rss_sources WHERE source_url = ?',
              variables: [const Variable<String>('https://example.com/feed')],
            )
            .getSingle();
        final columns = await migrated
            .customSelect('PRAGMA table_info(rss_sources)')
            .get();
        final names = columns.map((column) => column.data['name']).toSet();

        expect(migrated.schemaVersion, 20);
        expect(names, contains('enabled_cookie_jar'));
        expect(row.data['source_name'], '旧RSS源');
        expect(row.data['js_lib'], isNull);
        expect(row.data['enabled_cookie_jar'], 1);

        await migrated.close();
      } finally {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      }
    },
  );
}
