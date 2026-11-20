import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';
import 'package:legado_windows/analyzer/js_symmetric_bridge.dart';

List<int> unhex(String value) => [
  for (var i = 0; i < value.length; i += 2)
    int.parse(value.substring(i, i + 2), radix: 16),
];

Map<String, dynamic> response(Map<String, dynamic> args) =>
    jsonDecode(JsSymmetricBridge.handle(jsonEncode(args)))
        as Map<String, dynamic>;

dynamic aes(
  String op,
  dynamic data, {
  dynamic key = '0123456789abcdef',
  dynamic iv = '',
  String transformation = 'AES/ECB/PKCS5Padding',
  String? charset,
}) => response({
  'op': op,
  'data': data,
  'key': key,
  'iv': iv,
  'transformation': transformation,
  'charset': charset,
})['value'];

void main() {
  test('Android AES encryptBase64 returns real ciphertext', () {
    final runtime = JsRuntime.acquire();
    try {
      expect(
        runtime.evaluate(
          'java.aesEncodeToBase64String("hello", "0123456789abcdef", '
          '"AES/ECB/PKCS5Padding", "")',
        ),
        'Z0x+8454yr2c7JwSWCOmOQ==',
      );
    } finally {
      JsRuntime.release(runtime);
    }
  });

  test('Android symmetric factory is available to source JS', () {
    final runtime = JsRuntime.acquire();
    try {
      expect(
        jsonDecode(
          runtime
              .evaluate('JSON.stringify(typeof java.createSymmetricCrypto)')
              .toString(),
        ),
        'function',
      );
    } finally {
      JsRuntime.release(runtime);
    }
  });

  // NIST SP 800-38A, F.1/F.2: fixed known answers, not self-consistency only.
  test('AES ECB NoPadding matches NIST 128, 192 and 256-bit vectors', () {
    const vectors = [
      ['2b7e151628aed2a6abf7158809cf4f3c', '3ad77bb40d7a3660a89ecaf32466ef97'],
      [
        '8e73b0f7da0e6452c810f32b809079e562f8ead2522c6b7b',
        'bd334f1d6e45f25ff712a214571fa5cc',
      ],
      [
        '603deb1015ca71be2b73aef0857d77811f352c073b6108d72d9810a30914dff4',
        'f3eed1bdb5d2a03c064b5a7e3db181f8',
      ],
    ];
    final plaintext = unhex('6bc1bee22e409f96e93d7e117393172a');
    for (final vector in vectors) {
      expect(
        aes(
          'encryptHex',
          plaintext,
          key: unhex(vector[0]),
          transformation: 'AES/ECB/NoPadding',
        ),
        vector[1],
      );
      expect(
        aes(
          'decrypt',
          vector[1],
          key: unhex(vector[0]),
          transformation: 'AES/ECB/NoPadding',
        ),
        plaintext,
      );
    }
  });

  test('AES CBC NoPadding matches NIST including binary decryption', () {
    final key = unhex('2b7e151628aed2a6abf7158809cf4f3c');
    final iv = unhex('000102030405060708090a0b0c0d0e0f');
    final plaintext = unhex('6bc1bee22e409f96e93d7e117393172a');
    const ciphertext = '7649abac8119b246cee98e9b12e9197d';
    expect(
      aes(
        'encryptHex',
        plaintext,
        key: key,
        iv: iv,
        transformation: 'AES/CBC/NoPadding',
      ),
      ciphertext,
    );
    expect(
      aes(
        'decrypt',
        unhex(ciphertext),
        key: key,
        iv: iv,
        transformation: 'AES/CBC/NoPadding',
      ),
      plaintext,
    );
  });

  test('PKCS5 and PKCS7 aliases match fixed independently computed value', () {
    for (final padding in ['PKCS5Padding', 'PKCS7Padding']) {
      expect(
        aes('encryptBase64', 'hello', transformation: 'AES/ECB/$padding'),
        'Z0x+8454yr2c7JwSWCOmOQ==',
      );
      expect(
        aes(
          'decryptStr',
          'Z0x+8454yr2c7JwSWCOmOQ==',
          transformation: 'AES/ECB/$padding',
        ),
        'hello',
      );
    }
    expect(
      aes('encryptBase64', 'hello', transformation: 'AES'),
      'Z0x+8454yr2c7JwSWCOmOQ==',
    );
  });

  test('UTF-8 text and signed binary bytes roundtrip CBC without loss', () {
    const transformation = 'AES/CBC/PKCS5Padding';
    const iv = 'fedcba9876543210';
    const text = '中文😀\u0000end';
    final encrypted = aes(
      'encryptBase64',
      text,
      iv: iv,
      transformation: transformation,
    );
    expect(
      aes('decryptStr', encrypted, iv: iv, transformation: transformation),
      text,
    );
    final binary = [-1, 0, -128, 65, 1];
    final ciphertext = aes(
      'encrypt',
      binary,
      iv: iv,
      transformation: transformation,
    );
    expect(aes('decrypt', ciphertext, iv: iv, transformation: transformation), [
      255,
      0,
      128,
      65,
      1,
    ]);
  });

  test(
    'unsupported transformations and malformed AES inputs fail explicitly',
    () {
      for (final override in [
        {'transformation': 'DES/CBC/PKCS5Padding'},
        {'transformation': 'AES/GCM/NoPadding'},
        {'transformation': 'AES/ECB/ZeroPadding'},
        {'key': null},
        {'key': 'short'},
        {'transformation': 'AES/CBC/PKCS5Padding', 'iv': ''},
        {
          'op': 'encrypt',
          'data': 'not-a-block',
          'transformation': 'AES/ECB/NoPadding',
        },
        {'op': 'decrypt', 'data': 'bad!'},
      ]) {
        final result = response({
          'op': 'encrypt',
          'data': 'hello',
          'key': '0123456789abcdef',
          'transformation': 'AES/ECB/PKCS5Padding',
          'iv': '',
          ...override,
        });
        expect(result['error'], isA<String>(), reason: '$override');
        expect(result.containsKey('value'), isFalse);
      }
    },
  );

  dynamic evaluate(String expression) {
    final runtime = JsRuntime.acquire();
    try {
      return jsonDecode(
        runtime
            .evaluateWithContext(
              'JSON.stringify($expression)',
              messageHandlers: {'symmetric': JsSymmetricBridge.handle},
              prelude: JsSymmetricBridge.script,
            )
            .toString(),
      );
    } finally {
      JsRuntime.release(runtime);
    }
  }

  test('JS factory accepts typed bytes and UTF-8 data synchronously', () {
    expect(
      evaluate(
        'java.createSymmetricCrypto("AES/ECB/NoPadding", '
        'new Uint8Array([43,126,21,22,40,174,210,166,171,247,21,136,9,207,79,60]))'
        '.encryptHex(new Uint8Array([107,193,190,226,46,64,159,150,233,61,126,17,115,147,23,42]))',
      ),
      '3ad77bb40d7a3660a89ecaf32466ef97',
    );
    expect(
      evaluate(
        '(function(){ var c=java.createSymmetricCrypto("AES/CBC/PKCS7Padding",'
        '"0123456789abcdef","fedcba9876543210");return c.decryptStr(c.encryptBase64("中文😀"));})()',
      ),
      '中文😀',
    );
  });

  test(
    'legacy AES methods preserve pinned Android implementation semantics',
    () {
      const tail = ',"0123456789abcdef","AES/ECB/PKCS5Padding","")';
      const ciphertext = 'Z0x+8454yr2c7JwSWCOmOQ==';
      expect(evaluate('java.aesEncodeToBase64String("hello"$tail'), ciphertext);
      expect(
        evaluate('java.aesEncodeToBase64ByteArray("hello"$tail'),
        utf8.encode(ciphertext),
      );
      expect(
        evaluate('java.aesDecodeToByteArray("$ciphertext"$tail'),
        utf8.encode('hello'),
      );
      expect(
        evaluate('java.aesBase64DecodeToByteArray("$ciphertext"$tail'),
        utf8.encode('hello'),
      );
      expect(evaluate('java.aesDecodeToString("$ciphertext"$tail'), 'hello');
      expect(
        evaluate('java.aesBase64DecodeToString("$ciphertext"$tail'),
        'hello',
      );
      // Android's historical misnomer decrypts; do not silently "correct" it.
      expect(evaluate('java.aesEncodeToString("$ciphertext"$tail'), 'hello');
    },
  );

  test('legacy argument helpers retain asymmetric Android Base64 handling', () {
    expect(
      evaluate(
        'java.aesDecodeArgsBase64Str("Z0x+8454yr2c7JwSWCOmOQ==",'
        '"MDEyMzQ1Njc4OWFiY2RlZg==","ECB","PKCS5Padding","")',
      ),
      'hello',
    );
    const literalKey = 'MDEyMzQ1Njc4OWFi';
    expect(
      evaluate(
        'java.aesEncodeArgsBase64Str("hello","$literalKey",'
        '"ECB","PKCS5Padding","")',
      ),
      aes('encryptBase64', 'hello', key: literalKey),
    );
  });

  test(
    'JS surfaces unsupported AES as thrown errors instead of empty success',
    () {
      expect(
        evaluate(
          '(function(){try { java.createSymmetricCrypto("DES", "0123456789abcdef");'
          'return "wrong"; } catch(e) { return String(e); }})()',
        ),
        contains('Unsupported'),
      );
    },
  );
}
