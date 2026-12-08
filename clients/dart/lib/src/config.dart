import 'endpoint.dart';
import 'generated/models.g.dart';
import 'text.dart';

final class AudimusConfig {
  const AudimusConfig({
    required this.app,
    required this.appVersion,
    required this.platform,
    required this.endpoint,
    required this.githubRepo,
    this.displayName,
    this.build,
    this.osVersion,
    this.installId,
    this.trustedDevice = false,
  });

  final String app;
  final String appVersion;
  final ReportPlatform platform;
  final String endpoint;
  final String githubRepo;
  final String? displayName;
  final String? build;
  final String? osVersion;
  final String? installId;
  final bool trustedDevice;

  EndpointStatus get endpointStatus => endpointStatusOf(endpoint);

  String get appName {
    final shown = trimAscii(displayName ?? '');
    return shown.isEmpty ? app : shown;
  }
}

final class CrashInfo {
  const CrashInfo({required this.errorType, this.stackTrace});

  final String errorType;
  final String? stackTrace;
}
