import 'package:audimus/audimus.dart';

Map<String, Object?> describeOutcome(SendOutcome outcome) => switch (outcome) {
  Accepted(:final reportId, :final duplicate) => {
    'outcome': 'accepted',
    'reportId': reportId,
    'duplicate': duplicate,
  },
  Refused(:final status, :final reason) => {
    'outcome': 'refused',
    'status': status,
    'reason': reason,
  },
  NotYet(:final reason) => {'outcome': 'notYet', 'reason': reason.name},
};
