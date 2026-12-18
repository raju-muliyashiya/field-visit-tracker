import '../../../../core/errors/app_exceptions.dart';
import '../../domain/entities/visit.dart';
import '../../domain/repositories/visit_repository.dart';
import '../datasources/visit_local_datasource.dart';
import '../models/visit_model.dart';

class VisitRepositoryImpl implements VisitRepository {
  VisitRepositoryImpl(this._localDataSource);

  final VisitLocalDataSource _localDataSource;

  @override
  Stream<List<Visit>> watchVisitsForDay(String localDay) {
    return _localDataSource
        .watchVisitsForDay(localDay)
        .map(
          (models) =>
              models.map((model) => model.toEntity()).toList(growable: false),
        );
  }

  @override
  Stream<VisitSyncCounts> watchSyncCounts() {
    return _localDataSource.watchSyncCounts();
  }

  @override
  Future<List<Visit>> getVisitsForDay(String localDay) {
    return _guard('Visits could not be loaded from this device.', () async {
      final models = await _localDataSource.getVisitsForDay(localDay);
      return models.map((model) => model.toEntity()).toList(growable: false);
    });
  }

  @override
  Future<VisitSyncCounts> getSyncCounts() {
    return _guard(
      'Synchronization counts could not be loaded from this device.',
      _localDataSource.getSyncCounts,
    );
  }

  @override
  Future<Visit?> getVisit(String id) {
    return _guard('The visit could not be loaded from this device.', () async {
      return (await _localDataSource.getVisitById(id))?.toEntity();
    });
  }

  @override
  Future<void> saveVisit(Visit visit) {
    return _guard(
      'The visit could not be saved on this device.',
      () => _localDataSource.insertVisit(VisitModel.fromEntity(visit)),
    );
  }

  @override
  Future<List<Visit>> getSyncCandidates({int? maxRetryCount}) {
    return _guard('Visits waiting for sync could not be loaded.', () async {
      final models = await _localDataSource.getSyncCandidates(
        maxRetryCount: maxRetryCount,
      );
      return models.map((model) => model.toEntity()).toList(growable: false);
    });
  }

  @override
  Future<void> markSynced(String id, DateTime attemptedAt) {
    return _guard(
      'The confirmed sync status could not be saved.',
      () => _localDataSource.markVisitSynced(id, attemptedAt),
    );
  }

  @override
  Future<void> markFailed(String id, String message, DateTime attemptedAt) {
    return _guard(
      'The failed sync status could not be saved.',
      () => _localDataSource.markVisitFailed(id, message, attemptedAt),
    );
  }

  Future<T> _guard<T>(String message, Future<T> Function() action) async {
    try {
      return await action();
    } on VisitPersistenceException {
      rethrow;
    } on Object catch (error) {
      throw VisitPersistenceException(message, cause: error);
    }
  }
}
