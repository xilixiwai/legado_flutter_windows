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
    'v17 subscription sources gain jsLib and rate columns without data loss',
    () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'subscription_migrate',
      );
      final dbFile = File(p.join(tempDir.path, 'subscriptions.db'));

      try {
        final bootstrap = AppDatabase.forTesting(NativeDatabase(dbFile));
        try {
          await bootstrap.customSelect('SELECT 1').get();
        } finally {
          await bootstrap.close();
        }

        final raw = sqlite3.sqlite3.open(dbFile.path);
        try {
          raw.execute('''
        INSERT INTO subscription_sources (source_url, source_name, enabled)
        VALUES ('https://example.com/rss', '旧规则订阅', 1)
      ''');
          raw.execute('ALTER TABLE subscription_sources DROP COLUMN js_lib');
          raw.execute(
            'ALTER TABLE subscription_sources DROP COLUMN concurrent_rate',
          );
          raw.execute('PRAGMA user_version = 17');
        } finally {
          raw.close();
        }

        final migrated = AppDatabase.forTesting(NativeDatabase(dbFile));
        try {
          final row = await migrated
              .customSelect(
                'SELECT * FROM subscription_sources WHERE source_url = ?',
                variables: [const Variable<String>('https://example.com/rss')],
              )
              .getSingle();
          final columns = await migrated
              .customSelect('PRAGMA table_info(subscription_sources)')
              .get();
          final names = columns.map((column) => column.data['name']).toSet();

          expect(migrated.schemaVersion, 20);
          final version = await migrated
              .customSelect('PRAGMA user_version')
              .getSingle();
          expect(version.data['user_version'], migrated.schemaVersion);
          expect(names, containsAll(['js_lib', 'concurrent_rate']));
          expect(row.data['source_name'], '旧规则订阅');
          expect(row.data['js_lib'], isNull);
          expect(row.data['concurrent_rate'], isNull);
        } finally {
          await migrated.close();
        }
      } finally {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      }
    },
  );
}
