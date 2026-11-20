/// Buffered HTTP data crossing the synchronous JS bridge. No native connection,
/// stream, or fabricated successful response is exposed to a source script.
class JsHttpResponse {
  final String body;
  final String url;
  final int statusCode;
  final String statusMessage;
  final Map<String, List<String>> headers;
  final int callTime;

  const JsHttpResponse({
    required this.body,
    required this.url,
    required this.statusCode,
    this.statusMessage = '',
    this.headers = const {},
    this.callTime = 0,
  });

  Map<String, dynamic> toJson() => {
    'body': body,
    'url': url,
    'statusCode': statusCode,
    'statusMessage': statusMessage,
    'headers': headers,
    'callTime': callTime,
  };
}
