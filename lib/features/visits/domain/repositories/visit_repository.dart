import '../entities/visit.dart';

abstract interface class VisitRepository {
  Stream<List<Visit>> watchVisitsForDay(String localDay);

  Stream<VisitSyncCounts> watchSyncCounts();

  Future<List<Visit>> getVisitsForDay(String localDay);

  Future<VisitSyncCounts> getSyncCounts();

  Future<Visit?> getVisit(String id);

  Future<void> saveVisit(Visit visit);

  Future<List<Visit>> getSyncCandidates({int? maxRetryCount});

  Future<void> markSynced(String id, DateTime attemptedAt);

  Future<void> markFailed(String id, String message, DateTime attemptedAt);
}
