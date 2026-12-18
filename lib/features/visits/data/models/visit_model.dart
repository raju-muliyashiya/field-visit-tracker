import '../../domain/entities/visit.dart';

class VisitModel {
  const VisitModel({
    required this.id,
    required this.shopName,
    required this.outcome,
    required this.note,
    required this.createdAt,
    required this.localDay,
    required this.syncStatus,
    required this.retryCount,
    required this.lastSyncAttempt,
    required this.lastSyncError,
  });

  factory VisitModel.fromEntity(Visit visit) {
    return VisitModel(
      id: visit.id,
      shopName: visit.shopName,
      outcome: visit.outcome,
      note: visit.note,
      createdAt: visit.createdAt,
      localDay: visit.localDay,
      syncStatus: visit.syncStatus,
      retryCount: visit.retryCount,
      lastSyncAttempt: visit.lastSyncAttempt,
      lastSyncError: visit.lastSyncError,
    );
  }

  factory VisitModel.fromMap(Map<String, Object?> map) {
    final createdAtMilliseconds = _requiredInt(map, 'created_at_ms');
    final lastAttemptMilliseconds = map['last_sync_attempt_ms'] as int?;

    return VisitModel(
      id: _requiredString(map, 'id'),
      shopName: _requiredString(map, 'shop_name'),
      outcome: VisitOutcome.fromStorage(_requiredString(map, 'outcome')),
      note: map['note'] as String? ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMilliseconds),
      localDay: _requiredString(map, 'local_day'),
      syncStatus: VisitSyncStatus.fromStorage(
        _requiredString(map, 'sync_status'),
      ),
      retryCount: map['retry_count'] as int? ?? 0,
      lastSyncAttempt: lastAttemptMilliseconds == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(lastAttemptMilliseconds),
      lastSyncError: map['last_sync_error'] as String?,
    );
  }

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
        other is VisitModel &&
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

  Visit toEntity() {
    return Visit(
      id: id,
      shopName: shopName,
      outcome: outcome,
      note: note,
      createdAt: createdAt,
      localDay: localDay,
      syncStatus: syncStatus,
      retryCount: retryCount,
      lastSyncAttempt: lastSyncAttempt,
      lastSyncError: lastSyncError,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'shop_name': shopName,
      'outcome': outcome.storageValue,
      'note': note,
      'created_at_ms': createdAt.millisecondsSinceEpoch,
      'local_day': localDay,
      'sync_status': syncStatus.storageValue,
      'retry_count': retryCount,
      'last_sync_attempt_ms': lastSyncAttempt?.millisecondsSinceEpoch,
      'last_sync_error': lastSyncError,
    };
  }

  Map<String, Object?> toRemotePayload() {
    return <String, Object?>{
      'id': id,
      'shopName': shopName,
      'outcome': outcome.storageValue,
      'note': note,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'localDay': localDay,
    };
  }

  static String _requiredString(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value is! String) {
      throw FormatException('Expected a string for $key');
    }
    return value;
  }

  static int _requiredInt(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value is! int) {
      throw FormatException('Expected an integer for $key');
    }
    return value;
  }
}
