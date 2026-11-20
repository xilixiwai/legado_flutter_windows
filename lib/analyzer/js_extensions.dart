import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'js_runtime.dart';

/// JS 扩展注册器
/// 不依赖 Packages.java；标准字节编解码和摘要由 JsCodecBridge 覆盖注册。
class JsExtensions {
  static String base64Encode(String input) => base64.encode(utf8.encode(input));

  static String base64Decode(String input) => utf8.decode(base64.decode(input));

  static String hexEncode(String input) =>
      utf8.encode(input).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static String hexDecode(String input) {
    final bytes = <int>[];
    for (var i = 0; i < input.length; i += 2) {
      bytes.add(int.parse(input.substring(i, i + 2), radix: 16));
    }
    return utf8.decode(bytes);
  }

  static String md5Encode(String input) =>
      md5.convert(utf8.encode(input)).toString();

  static String sha1Encode(String input) =>
      sha1.convert(utf8.encode(input)).toString();

  static String sha256Encode(String input) =>
      sha256.convert(utf8.encode(input)).toString();

  static String encodeUri(String input) => Uri.encodeComponent(input);

  static String decodeUri(String input) => Uri.decodeComponent(input);

  static String htmlFormat(String input) => input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');

  static String toNumChapter(String input) {
    return input
        .replaceAll(RegExp(r'[第章章节卷回话\s]'), '')
        .replaceAll(RegExp(r'[绗绔?]'), '')
        .trim();
  }

  static void register(JsRuntime runtime) {
    _registerJava(runtime);
    _registerConsole(runtime);
  }

