import 'package:audimus/audimus.dart';

const int audimusDiagnosticsSchema = 1;

Map<String, Object?> buildAudimusDiagnostics({
  required String app,
  required String appVersion,
  required String platform,
  required LogBuffer log,
  String? build,
  String? osVersion,
  String? device,
  String? route,
  String? screenSize,
  String? pixelRatio,
  String? crashStack,
  Map<String, Object?> extras = const <String, Object?>{},
}) => <String, Object?>{
  ...extras,
  'schema': audimusDiagnosticsSchema,
  'app': app,
  'appVersion': appVersion,
  'platform': platform,
  if (build != null) 'build': build,
  if (osVersion != null) 'osVersion': osVersion,
  if (device != null) 'device': device,
  if (route != null) 'route': route,
  if (screenSize != null) 'screenSize': screenSize,
  if (pixelRatio != null) 'pixelRatio': pixelRatio,
  if (crashStack != null) 'crashStack': crashStack,
  'log': log.lines(),
};
