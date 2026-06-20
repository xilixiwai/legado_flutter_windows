import 'dart:io';
import 'dart:math';
import 'dart:convert';
import 'package:charset/charset.dart';
import 'package:legado_windows/model/local_book/txt_parser.dart';

void main() async {
  final file = File('test/fixtures/sample_chapters.txt');
  final fileSize = await file.length();
  print('File size: $fileSize bytes');

  final raf = await file.open(mode: FileMode.read);
  final sampleSize = min(4096, fileSize);
  final sampleBytes = await raf.read(sampleSize);
  print('Sample bytes: ${sampleBytes.length}');
  print('First 10 bytes: ${sampleBytes.take(10).toList()}');

  final encoding = TxtParser.detectEncoding(sampleBytes);
  print('Detected encoding: $encoding');

  final decoded = encoding.decode(sampleBytes);
  final lines = decoded.split('\n');
  print('Lines in sample: ${lines.length}');
  for (var i = 0; i < min(15, lines.length); i++) {
    final trimmed = lines[i].replaceAll('\r', '').trim();
    print('  Line $i: "$trimmed"');
  }

  // Try fullScanChapters
  print('\n--- fullScanChapters ---');
  final chapters = await TxtParser.fullScanChapters(file.path);
  print('Chapters found: ${chapters.length}');
  for (final ch in chapters) {
    print('  ${ch.title} (${ch.startByte}-${ch.endByte})');
  }

  await raf.close();
}
