import 'package:fieldline/core/utils/local_day.dart';
import 'package:fieldline/features/visits/domain/entities/visit.dart';

Visit buildVisit({
  String id = 'visit-1',
  String shopName = 'Sharma General Store',
  VisitOutcome outcome = VisitOutcome.successful,
  String note = 'Owner asked for a follow-up catalogue.',
  DateTime? createdAt,
  String? localDay,
  VisitSyncStatus syncStatus = VisitSyncStatus.pending,
  int retryCount = 0,
  DateTime? lastSyncAttempt,
  String? lastSyncError,
}) {
  final timestamp = createdAt ?? DateTime(2026, 12, 19, 10, 30);
  return Visit(
    id: id,
    shopName: shopName,
    outcome: outcome,
    note: note,
    createdAt: timestamp,
    localDay: localDay ?? LocalDay.format(timestamp),
    syncStatus: syncStatus,
    retryCount: retryCount,
    lastSyncAttempt: lastSyncAttempt,
    lastSyncError: lastSyncError,
  );
}
