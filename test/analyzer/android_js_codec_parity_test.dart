import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/analyze_rule.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';

void main() {
  late JsRuntime runtime;
  setUp(() => runtime = JsRuntime.acquire());
  tearDown(() => JsRuntime.release(runtime));

  dynamic evaluate(String expression) =>
      jsonDecode(runtime.evaluate('JSON.stringify($expression)').toString());

  // Expectations follow JsExtensions.kt / JsEncodeUtils.kt in the pinned
  // Android reference. These execute the JS API, not just Dart utility methods.
  test('binary base64 preserves bytes instead of transcoding as UTF-8', () {
    expect(evaluate('java.base64EncodeBytes([255,0,128,65])'), '/wCAQQ==');
    expect(evaluate('java.base64DecodeBytes("/wCAQQ==")'), [255, 0, 128, 65]);
  });

  test('Android byte/hex method names work with UTF-8 and signed bytes', () {
    expect(evaluate('java.base64DecodeToByteArray("5Lit5paH")'), [
      228,
      184,
      173,
      230,
      150,
      135,
    ]);
    expect(evaluate('java.hexEncodeToString("中文")'), 'e4b8ade69687');
    expect(evaluate('java.hexDecodeToString("e4b8ade69687")'), '中文');
    expect(evaluate('java.hexDecodeToByteArray("ff008041")'), [
      255,
      0,
      128,
      65,
    ]);
    expect(evaluate('java.bytesToStr([-28,-72,-83,-26,-106,-121])'), '中文');
  });

  test('string and byte codecs retain supplementary Unicode and charset', () {
    expect(evaluate('java.strToBytes("A😀中")'), utf8.encode('A😀中'));
    expect(
      evaluate('java.bytesToStr([65,240,159,152,128,228,184,173])'),
      'A😀中',
    );
    expect(evaluate('java.strToBytes("你好","GBK")'), [196, 227, 186, 195]);
    expect(evaluate('java.bytesToStr([196,227,186,195],"GBK")'), '你好');
    expect(evaluate('java.base64Decode("xOO6ww==","GBK")'), '你好');
  });

  test('encodeURI follows Java form encoding including charset', () {
    expect(evaluate('java.encodeURI("a b!~*\'中")'), 'a+b%21%7E*%27%E4%B8%AD');
    expect(evaluate('java.encodeURI("你好","GBK")'), '%C4%E3%BA%C3');
  });

  test('MD5 hashes UTF-8 bytes for non-ASCII source signing', () {
    expect(
      evaluate('java.md5Encode("中文")'),
      'a7bac2239fcdcb3a067903d8077c4a07',
    );
  });

  test('Base64 flags support URL-safe unpadded data and Android wrapping', () {
    expect(evaluate('java.base64EncodeBytes([255],11)'), '_w');
    expect(evaluate('java.base64DecodeBytes("_w")'), [255]);
    expect(evaluate('java.base64Encode("hello",0)'), 'aGVsbG8=\n');
    expect(evaluate('java.base64Encode("hello",4)'), 'aGVsbG8=\r\n');
    expect(evaluate('java.base64DecodeToByteArray(null)'), isNull);
  });

  test(
    'Android digest and HMac entry points use UTF-8 and real algorithms',
    () {
      expect(
        evaluate('java.digestHex("中文","SHA-256")'),
        sha256.convert(utf8.encode('中文')).toString(),
      );
      expect(
        evaluate('java.digestBase64Str("中文","SHA-1")'),
        base64Encode(sha1.convert(utf8.encode('中文')).bytes),
      );
      expect(
        evaluate('java.HMacHex("message","HmacSHA256","key")'),
        '6e9ef29b75fffc5b7abae527d58fdadb2fe42e7219011976917343065f58ed4a',
      );
      expect(
        evaluate('java.HMacBase64("message","HmacSHA256","key")'),
        base64Encode(
          Hmac(
            sha256,
            utf8.encode('key'),
          ).convert(utf8.encode('message')).bytes,
        ),
      );
    },
  );

  test('production rule JS can consume Android codec aliases', () {
    final rule = AnalyzeRule()..setContent('ignored');
    expect(
      rule.getString('@js:return java.hexDecodeToString("e4b8ade69687");'),
      '中文',
    );
  });
}
