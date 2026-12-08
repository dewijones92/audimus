import 'generated/protocol.g.dart';
import 'text.dart';

enum EndpointStatus { ready, notConfigured, insecure, invalid }

final RegExp _remainder = RegExp(Protocol.supportLinkRemainderPattern);

final Set<String> _developmentHosts = {
  for (final host in Protocol.endpointDevHosts.split(',')) host,
};

EndpointStatus endpointStatusOf(String? configured) {
  final value = trimAscii(configured ?? '');
  if (value.isEmpty) {
    return EndpointStatus.notConfigured;
  }
  final lowered = value.toLowerCase();
  const secure = Protocol.supportLinkPrefix;
  const development = Protocol.endpointDevPrefix;
  if (lowered.startsWith(secure)) {
    return _remainder.hasMatch(value.substring(secure.length))
        ? EndpointStatus.ready
        : EndpointStatus.invalid;
  }
  if (lowered.startsWith(development)) {
    final match = _remainder.firstMatch(value.substring(development.length));
    if (match == null) {
      return EndpointStatus.invalid;
    }
    return _developmentHosts.contains(match.group(1)!.toLowerCase())
        ? EndpointStatus.ready
        : EndpointStatus.insecure;
  }
  return EndpointStatus.invalid;
}
