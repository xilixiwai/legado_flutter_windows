import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/ui/reader/reader_background_image.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const asset = 'assets/themes/moon_hidden_sea/backgrounds/moon_lake.png';

  test('仅受控theme资源使用AssetImage，旧文件路径继续使用FileImage', () {
    expect(isBundledReaderBackground(asset), isTrue);
    for (final path in [
      null,
      '',
      'E:/壁纸/山海.png',
      'reader.png',
      'assets/design_references/moon.png',
      'assets/themes/../secret.png',
      r'assets/themes/..\secret.png',
    ]) {
      expect(isBundledReaderBackground(path), isFalse, reason: '$path');
    }
    expect(readerBackgroundImageProvider(asset), isA<AssetImage>());
    expect(readerBackgroundImageProvider('E:/壁纸/山海.png'), isA<FileImage>());
  });

  test('内置山海资源与旧文件均可读取并真实解码，缺文件安全回空', () async {
    final bytes = (await readReaderBackgroundBytes(asset))!;
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 256);
    try {
      final image = (await codec.getNextFrame()).image;
      expect(image.width, 256);
      expect(image.height, 144);
      image.dispose();
    } finally {
      codec.dispose();
    }
    final directory = await Directory.systemTemp.createTemp('reader_bg_test');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/reader.png');
    await file.writeAsBytes(bytes);
    expect(await readReaderBackgroundBytes(file.path), bytes);
    expect(
      await readReaderBackgroundBytes('${directory.path}/missing.png'),
      isNull,
    );
    await expectLater(
      readReaderBackgroundBytes('assets/themes/missing.png'),
      throwsFlutterError,
    );
  });
}
