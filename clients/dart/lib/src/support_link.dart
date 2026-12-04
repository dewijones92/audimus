import 'generated/protocol.g.dart';
import 'text.dart';

final RegExp _remainder = RegExp(Protocol.supportLinkRemainderPattern);

Uri? usableSupportUrl(String? configured) {
  if (configured == null) {
    return null;
  }
  final value = trimAscii(configured);
  const prefix = Protocol.supportLinkPrefix;
  if (value.length < prefix.length ||
      value.substring(0, prefix.length).toLowerCase() != prefix) {
    return null;
  }
  if (!_remainder.hasMatch(value.substring(prefix.length))) {
    return null;
  }
  return Uri.tryParse(value);
}
