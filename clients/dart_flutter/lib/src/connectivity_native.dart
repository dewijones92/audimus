import 'dart:io';

const Duration _lookupTimeout = Duration(seconds: 5);

Future<bool> audimusLooksOnline(Uri endpoint) async {
  try {
    final found = await InternetAddress.lookup(
      endpoint.host,
    ).timeout(_lookupTimeout);
    return found.isNotEmpty;
  } on Object {
    return false;
  }
}

void Function() listenForAudimusOnline(void Function() onOnline) => () {};
