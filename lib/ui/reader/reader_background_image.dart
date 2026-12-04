import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

/// Bundled theme pictures and user files share the existing reader path setting.
bool isBundledReaderBackground(String? path) =>
    path != null &&
    path.startsWith('assets/themes/') &&
    !path.split('/').contains('..') &&
    !path.contains('\\');

ImageProvider<Object> readerBackgroundImageProvider(String path) =>
    isBundledReaderBackground(path) ? AssetImage(path) : FileImage(File(path));

Future<Uint8List?> readReaderBackgroundBytes(String path) async {
  if (isBundledReaderBackground(path)) {
    final data = await rootBundle.load(path);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }
  final file = File(path);
  return await file.exists() ? file.readAsBytes() : null;
}
