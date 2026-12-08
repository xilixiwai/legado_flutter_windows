import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/data/dao/cache_dao.dart';
import 'package:legado_windows/data/database/app_database.dart';
import 'package:path/path.dart' as p;

import '../helpers/cache_sql_probe.dart';

void main() {
  test(
    'A3 legacy body scan versus chunked metadata on a background database',
    () async {
      final measurements = <Map<String, Object?>>[];
      final body = List.filled(1024, '01234567').join();
      for (final count in [1250, 2500]) {
        final directory = await Directory.systemTemp.createTemp(
          'legado_a3_bench_',
        );
        final probe = CacheSqlProbe();
        final database = AppDatabase.forTesting(
          NativeDatabase.createInBackground(
            File(p.join(directory.path, 'cache.db')),
          ).interceptWith(probe),
        );
        final dao = CacheDao(database);
        final keys = List.generate(count, (index) => 'content_$index');
        try {
          await dao.saveCaches({for (final key in keys) key: body});
          for (var round = -1; round < 3; round++) {
            // Alternate order after a full warmup of both paths.
            final paths = round.isOdd ? [true, false] : [false, true];
            for (final legacy in paths) {
              probe.reset();
              final stopwatch = Stopwatch()..start();
              final hits = <String>{};
              if (legacy) {
                // Exact original Provider / batch-skip procedure.
                for (final key in keys) {
                  final value = await dao.getCacheValue(key);
                  if (value != null && value.isNotEmpty) hits.add(key);
                }
              } else {
                hits.addAll((await dao.getValidCacheMetadata(keys)).keys);
              }
              // Include completion of legacy unawaited UPDATEs in the timing.
              await database.customSelect('SELECT 1 AS drain_barrier').get();
              stopwatch.stop();
              expect(hits.length, count);
              final blocks = (count / CacheDao.presenceBatchSize).ceil();
              expect(probe.selects, legacy ? count : blocks);
              expect(probe.updates, legacy ? count : blocks);
              expect(probe.deletes, 0);
              expect(probe.returnedColumns.contains('value'), legacy);
              final measurement = <String, Object?>{
                'chapters': count,
                'bodyBytes': utf8.encode(body).length,
                'path': legacy ? 'legacy' : 'metadata',
                'round': round,
                'elapsedUs': stopwatch.elapsedMicroseconds,
                'selects': probe.selects,
                'updates': probe.updates,
                'deletes': probe.deletes,
                'transactions': probe.transactions,
                'maxVariables': probe.maxVariables,
                'bodyReturned': probe.returnedColumns.contains('value'),
              };
              if (round >= 0) measurements.add(measurement);
              stdout.writeln('A3_SAMPLE ${jsonEncode(measurement)}');
            }
          }
        } finally {
          await database.close().timeout(const Duration(seconds: 5));
          // Delete only the freshly created, verified direct child of TEMP.
          if (!p.isWithin(
            Directory.systemTemp.absolute.path,
            directory.absolute.path,
          )) {
            throw StateError('benchmark directory escaped TEMP');
          }
          await directory.delete(recursive: true);
        }
      }
      final report = <String, Object?>{
        'database': 'NativeDatabase.createInBackground, isolated file',
        'warmupPairs': 1,
        'samplesPerPath': 3,
        'measurements': measurements,
      };
      final output = Platform.environment['A3_CACHE_BENCHMARK_OUTPUT'];
      if (output != null) {
        await File(
          output,
        ).writeAsString(const JsonEncoder.withIndent('  ').convert(report));
      }
      stdout.writeln('A3_BENCHMARK ${jsonEncode(report)}');
    },
    skip: Platform.environment['A3_CACHE_BENCHMARK'] != '1',
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
