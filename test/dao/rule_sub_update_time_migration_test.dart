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
    'v19 rule subscriptions gain last update time without data loss',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('rule_sub_migrate');
      final dbFile = File(p.join(tempDir.path, 'rule_subs.db'));

      try {
        final bootstrap = AppDatabase.forTesting(NativeDatabase(dbFile));
        try {
          await bootstrap.customSelect('SELECT 1').get();
          await bootstrap
              .into(bootstrap.ruleSubs)
              .insert(
                RuleSubsCompanion.insert(
                  sourceUrl: 'https://example.com/sources.json',
                  sourceName: const Value('起点中文网'),
                  enabled: const Value(false),
                ),
              );
        } finally {
          await bootstrap.close();
        }

        final raw = sqlite3.sqlite3.open(dbFile.path);
        try {
          raw.execute('ALTER TABLE rule_subs DROP COLUMN last_update_time');
          raw.execute('PRAGMA user_version = 19');
        } finally {
          raw.close();
        }

        final migrated = AppDatabase.forTesting(NativeDatabase(dbFile));
        try {
          final row = await migrated
              .customSelect(
                'SELECT source_name, enabled, last_update_time FROM rule_subs '
                'WHERE source_url = ?',
                variables: [
                  const Variable<String>('https://example.com/sources.json'),
                ],
              )
              .getSingle();
          final version = await migrated
              .customSelect('PRAGMA user_version')
              .getSingle();

          expect(migrated.schemaVersion, 20);
          expect(version.data['user_version'], 20);
          expect(row.data['source_name'], '起点中文网');
          expect(row.data['enabled'], 0);
          expect(row.data['last_update_time'], 0);
        } finally {
          await migrated.close();
        }
      } finally {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      }
    },
  );
}
