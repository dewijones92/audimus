import 'generated/protocol.g.dart';
import 'text.dart';

enum EndpointStatus { ready, notConfigured, insecure, invalid }

final RegExp _remainder = RegExp(Protocol.endpointRemainderPattern);

final Set<String> _developmentHosts = {
  for (final host in Protocol.endpointDevHosts.split(',')) host,
};

String? _hostOf(String remainder) {
  final match = _remainder.firstMatch(remainder);
  if (match == null) {
    return null;
  }
  final port = match.group(3);
  if (port != null) {
    final number = int.parse(port);
    if (number < Protocol.endpointPortMin ||
        number > Protocol.endpointPortMax) {
      return null;
    }
  }
  return match.group(1);
}

EndpointStatus endpointStatusOf(String? configured) {
  final value = trimAscii(configured ?? '');
  if (value.isEmpty) {
    return EndpointStatus.notConfigured;
  }
  final lowered = value.toLowerCase();
  const secure = Protocol.supportLinkPrefix;
  const development = Protocol.endpointDevPrefix;
  if (lowered.startsWith(secure)) {
    return _hostOf(value.substring(secure.length)) == null
        ? EndpointStatus.invalid
        : EndpointStatus.ready;
  }
  if (lowered.startsWith(development)) {
    final host = _hostOf(value.substring(development.length));
    if (host == null) {
      return EndpointStatus.invalid;
    }
    return _developmentHosts.contains(host.toLowerCase())
        ? EndpointStatus.ready
        : EndpointStatus.insecure;
  }
  return EndpointStatus.invalid;
}
