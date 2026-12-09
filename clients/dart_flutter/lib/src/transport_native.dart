import 'dart:convert';
import 'dart:io';

import 'package:audimus/audimus.dart';

const Duration _connectionTimeout = Duration(seconds: 15);

final GzipEncoder audimusGzip = gzip.encode;

Future<TransportResponse> sendAudimusRequest(TransportRequest request) async {
  final client = HttpClient()..connectionTimeout = _connectionTimeout;
  try {
    return await _exchange(client, request).timeout(request.timeout);
  } on SocketException catch (error) {
    throw OfflineException(error.message);
  } finally {
    client.close(force: true);
  }
}

Future<TransportResponse> _exchange(
  HttpClient client,
  TransportRequest request,
) async {
  final outgoing = await client.openUrl(request.method, request.url);
  outgoing.followRedirects = false;
  for (final header in request.headers.entries) {
    outgoing.headers.set(header.key, header.value);
  }
  outgoing.contentLength = request.body.length;
  if (request.body.isNotEmpty) {
    outgoing.add(request.body);
  }
  final response = await outgoing.close();
  final body = await utf8.decodeStream(response);
  final headers = <String, String>{};
  response.headers.forEach((name, values) => headers[name] = values.join(', '));
  return TransportResponse(
    status: response.statusCode,
    body: body,
    headers: headers,
  );
}
