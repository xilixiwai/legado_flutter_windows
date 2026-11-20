import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/dio_helper.dart';

void main() {
  test(
    'response URI resolves every relative hop including parent and query',
    () {
      final response = Response<String>(
        requestOptions: RequestOptions(
          path: 'https://source.test/library/start.html?original=1',
        ),
        redirects: [
          RedirectRecord(302, 'GET', Uri.parse('nested/step.html?first=1')),
          RedirectRecord(302, 'GET', Uri.parse('../final/page.html?second=2')),
          RedirectRecord(302, 'GET', Uri.parse('?page=3&key=a%2Fb')),
        ],
      );

      expect(
        DioHelper.responseUri(response).toString(),
        'https://source.test/library/final/page.html?page=3&key=a%2Fb',
      );
      expect(
        response.requestOptions.uri.toString(),
        'https://source.test/library/start.html?original=1',
      );
      expect(response.redirects.last.location.toString(), '?page=3&key=a%2Fb');
    },
  );

  test(
    'an absolute cross-host and port hop becomes the next relative base',
    () {
      final response = Response<String>(
        requestOptions: RequestOptions(
          path: 'http://source.test:8080/original/start',
        ),
        redirects: [
          RedirectRecord(
            302,
            'GET',
            Uri.parse('https://cdn.test:9443/moved/deep/page.html?token=1'),
          ),
          RedirectRecord(302, 'GET', Uri.parse('../cover.jpg?size=large')),
        ],
      );

      final resolved = DioHelper.responseUri(response);
      expect(
        resolved.toString(),
        'https://cdn.test:9443/moved/cover.jpg?size=large',
      );
      expect(resolved.scheme, 'https');
      expect(resolved.host, 'cdn.test');
      expect(resolved.port, 9443);
    },
  );

  test('a response without redirects retains the complete request URI', () {
    final response = Response<String>(
      requestOptions: RequestOptions(
        baseUrl: 'https://source.test:8443/api/',
        path: 'books/list?fixed=a%2Fb',
        queryParameters: {'page': 2},
      ),
    );

    expect(DioHelper.responseUri(response), response.requestOptions.uri);
    expect(DioHelper.responseUri(response).path, '/api/books/list');
    expect(DioHelper.responseUri(response).queryParameters, {
      'fixed': 'a/b',
      'page': '2',
    });
  });
}
