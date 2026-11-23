import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/dio_helper.dart';
import 'package:legado_windows/utils/source_cookie_store.dart';

void main() {
  tearDown(() {
    SourceCookieStore.replaceAll({});
    SourceCookieStore.clearPersistence();
  });

  test('saves response cookies with comma values', () async {
    SourceCookieStore.save('www.banzhu66666666.net', 'existing=1');
    final dio = DioHelper.create();
    dio.httpClientAdapter = _SetCookieAdapter({
      'set-cookie': [
        'Hm_lvt_test=1783523397,1783523415,1783523448; Path=/',
        'cf_clearance=abc.def; Path=/; HttpOnly',
      ],
    });

    await dio.get('https://www.banzhu66666666.net/shuku/0-lastupdate-0-1.html');

    expect(
      SourceCookieStore.cookieForUrl('https://www.banzhu66666666.net/book'),
      'existing=1; Hm_lvt_test=1783523397,1783523415,1783523448; cf_clearance=abc.def',
    );
  });

  test(
    'removes a stored host cookie when Set-Cookie expires its last value',
    () async {
      SourceCookieStore.save('127.0.0.1', 'session=old');
      final dio = DioHelper.create();
      dio.httpClientAdapter = _SetCookieAdapter({
        'set-cookie': ['session=; Max-Age=0; Path=/'],
      });

      await dio.get('http://127.0.0.1/session');

      expect(SourceCookieStore.cookieForUrl('http://127.0.0.1/'), isNull);
    },
  );
}

class _SetCookieAdapter implements HttpClientAdapter {
  _SetCookieAdapter(this.headers);

  final Map<String, List<String>> headers;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString('ok', 200, headers: headers);
  }

  @override
  void close({bool force = false}) {}
}
