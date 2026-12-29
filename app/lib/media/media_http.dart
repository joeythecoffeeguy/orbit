import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'media_extras.dart';

typedef HttpAnswer = ({int status, String body});

/// One web request. Answers with any status; throws [MediaHttpException]
/// with status 0 when the server cannot be reached.
typedef HttpCall = Future<HttpAnswer> Function(
  Uri url, {
  String method,
  Map<String, String> headers,
  String? body,
});

Future<HttpAnswer> httpCall(
  Uri url, {
  String method = 'GET',
  Map<String, String> headers = const {},
  String? body,
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.openUrl(method, url);
    request.headers.set(
      HttpHeaders.userAgentHeader,
      'OrbitMedia/1 (+https://github.com/joeythecoffeeguy/orbit)',
    );
    headers.forEach(request.headers.set);
    if (body != null) request.add(utf8.encode(body));
    final response = await request.close().timeout(const Duration(seconds: 30));
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(const Duration(seconds: 30))) {
      bytes.add(chunk);
      if (bytes.length > 16 * 1024 * 1024) throw const MediaHttpException(0);
    }
    return (
      status: response.statusCode,
      body: utf8.decode(bytes.takeBytes(), allowMalformed: true),
    );
  } on Object {
    throw const MediaHttpException(0);
  } finally {
    client.close(force: true);
  }
}

/// `a=b&c=d`, for a form body.
String formBody(Map<String, String> fields) => fields.entries
    .map(
      (e) => '${Uri.encodeQueryComponent(e.key)}='
          '${Uri.encodeQueryComponent(e.value)}',
    )
    .join('&');
