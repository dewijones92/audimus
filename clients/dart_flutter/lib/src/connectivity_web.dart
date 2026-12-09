import 'dart:js_interop';

@JS('navigator')
external _Navigator get _navigator;

@JS('window')
external _Window get _window;

extension type _Navigator._(JSObject _) implements JSObject {
  external bool get onLine;
}

extension type _Window._(JSObject _) implements JSObject {
  external void addEventListener(String type, JSFunction listener);
  external void removeEventListener(String type, JSFunction listener);
}

Future<bool> audimusLooksOnline(Uri endpoint) async => _navigator.onLine;

void Function() listenForAudimusOnline(void Function() onOnline) {
  final listener = onOnline.toJS;
  _window.addEventListener('online', listener);
  return () => _window.removeEventListener('online', listener);
}
