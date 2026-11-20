import 'dart:convert';

import 'package:charset/charset.dart';
import 'package:crypto/crypto.dart';

/// Stateless codecs for JsRuntime-backed source-script entry points. In particular,
/// binary data must never pass through a JS UTF-8 string before Base64 encoding.
abstract final class JsCodecBridge {
  static const channel = 'LegadoSourceCodec';

  static String handle(dynamic message) {
    try {
      final request = message is Map
          ? message
          : jsonDecode(message.toString()) as Map;
      final op = request['op'];
      final data = request['data'];
      final text = data?.toString() ?? '';
      final encoding = _encoding(request['charset']?.toString());
      final flags = (request['flags'] as num?)?.toInt() ?? 2;
      final Object? value;
      switch (op) {
        case 'strToBytes':
          value = encoding.encode(text);
        case 'bytesToStr':
          value = encoding.decode(_bytes(data));
        case 'base64Encode':
          value = _base64(encoding.encode(text), flags);
        case 'base64EncodeBytes':
          value = _base64(_bytes(data), flags);
        case 'base64Decode':
          value = encoding.decode(_unbase64(text));
        case 'base64DecodeBytes':
          value = _unbase64(text);
        case 'hexEncode':
          value = _hex(encoding.encode(text));
        case 'hexDecode':
          value = encoding.decode(_unhex(text));
        case 'hexDecodeBytes':
          value = _unhex(text);
        case 'hexEncodeBytes':
          value = _hex(_bytes(data));
        case 'encodeURI':
          // java.net.URLEncoder uses form encoding, including '+' for spaces.
          value = Uri.encodeQueryComponent(text, encoding: encoding)
              .replaceAll('%2A', '*')
              .replaceAll('!', '%21')
              .replaceAll('~', '%7E')
              .replaceAll("'", '%27')
              .replaceAll('(', '%28')
              .replaceAll(')', '%29');
        case 'digestHex':
        case 'digestBase64Str':
        case 'HMacHex':
        case 'HMacBase64':
          final algorithm = request['algorithm']?.toString() ?? 'MD5';
          final hash = _hash(algorithm);
          final digest = op.toString().startsWith('HMac')
              ? Hmac(
                  hash,
                  utf8.encode(request['key']?.toString() ?? ''),
                ).convert(utf8.encode(text))
              : hash.convert(utf8.encode(text));
          value = op == 'digestBase64Str' || op == 'HMacBase64'
              ? base64.encode(digest.bytes)
              : digest.toString();
        default:
          throw UnsupportedError('Unsupported source codec: $op');
      }
      return jsonEncode({'value': value});
    } catch (error) {
      return jsonEncode({'error': error.toString()});
    }
  }

  static Encoding _encoding(String? name) {
    if (name == null || name.isEmpty || name.toLowerCase() == 'utf-8') {
      return const Utf8Codec(allowMalformed: true);
    }
    return Charset.getByName(name) ??
        (throw UnsupportedError('Unsupported source charset: $name'));
  }

  static List<int> _bytes(dynamic value) =>
      (value as List).map((item) => (item as num).toInt() & 255).toList();

  static String _base64(List<int> bytes, int flags) {
    var value = flags & 8 != 0 ? base64Url.encode(bytes) : base64.encode(bytes);
    if (flags & 1 != 0) value = value.replaceAll('=', '');
    if (flags & 2 == 0 && value.isNotEmpty) {
      final newline = flags & 4 == 0 ? '\n' : '\r\n';
      value =
          [
            for (var i = 0; i < value.length; i += 76)
              value.substring(i, i + 76 > value.length ? value.length : i + 76),
          ].join(newline) +
          newline;
    }
    return value;
  }

  static String _hex(List<int> bytes) =>
      bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

  static List<int> _unbase64(String text) =>
      base64.decode(base64.normalize(text.replaceAll(RegExp(r'\s'), '')));

  static List<int> _unhex(String text) {
    if (text.length.isOdd || !RegExp(r'^[0-9a-fA-F]*$').hasMatch(text)) {
      throw const FormatException('Invalid hex string');
    }
    return [
      for (var i = 0; i < text.length; i += 2)
        int.parse(text.substring(i, i + 2), radix: 16),
    ];
  }

  static Hash _hash(String name) =>
      switch (name.toUpperCase().replaceAll('-', '').replaceFirst('HMAC', '')) {
        'MD5' => md5,
        'SHA1' => sha1,
        'SHA224' => sha224,
        'SHA256' => sha256,
        'SHA384' => sha384,
        'SHA512' => sha512,
        _ => throw UnsupportedError('Unsupported source digest: $name'),
      };

  static const script = r'''
    (function() {
      function call(op, data, charset, flags, algorithm, key) {
        var result = JSON.parse(sendMessage('LegadoSourceCodec', JSON.stringify({
          op: op, data: data, charset: charset, flags: flags,
          algorithm: algorithm, key: key
        })));
        if (result.error) throw new Error(result.error);
        return result.value;
      }
      java.strToBytes = function(v, c) { return call('strToBytes', v, c); };
      java.bytesToStr = function(v, c) { return call('bytesToStr', v, c); };
      java.base64Encode = function(v, f) { return call('base64Encode', v, null, f); };
      java.base64Decode = function(v, c) {
        return call('base64Decode', v, typeof c === 'string' ? c : null);
      };
      java.base64EncodeBytes = function(v, f) { return call('base64EncodeBytes', v, null, f); };
      java.base64DecodeBytes = function(v) { return call('base64DecodeBytes', v); };
      java.base64DecodeToByteArray = function(v) {
        return v === null || v === undefined || String(v).trim() === ''
            ? null : java.base64DecodeBytes(v);
      };
      java.hexEncode = function(v) { return call('hexEncode', v); };
      java.hexDecode = function(v) { return call('hexDecode', v); };
      java.hexEncodeBytes = function(v) { return call('hexEncodeBytes', v); };
      java.hexDecodeBytes = function(v) { return call('hexDecodeBytes', v); };
      java.hexEncodeToString = java.hexEncode;
      java.hexDecodeToString = java.hexDecode;
      java.hexDecodeToByteArray = java.hexDecodeBytes;
      java.encodeURI = function(v, c) { return call('encodeURI', v, c); };
      java.md5Encode = function(v) { return call('digestHex', v); };
      java.md5Encode16 = function(v) { return java.md5Encode(v).substring(8, 24); };
      java.sha1Encode = function(v) { return call('digestHex', v, null, null, 'SHA-1'); };
      java.sha256Encode = function(v) { return call('digestHex', v, null, null, 'SHA-256'); };
      java.digestHex = function(v, a) { return call('digestHex', v, null, null, a); };
      java.digestBase64Str = function(v, a) { return call('digestBase64Str', v, null, null, a); };
      java.HMacHex = function(v, a, k) { return call('HMacHex', v, null, null, a, k); };
      java.HMacBase64 = function(v, a, k) { return call('HMacBase64', v, null, null, a, k); };
    })();
  ''';
}
