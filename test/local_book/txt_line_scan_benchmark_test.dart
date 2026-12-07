import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

// Opt in: TXT_SCAN_BENCHMARK=1 flutter test --reporter expanded <this file>.
// No timing assertion: CI scheduling/GC can dominate small measurements.
// A volume avoids downstream chapter splitting, isolating line scan + decode.
void main() {
  for (final encoding in [TextEncodingType.utf8, TextEncodingType.utf16le]) {
    test(
      'long single line throughput at increasing byte sizes $encoding',
      () async {
        final dir = await Directory.systemTemp.createTemp('txt-lines-bench-');
        try {
          final title = '第一卷 基准\n';
          final header = encoding == TextEncodingType.utf8
              ? utf8.encode(title)
              : [
                  for (final c in title.codeUnits) ...[c & 255, c >> 8],
                ];
          for (final kib in [256, 512, 1024, 2048, 4096]) {
            final bytes = Uint8List(kib * 1024)
              ..setRange(0, header.length, header);
            for (
              var i = header.length;
              i < bytes.length;
              i += encoding == TextEncodingType.utf8 ? 1 : 2
            ) {
              bytes[i] = 0x78;
            }
            final file = await File(
              '${dir.path}/bench.txt',
            ).writeAsBytes(bytes);
            // Warm up separately; neither fixture generation nor writes are timed.
            await TxtParser.fullScanChapters(file.path, encoding: encoding);
            final samples = <int>[];
            for (var trial = 0; trial < 3; trial++) {
              final watch = Stopwatch()..start();
              final result = await TxtParser.fullScanChapters(
                file.path,
                encoding: encoding,
              );
              watch.stop();
              samples.add(watch.elapsedMicroseconds);
              expect(result, hasLength(1));
              expect(result.single.isVolume, isTrue);
              expect(result.single.endByte, bytes.length);
              stdout.writeln(
                'BENCH ${encoding.name} ${kib}KiB trial=$trial us=${samples.last}',
              );
            }
            samples.sort();
            stdout.writeln(
              'MEDIAN ${encoding.name} ${kib}KiB us=${samples[1]}',
            );
          }
        } finally {
          await dir.delete(recursive: true);
        }
      },
      skip: Platform.environment['TXT_SCAN_BENCHMARK'] != '1',
    );
  }
}
