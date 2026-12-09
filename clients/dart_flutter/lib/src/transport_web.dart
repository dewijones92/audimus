import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:audimus/audimus.dart';

const GzipEncoder? audimusGzip = null;

const String _retryAfter = 'retry-after';

@JS('fetch')
external JSPromise<_Response> _fetch(String url, JSObject init);

@JS('navigator')
external _Navigator get _navigator;

extension type _Navigator._(JSObject _) implements JSObject {
  external bool get onLine;
}

extension type _Headers._(JSObject _) implements JSObject {
  @JS('get')
  external JSString? getHeader(String name);
}

extension type _Response._(JSObject _) implements JSObject {
  external int get status;
  external _Headers get headers;
  external JSPromise<JSString> text();
}

Future<TransportResponse> sendAudimusRequest(TransportRequest request) async {
  final headers = JSObject();
  for (final header in request.headers.entries) {
    headers.setProperty(header.key.toJS, header.value.toJS);
  }
  final init =
      JSObject()
        ..setProperty('method'.toJS, request.method.toJS)
        ..setProperty('redirect'.toJS, 'manual'.toJS)
        ..setProperty('headers'.toJS, headers);
  if (request.body.isNotEmpty) {
    init.setProperty('body'.toJS, Uint8List.fromList(request.body).toJS);
  }
  final _Response response;
  try {
    response = await _fetch(request.url.toString(), init).toDart;
  } on Object {
    if (!_navigator.onLine) {
      throw const OfflineException();
    }
    rethrow;
  }
  final body = (await response.text().toDart).toDart;
  final retryAfter = response.headers.getHeader(_retryAfter)?.toDart;
  return TransportResponse(
    status: response.status,
    body: body,
    headers: {if (retryAfter != null) _retryAfter: retryAfter},
  );
}
