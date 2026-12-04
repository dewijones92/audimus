import 'generated/models.g.dart';

final class AudimusConfig {
  const AudimusConfig({
    required this.app,
    required this.appVersion,
    required this.platform,
    required this.endpoint,
    required this.githubRepo,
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
  final String? build;
  final String? osVersion;
  final String? installId;
  final bool trustedDevice;
}

final class CrashInfo {
  const CrashInfo({required this.errorType, this.stackTrace});

  final String errorType;
  final String? stackTrace;
}
