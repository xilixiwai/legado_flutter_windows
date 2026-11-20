import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart';
import 'package:encrypt/encrypt.dart' as crypto;

/// The AES subset of Android JsEncodeUtils/SymmetricCryptoAndroid. Unsupported
/// transformations fail explicitly instead of returning successful empty data.
abstract final class JsSymmetricBridge {
  static const channel = 'LegadoSourceSymmetric';

  static String handle(dynamic message) {
    try {
      final args = message is Map
          ? message
          : jsonDecode(message.toString()) as Map;
      final parts = (args['transformation']?.toString() ?? '')
          .toUpperCase()
          .split('/');
      if (parts.length == 1 && parts.single == 'AES') {
        parts.addAll(['ECB', 'PKCS5PADDING']);
      }
      if (parts.length != 3 ||
          parts[0] != 'AES' ||
          !['CBC', 'ECB'].contains(parts[1]) ||
          !['PKCS5PADDING', 'PKCS7PADDING', 'NOPADDING'].contains(parts[2])) {
        throw UnsupportedError(
          'Unsupported symmetric transformation: ${args['transformation']}',
        );
      }
      final key = _bytes(args['key']);
      if (![16, 24, 32].contains(key.length)) {
        throw const FormatException('AES key must contain 16, 24, or 32 bytes');
      }
      final ivBytes = args['iv'] == null ? <int>[] : _bytes(args['iv']);
      final isCbc = parts[1] == 'CBC';
      if (isCbc ? ivBytes.length != 16 : ivBytes.isNotEmpty) {
        throw FormatException(
          isCbc
              ? 'AES/CBC requires a 16-byte IV'
              : 'AES/ECB does not use an IV',
        );
      }
      final op = args['op']?.toString() ?? '';
      if (op == 'validate') return jsonEncode({'value': true});
      if (![
        'encrypt',
        'encryptHex',
        'encryptBase64',
        'decrypt',
        'decryptStr',
      ].contains(op)) {
        throw UnsupportedError('Unsupported symmetric operation: $op');
      }
      final charset = args['charset']?.toString();
      final encoding = charset == null || charset.isEmpty
          ? const Utf8Codec(allowMalformed: true)
          : Charset.getByName(charset) ??
                (throw UnsupportedError(
                  'Unsupported source charset: $charset',
                ));
      final data = args['data'];
      final decrypting = op.startsWith('decrypt');
      final input = decrypting && data is String
          ? _ciphertext(data)
          : data is String
          ? encoding.encode(data)
          : _bytes(data);
      final noPadding = parts[2] == 'NOPADDING';
      if ((decrypting || noPadding) && input.length % 16 != 0) {
        throw const FormatException(
          'AES data must contain complete 16-byte blocks',
        );
      }
      final cipher = crypto.Encrypter(
        crypto.AES(
          crypto.Key(Uint8List.fromList(key)),
          mode: isCbc ? crypto.AESMode.cbc : crypto.AESMode.ecb,
          padding: noPadding ? null : 'PKCS7',
        ),
      );
      final iv = isCbc ? crypto.IV(Uint8List.fromList(ivBytes)) : null;
      final output = decrypting
          ? cipher.decryptBytes(
              crypto.Encrypted(Uint8List.fromList(input)),
              iv: iv,
            )
          : cipher.encryptBytes(input, iv: iv).bytes;
      final Object value = switch (op) {
        'decryptStr' => encoding.decode(output),
        'encryptHex' =>
          output.map((n) => n.toRadixString(16).padLeft(2, '0')).join(),
        'encryptBase64' => base64Encode(output),
        _ => output,
      };
      return jsonEncode({'value': value});
    } catch (error) {
      return jsonEncode({'error': error.toString()});
    }
  }

  static List<int> _bytes(dynamic value) {
    if (value is String) return utf8.encode(value);
    if (value is! List || value.any((n) => n is! num || n != n.toInt())) {
      throw const FormatException('Expected a string or byte array');
    }
    return value.map((n) => (n as num).toInt() & 255).toList();
  }

  static List<int> _ciphertext(String value) {
    // Android detects hex before Base64, including all-hex Base64 strings.
    if (RegExp(r'^[a-fA-F0-9]*$').hasMatch(value)) {
      if (value.length.isOdd) {
        throw const FormatException('Invalid AES hex data');
      }
      return [
        for (var i = 0; i < value.length; i += 2)
          int.parse(value.substring(i, i + 2), radix: 16),
      ];
    }
    return base64Decode(base64.normalize(value.replaceAll(RegExp(r'\s'), '')));
  }

  static const script = r'''
    (function() {
      function bytes(v) {
        if (v === null || v === undefined || typeof v === 'string') return v;
        if (typeof ArrayBuffer !== 'undefined' && v instanceof ArrayBuffer) v = new Uint8Array(v);
        return Array.prototype.slice.call(v);
      }
      function call(op, transformation, key, iv, data, charset) {
        var channel = typeof __dartChannels !== 'undefined' && __dartChannels.symmetric || 'LegadoSourceSymmetric';
        var result = JSON.parse(sendMessage(channel, JSON.stringify({
          op: op, transformation: transformation, key: bytes(key), iv: bytes(iv),
          data: bytes(data), charset: charset
        })));
        if (result.error) throw new Error(result.error);
        return result.value;
      }
      java.createSymmetricCrypto = function(transformation, key, iv) {
        call('validate', transformation, key, iv);
        var cipher = {};
        ['encrypt', 'encryptHex', 'encryptBase64', 'decrypt', 'decryptStr'].forEach(function(op) {
          cipher[op] = function(data, charset) { return call(op, transformation, key, iv, data, charset); };
        });
        return cipher;
      };
      var legacy = {
        aesDecodeToByteArray: 'decrypt', aesDecodeToString: 'decryptStr',
        aesBase64DecodeToByteArray: 'decrypt', aesBase64DecodeToString: 'decryptStr',
        aesEncodeToByteArray: 'encrypt', aesEncodeToBase64String: 'encryptBase64',
        // The pinned Android implementation really calls decryptStr here.
        aesEncodeToString: 'decryptStr'
      };
      Object.keys(legacy).forEach(function(name) {
        java[name] = function(data, key, transformation, iv) {
          return java.createSymmetricCrypto(transformation, key, iv)[legacy[name]](data);
        };
      });
      java.aesEncodeToBase64ByteArray = function(data, key, transformation, iv) {
        return java.strToBytes(java.aesEncodeToBase64String(data, key, transformation, iv));
      };
      java.aesDecodeArgsBase64Str = function(data, key, mode, padding, iv) {
        return java.createSymmetricCrypto('AES/' + mode + '/' + padding,
          java.base64DecodeBytes(key), java.base64DecodeBytes(iv)).decryptStr(data);
      };
      // Android's encodeArgs method, unlike decodeArgs, uses literal key/IV.
      java.aesEncodeArgsBase64Str = function(data, key, mode, padding, iv) {
        return java.createSymmetricCrypto('AES/' + mode + '/' + padding, key, iv).encryptBase64(data);
      };
    })();
  ''';
}