  /// 注册 java 命名空间（纯 JS 实现）
  static void _registerJava(JsRuntime runtime) {
    runtime.evaluate('''
      // Base64 编解码（纯 JS 实现）
      var _base64Chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=';
      function _btoa(str) {
        var output = '';
        var chr1, chr2, chr3, enc1, enc2, enc3, enc4;
        var i = 0;
        str = unescape(encodeURIComponent(str));
        while (i < str.length) {
          chr1 = str.charCodeAt(i++);
          chr2 = str.charCodeAt(i++);
          chr3 = str.charCodeAt(i++);
          enc1 = chr1 >> 2;
          enc2 = ((chr1 & 3) << 4) | (chr2 >> 4);
          enc3 = ((chr2 & 15) << 2) | (chr3 >> 6);
          enc4 = chr3 & 63;
          if (isNaN(chr2)) { enc3 = enc4 = 64; }
          else if (isNaN(chr3)) { enc4 = 64; }
          output += _base64Chars.charAt(enc1) + _base64Chars.charAt(enc2) +
                    _base64Chars.charAt(enc3) + _base64Chars.charAt(enc4);
        }
        return output;
      }
      function _atob(str) {
        var output = '';
        var chr1, chr2, chr3, enc1, enc2, enc3, enc4;
        var i = 0;
        str = str.replace(/[^A-Za-z0-9+/=]/g, '');
        while (i < str.length) {
          enc1 = _base64Chars.indexOf(str.charAt(i++));
          enc2 = _base64Chars.indexOf(str.charAt(i++));
          enc3 = _base64Chars.indexOf(str.charAt(i++));
          enc4 = _base64Chars.indexOf(str.charAt(i++));
          chr1 = (enc1 << 2) | (enc2 >> 4);
          chr2 = ((enc2 & 15) << 4) | (enc3 >> 2);
          chr3 = ((enc3 & 3) << 6) | enc4;
          output += String.fromCharCode(chr1);
          if (enc3 !== 64) output += String.fromCharCode(chr2);
          if (enc4 !== 64) output += String.fromCharCode(chr3);
        }
        return decodeURIComponent(escape(output));
      }

      var java = {
        base64Encode: function(str) { return _btoa(str); },
        base64Decode: function(str) { return _atob(str); },
        base64EncodeBytes: function(bytes) {
          var binary = '';
          for (var i = 0; i < bytes.length; i++) {
            binary += String.fromCharCode(bytes[i]);
          }
          return _btoa(binary);
        },
        base64DecodeBytes: function(str) {
          var binary = _atob(str);
          var bytes = [];
          for (var i = 0; i < binary.length; i++) {
            bytes.push(binary.charCodeAt(i));
          }
          return bytes;
        },
        hexEncode: function(str) {
          var result = '';
          for (var i = 0; i < str.length; i++) {
            var hex = str.charCodeAt(i).toString(16);
            result += (hex.length < 2 ? '0' : '') + hex;
          }
          return result;
        },
        hexDecode: function(str) {
          var result = '';
          for (var i = 0; i < str.length; i += 2) {
            result += String.fromCharCode(parseInt(str.substr(i, 2), 16));
          }
          return result;
        },
        hexEncodeBytes: function(bytes) {
          var result = '';
          for (var i = 0; i < bytes.length; i++) {
            var hex = bytes[i].toString(16);
            result += (hex.length < 2 ? '0' : '') + hex;
          }
          return result;
        },
        hexDecodeBytes: function(str) {
          var bytes = [];
          for (var i = 0; i < str.length; i += 2) {
            bytes.push(parseInt(str.substr(i, 2), 16));
          }
          return bytes;
        },
        encodeURI: function(str) { return encodeURIComponent(str); },
        decodeURI: function(str) { return decodeURIComponent(str); },
        strToBytes: function(str) {
          var bytes = [];
          for (var i = 0; i < str.length; i++) {
            var c = str.charCodeAt(i);
            if (c < 128) { bytes.push(c); }
            else if (c < 2048) { bytes.push((c >> 6) | 192); bytes.push((c & 63) | 128); }
            else { bytes.push((c >> 12) | 224); bytes.push(((c >> 6) & 63) | 128); bytes.push((c & 63) | 128); }
          }
          return bytes;
        },
        bytesToStr: function(bytes) {
          var result = '';
          var i = 0;
          while (i < bytes.length) {
            var c = bytes[i];
            if (c < 128) { result += String.fromCharCode(c); i++; }
            else if ((c & 224) === 192) { result += String.fromCharCode(((c & 31) << 6) | (bytes[i+1] & 63)); i += 2; }
            else { result += String.fromCharCode(((c & 15) << 12) | ((bytes[i+1] & 63) << 6) | (bytes[i+2] & 63)); i += 3; }
          }
          return result;
        },
        htmlFormat: function(str) {
          return str.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
                    .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
        },
        t2s: function(str) { return str; },
        s2t: function(str) { return str; },
        toNumChapter: function(str) { return str.replace(/[第章]/g, '').trim(); },
        toURL: function(str) { return encodeURIComponent(str); },
        getWebViewUA: function() { return 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'; },
        timeFormatUTC: function(timestamp, format) { return new Date(timestamp).toISOString(); },
        log: function(msg) { return msg; },
        toast: function(msg) { return msg; },
        randomUUID: function() {
          return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, function(c) {
            var r = Math.random() * 16 | 0;
            var v = c === 'x' ? r : (r & 3 | 8);
            return v.toString(16);
          });
        },
        androidId: function() { return 'windows-desktop'; },
        openUrl: function(url) { return url; },
        ajax: function(url) { return ''; },
        ajaxAll: function(urls) { return []; },
        get: function(url, headers) { return ''; },
        post: function(url, body, headers) { return ''; },

        // MD5 编码（纯 JS 实现 - RFC 1321）
        md5Encode: function(str) {
          function md5cycle(x, k) {
            var a = x[0], b = x[1], c = x[2], d = x[3];
            a = ff(a, b, c, d, k[0], 7, -680876936);d = ff(d, a, b, c, k[1], 12, -389564586);
            c = ff(c, d, a, b, k[2], 17, 606105819);b = ff(b, c, d, a, k[3], 22, -1044525330);
            a = ff(a, b, c, d, k[4], 7, -176418897);d = ff(d, a, b, c, k[5], 12, 1200080426);
            c = ff(c, d, a, b, k[6], 17, -1473231341);b = ff(b, c, d, a, k[7], 22, -45705983);
            a = ff(a, b, c, d, k[8], 7, 1770035416);d = ff(d, a, b, c, k[9], 12, -1958414417);
            c = ff(c, d, a, b, k[10], 17, -42063);b = ff(b, c, d, a, k[11], 22, -1990404162);
            a = ff(a, b, c, d, k[12], 7, 1804603682);d = ff(d, a, b, c, k[13], 12, -40341101);
            c = ff(c, d, a, b, k[14], 17, -1502002290);b = ff(b, c, d, a, k[15], 22, 1236535329);
            a = gg(a, b, c, d, k[1], 5, -165796510);d = gg(d, a, b, c, k[6], 9, -1069501632);
            c = gg(c, d, a, b, k[11], 14, 643717713);b = gg(b, c, d, a, k[0], 20, -373897302);
            a = gg(a, b, c, d, k[5], 5, -701558691);d = gg(d, a, b, c, k[10], 9, 38016083);
            c = gg(c, d, a, b, k[15], 14, -660478335);b = gg(b, c, d, a, k[4], 20, -405537848);
            a = gg(a, b, c, d, k[9], 5, 568446438);d = gg(d, a, b, c, k[14], 9, -1019803690);
            c = gg(c, d, a, b, k[3], 14, -187363961);b = gg(b, c, d, a, k[8], 20, 1163531501);
            a = gg(a, b, c, d, k[13], 5, -1444681467);d = gg(d, a, b, c, k[2], 9, -51403784);
            c = gg(c, d, a, b, k[7], 14, 1735328473);b = gg(b, c, d, a, k[12], 20, -1926607734);
            a = hh(a, b, c, d, k[5], 4, -378558);d = hh(d, a, b, c, k[8], 11, -2022574463);
            c = hh(c, d, a, b, k[11], 16, 1839030562);b = hh(b, c, d, a, k[14], 23, -35309556);
            a = hh(a, b, c, d, k[1], 4, -1530992060);d = hh(d, a, b, c, k[4], 11, 1272893353);
            c = hh(c, d, a, b, k[7], 16, -155497632);b = hh(b, c, d, a, k[10], 23, -1094730640);
            a = hh(a, b, c, d, k[13], 4, 681279174);d = hh(d, a, b, c, k[0], 11, -358537222);
            c = hh(c, d, a, b, k[3], 16, -722521979);b = hh(b, c, d, a, k[6], 23, 76029189);
            a = hh(a, b, c, d, k[9], 4, -640364487);d = hh(d, a, b, c, k[12], 11, -421815835);
            c = hh(c, d, a, b, k[15], 16, 530742520);b = hh(b, c, d, a, k[2], 23, -995338651);
            a = ii(a, b, c, d, k[0], 6, -198630844);d = ii(d, a, b, c, k[7], 10, 1126891415);
            c = ii(c, d, a, b, k[14], 15, -1416354905);b = ii(b, c, d, a, k[5], 21, -57434055);
            a = ii(a, b, c, d, k[12], 6, 1700485571);d = ii(d, a, b, c, k[3], 10, -1894986606);
            c = ii(c, d, a, b, k[10], 15, -1051523);b = ii(b, c, d, a, k[1], 21, -2054922799);
            a = ii(a, b, c, d, k[8], 6, 1873313359);d = ii(d, a, b, c, k[15], 10, -30611744);
            c = ii(c, d, a, b, k[6], 15, -1560198380);b = ii(b, c, d, a, k[13], 21, 1309151649);
            a = ii(a, b, c, d, k[4], 6, -145523070);d = ii(d, a, b, c, k[11], 10, -1120210379);
            c = ii(c, d, a, b, k[2], 15, 718787259);b = ii(b, c, d, a, k[9], 21, -343485551);
            x[0] = add32(a, x[0]);x[1] = add32(b, x[1]);x[2] = add32(c, x[2]);x[3] = add32(d, x[3]);
          }
          function cmn(q, a, b, x, s, t) {a = add32(add32(a, q), add32(x, t));return add32((a << s) | (a >>> (32 - s)), b);}
          function ff(a, b, c, d, x, s, t) { return cmn((b & c) | ((~b) & d), a, b, x, s, t); }
          function gg(a, b, c, d, x, s, t) { return cmn((b & d) | (c & (~d)), a, b, x, s, t); }
          function hh(a, b, c, d, x, s, t) { return cmn(b ^ c ^ d, a, b, x, s, t); }
          function ii(a, b, c, d, x, s, t) { return cmn(c ^ (b | (~d)), a, b, x, s, t); }
          function md51(s) {
            var n = s.length, state = [1732584193, -271733879, -1732584194, 271733878], i;
            for (i = 64; i <= s.length; i += 64) { md5cycle(state, md5blk(s.substring(i - 64, i))); }
            s = s.substring(i - 64); var tail = [0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0];
            for (i = 0; i < s.length; i++) tail[i >> 2] |= s.charCodeAt(i) << ((i % 4) << 3);
            tail[i >> 2] |= 0x80 << ((i % 4) << 3);
            if (i > 55) { md5cycle(state, tail); tail = [0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0]; }
            tail[14] = n * 8; md5cycle(state, tail); return state;
          }
          function md5blk(s) {
            var md5blks = [], i;
            for (i = 0; i < 64; i += 4) { md5blks[i >> 2] = s.charCodeAt(i) + (s.charCodeAt(i + 1) << 8) + (s.charCodeAt(i + 2) << 16) + (s.charCodeAt(i + 3) << 24); }
            return md5blks;
          }
          var hex_chr = '0123456789abcdef'.split('');
          function rhex(n) { var s = '', j = 0; for (; j < 4; j++) s += hex_chr[(n >> (j * 8 + 4)) & 0x0F] + hex_chr[(n >> (j * 8)) & 0x0F]; return s; }
          function hex(x) { for (var i = 0; i < x.length; i++) x[i] = rhex(x[i]); return x.join(''); }
          function add32(a, b) { return (a + b) & 0xFFFFFFFF; }
          return hex(md51(str));
        },
        md5Encode16: function(str) { return java.md5Encode(str).substring(8, 24); },

        // 时间格式化
        timeFormat: function(timestampOrStr) {
          try {
            var ts = typeof timestampOrStr === 'number' ? timestampOrStr : parseInt(timestampOrStr);
            if (isNaN(ts)) return String(timestampOrStr);
            // 如果是秒级时间戳，转换为毫秒
            if (ts < 10000000000) ts = ts * 1000;
            var d = new Date(ts);
            var year = d.getFullYear();
            var month = ('0' + (d.getMonth() + 1)).slice(-2);
            var day = ('0' + d.getDate()).slice(-2);
            var hour = ('0' + d.getHours()).slice(-2);
            var minute = ('0' + d.getMinutes()).slice(-2);
            var second = ('0' + d.getSeconds()).slice(-2);
            return year + '-' + month + '-' + day + ' ' + hour + ':' + minute + ':' + second;
          } catch(e) { return String(timestampOrStr); }
        },

        // UTF-8 转 GBK（Windows 环境下不需要，返回原字符串）
        utf8ToGbk: function(str) { return str; },

        // 日志输出
        _logBuffer: [],
        log: function(msg) {
          java._logBuffer.push(String(msg));
          if (typeof console !== 'undefined' && console.log) {
            console.log('[JS] ' + String(msg));
          }
          return String(msg);
        },

        // Cookie 操作（Windows 桌面版简化实现）
        getCookie: function(url, key) {
          try {
            if (typeof sendMessage === 'function' && typeof __dartChannels !== 'undefined' && __dartChannels.cookie) {
              return sendMessage(__dartChannels.cookie, JSON.stringify({
                action: 'get',
                url: String(url || ''),
                key: key === undefined || key === null ? null : String(key)
              })) || '';
            }
          } catch(e) {}
          return '';
        },
        putCookie: function(url, key, value) {
          try {
            if (typeof sendMessage === 'function' && typeof __dartChannels !== 'undefined' && __dartChannels.cookie) {
              sendMessage(__dartChannels.cookie, JSON.stringify({
                action: 'put',
                url: String(url || ''),
                key: String(key || ''),
                value: value === undefined || value === null ? '' : String(value)
              }));
            }
          } catch(e) {}
        },

        // 文件操作（Windows 桌面版简化实现）
        getFile: function(path) { return null; },
        readFile: function(path) { return null; },
        readTxtFile: function(path, charsetName) { return ''; },
        downloadFile: function(content, url) { return ''; },

        // 缓存操作（Windows 桌面版简化实现）
        get: function(key) { return ''; },
        put: function(key, value) {},
        delete: function(key) {},

        // AES 加解密（占位，需要 crypto 库支持）
        aesDecodeToByteArray: function(str, key, transformation, iv) { return null; },
        aesDecodeToString: function(str, key, transformation, iv) { return ''; },
        aesBase64DecodeToByteArray: function(str, key, transformation, iv) { return null; },
        aesBase64DecodeToString: function(str, key, transformation, iv) { return ''; },
        aesEncodeToByteArray: function(data, key, transformation, iv) { return null; },
        aesEncodeToString: function(data, key, transformation, iv) { return ''; },
        aesEncodeToBase64ByteArray: function(data, key, transformation, iv) { return null; },
        aesEncodeToBase64String: function(data, key, transformation, iv) { return ''; },

        // 规则解析（占位，需要桥接 AnalyzeRule）
        setContent: function(content, baseUrl) { return java; },
        getStringList: function(rule, isUrl) { return []; },
        getString: function(ruleStr, isUrl) { return ''; },
        getElements: function(ruleStr) { return []; },

        // 字体解析（Windows 桌面版不支持）
        queryBase64TTF: function(base64) { return null; },
        queryTTF: function(str) { return null; },
        replaceFont: function(text, font1, font2) { return text; }
      };
    ''');
  }

  /// 注册 console 对象
  static void _registerConsole(JsRuntime runtime) {
    runtime.evaluate('''
      var console = {
        log: function() {
          var args = Array.prototype.slice.call(arguments);
          return args.join(' ');
        },
        error: function() {
          var args = Array.prototype.slice.call(arguments);
          return args.join(' ');
        },
        warn: function() {
          var args = Array.prototype.slice.call(arguments);
          return args.join(' ');
        }
      };
    ''');
  }
}
