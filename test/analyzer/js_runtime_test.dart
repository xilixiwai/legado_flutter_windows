import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/analyzer/js_extensions.dart';
import 'package:legado_windows/analyzer/js_runtime.dart';

void main() {
  group('JsExtensions', () {
    group('base64', () {
      test('base64Encode', () {
        expect(JsExtensions.base64Encode('hello'), 'aGVsbG8=');
      });

      test('base64Decode', () {
        expect(JsExtensions.base64Decode('aGVsbG8='), 'hello');
      });

      test('encode and decode', () {
        const original = 'Hello World!';
        final encoded = JsExtensions.base64Encode(original);
        final decoded = JsExtensions.base64Decode(encoded);
        expect(decoded, original);
      });
    });

    group('hex', () {
      test('hexEncode', () {
        expect(JsExtensions.hexEncode('hello'), '68656c6c6f');
      });

      test('hexDecode', () {
        expect(JsExtensions.hexDecode('68656c6c6f'), 'hello');
      });
    });

    group('crypto', () {
      test('md5Encode', () {
        expect(
          JsExtensions.md5Encode('hello'),
          '5d41402abc4b2a76b9719d911017c592',
        );
      });

      test('sha1Encode', () {
        expect(
          JsExtensions.sha1Encode('hello'),
          'aaf4c61ddcc5e8a2dabede0f3b482cd9aea9434d',
        );
      });

      test('sha256Encode', () {
        expect(
          JsExtensions.sha256Encode('hello'),
          '2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824',
        );
      });
    });

    group('uri', () {
      test('encodeURI', () {
        expect(JsExtensions.encodeUri('hello world'), 'hello%20world');
      });

      test('decodeURI', () {
        expect(JsExtensions.decodeUri('hello%20world'), 'hello world');
      });

      test('encode and decode', () {
        const original = 'Hello World!';
        final encoded = JsExtensions.encodeUri(original);
        final decoded = JsExtensions.decodeUri(encoded);
        expect(decoded, original);
      });
    });

    group('string', () {
      test('htmlFormat', () {
        expect(
          JsExtensions.htmlFormat('<div class="test">Hello & World</div>'),
          '&lt;div class=&quot;test&quot;&gt;Hello &amp; World&lt;/div&gt;',
        );
      });

      test('toNumChapter with chinese', () {
        expect(JsExtensions.toNumChapter('第一章'), '一');
      });

      test('toNumChapter with number', () {
        expect(JsExtensions.toNumChapter('第12章'), '12');
      });
    });
  });

  group('JsHttpRequest', () {
    test('parses object message from java.get/post bridge', () {
      final request = JsHttpRequest.fromMessage(
        json.encode({
          'method': 'POST',
          'url': '/api/search',
          'body': 'key=value',
          'headers': {'X-Test': '1'},
        }),
      );

      expect(request.method, 'POST');
      expect(request.url, '/api/search');
      expect(request.body, 'key=value');
      expect(request.headers?['X-Test'], '1');
    });

    test('keeps old ajax list message compatible', () {
      final request = JsHttpRequest.fromMessage(json.encode(['/api/list']));

      expect(request.method, 'GET');
      expect(request.url, '/api/list');
      expect(request.body, isNull);
    });
  });
}
