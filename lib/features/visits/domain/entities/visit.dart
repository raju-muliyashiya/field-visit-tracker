enum VisitOutcome {
  successful,
  followUpRequired,
  notAvailable,
  rejected;

  String get label => switch (this) {
    VisitOutcome.successful => 'Successful',
    VisitOutcome.followUpRequired => 'Follow-up Required',
    VisitOutcome.notAvailable => 'Not Available',
    VisitOutcome.rejected => 'Rejected',
  };

  String get storageValue => switch (this) {
    VisitOutcome.successful => 'successful',
    VisitOutcome.followUpRequired => 'follow_up_required',
    VisitOutcome.notAvailable => 'not_available',
    VisitOutcome.rejected => 'rejected',
  };

  static VisitOutcome fromStorage(String value) {
    return VisitOutcome.values.firstWhere(
      (outcome) => outcome.storageValue == value,
      orElse: () => throw FormatException('Unknown visit outcome: $value'),
    );
  }
}

enum VisitSyncStatus {
  pending,
  synced,
  failed;

  String get storageValue => name;

  static VisitSyncStatus fromStorage(String value) {
    return VisitSyncStatus.values.firstWhere(
      (status) => status.storageValue == value,
      orElse: () => throw FormatException('Unknown sync status: $value'),
    );
  }
}

class Visit {
  const Visit({
    required this.id,
    required this.shopName,
    required this.outcome,
    required this.note,
    required this.createdAt,
    required this.localDay,
    required this.syncStatus,
    this.retryCount = 0,
    this.lastSyncAttempt,
    this.lastSyncError,
  });

  final String id;
  final String shopName;
  final VisitOutcome outcome;
  final String note;
  final DateTime createdAt;
  final String localDay;
  final VisitSyncStatus syncStatus;
  final int retryCount;
  final DateTime? lastSyncAttempt;
  final String? lastSyncError;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Visit &&
            other.id == id &&
            other.shopName == shopName &&
            other.outcome == outcome &&
            other.note == note &&
            other.createdAt == createdAt &&
            other.localDay == localDay &&
            other.syncStatus == syncStatus &&
            other.retryCount == retryCount &&
            other.lastSyncAttempt == lastSyncAttempt &&
            other.lastSyncError == lastSyncError;
  }

  @override
  int get hashCode => Object.hash(
    id,
    shopName,
    outcome,
    note,
    createdAt,
    localDay,
    syncStatus,
    retryCount,
    lastSyncAttempt,
    lastSyncError,
  );
}

class VisitSyncCounts {
  const VisitSyncCounts({
    this.pending = 0,
    this.synced = 0,
    this.failed = 0,
  });

  final int pending;
  final int synced;
  final int failed;

  int get unsynced => pending + failed;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VisitSyncCounts &&
            other.pending == pending &&
            other.synced == synced &&
            other.failed == failed;
  }

  @override
  int get hashCode => Object.hash(pending, synced, failed);
}
