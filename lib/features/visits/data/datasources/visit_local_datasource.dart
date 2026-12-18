import 'dart:async';

import 'package:sqflite_common/sqflite.dart';

import '../../../../core/database/app_database.dart';
import '../../domain/entities/visit.dart';
import '../models/visit_model.dart';

class VisitLocalDataSource {
  VisitLocalDataSource(this._appDatabase);

  static const String _table = 'visits';

  final AppDatabase _appDatabase;
  final StreamController<void> _changes = StreamController<void>.broadcast();
  final Set<StreamController<Object?>> _watchControllers =
      <StreamController<Object?>>{};

   Completer<void>? _pendingChangeNotification;

  Stream<void> get changes => _changes.stream;

  Future<Database> get _database => _appDatabase.database;

  Stream<List<VisitModel>> watchVisitsForDay(String localDay) {
    return _watch(() => getVisitsForDay(localDay), equals: _sameVisits);
  }

  Stream<VisitSyncCounts> watchSyncCounts() {
    return _watch(getSyncCounts, equals: _sameCounts);
  }

  Stream<T> _watch<T>(
    Future<T> Function() load, {
    required bool Function(T previous, T next) equals,
  }) {
    late final StreamController<T> controller;
    StreamSubscription<void>? subscription;
    var requestNumber = 0;
    var hasValue = false;
    var emitNextValue = true;
    late T lastValue;

    Future<void> emit() async {
      final currentRequest = ++requestNumber;
      try {
        final value = await load();
        if (!controller.isClosed &&
            controller.hasListener &&
            currentRequest == requestNumber) {
          if (emitNextValue || !hasValue || !equals(lastValue, value)) {
            controller.add(value);
            lastValue = value;
            hasValue = true;
            emitNextValue = false;
          }
        }
      } on Object catch (error, stackTrace) {
        if (!controller.isClosed &&
            controller.hasListener &&
            currentRequest == requestNumber) {
          emitNextValue = true;
          controller.addError(error, stackTrace);
        }
      }
    }

    controller = StreamController<T>(
      onListen: () {
        unawaited(emit());
        subscription = _changes.stream.listen((_) => unawaited(emit()));
      },
      onCancel: () async {
        await subscription?.cancel();
        _watchControllers.remove(controller);
      },
    );
    _watchControllers.add(controller);
    return controller.stream;
  }

  bool _sameVisits(List<VisitModel> previous, List<VisitModel> next) {
    if (identical(previous, next)) {
      return true;
    }
    if (previous.length != next.length) {
      return false;
    }
    for (var index = 0; index < previous.length; index++) {
      if (previous[index] != next[index]) {
        return false;
      }
    }
    return true;
  }

  bool _sameCounts(VisitSyncCounts previous, VisitSyncCounts next) {
    return previous == next;
  }

  Future<List<VisitModel>> getVisitsForDay(String localDay) async {
    final database = await _database;
    final rows = await database.query(
      _table,
      where: 'local_day = ?',
      whereArgs: <Object?>[localDay],
      orderBy: 'created_at_ms DESC',
    );
    return rows.map(VisitModel.fromMap).toList(growable: false);
  }

  Future<VisitSyncCounts> getSyncCounts() async {
    final database = await _database;
    final rows = await database.rawQuery('''
      SELECT sync_status, COUNT(*) AS visit_count
      FROM visits
      GROUP BY sync_status
    ''');
    final counts = <VisitSyncStatus, int>{};
    for (final row in rows) {
      final statusValue = row['sync_status'];
      final count = row['visit_count'];
      if (statusValue is! String || count is! int) {
        throw const FormatException('Invalid synchronization count row.');
      }
      counts[VisitSyncStatus.fromStorage(statusValue)] = count;
    }
    return VisitSyncCounts(
      pending: counts[VisitSyncStatus.pending] ?? 0,
      synced: counts[VisitSyncStatus.synced] ?? 0,
      failed: counts[VisitSyncStatus.failed] ?? 0,
    );
  }

  Future<VisitModel?> getVisitById(String id) async {
    final database = await _database;
    final rows = await database.query(
      _table,
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return VisitModel.fromMap(rows.single);
  }

  Future<void> insertVisit(VisitModel visit) async {
    final database = await _database;
    await database.transaction((transaction) async {
      await transaction.insert(
        _table,
        visit.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    });
    _notifyChanged();
  }

  Future<List<VisitModel>> getSyncCandidates({int? maxRetryCount}) async {
    final database = await _database;
    final rows = maxRetryCount == null
        ? await database.rawQuery('''
              SELECT * FROM visits
              WHERE sync_status IN ('pending', 'failed')
              ORDER BY created_at_ms ASC
            ''')
        : await database.rawQuery(
            '''
              SELECT * FROM visits
              WHERE sync_status = 'pending'
                 OR (sync_status = 'failed' AND retry_count < ?)
              ORDER BY created_at_ms ASC
            ''',
            <Object?>[maxRetryCount],
          );
    return rows.map(VisitModel.fromMap).toList(growable: false);
  }

  Future<void> markVisitSynced(String id, DateTime attemptedAt) async {
    final database = await _database;
    final updated = await database.rawUpdate(
      '''
        UPDATE visits
        SET sync_status = ?,
            last_sync_attempt_ms = ?,
            last_sync_error = NULL
        WHERE id = ?
      ''',
      <Object?>[
        VisitSyncStatus.synced.storageValue,
        attemptedAt.millisecondsSinceEpoch,
        id,
      ],
    );
    if (updated > 0) {
      _notifyChanged();
    }
  }

  Future<void> markVisitFailed(String id, String message, DateTime attemptedAt) async {
    final database = await _database;
    final updated = await database.rawUpdate(
      '''
        UPDATE visits
        SET sync_status = ?,
            retry_count = retry_count + 1,
            last_sync_attempt_ms = ?,
            last_sync_error = ?
        WHERE id = ?
      ''',
      <Object?>[
        VisitSyncStatus.failed.storageValue,
        attemptedAt.millisecondsSinceEpoch,
        message,
        id,
      ],
    );
    if (updated > 0) {
      _notifyChanged();
    }
  }

  void _notifyChanged() {
    if (_changes.isClosed || _pendingChangeNotification != null) {
      return;
    }
    final notification = Completer<void>();
    _pendingChangeNotification = notification;
    scheduleMicrotask(() {
      _pendingChangeNotification = null;
      if (!_changes.isClosed) {
        _changes.add(null);
      }
      notification.complete();
    });
  }

  Future<void> dispose() async {
    for (final controller in _watchControllers.toList(growable: false)) {
      await controller.close();
    }
    _watchControllers.clear();
    await _changes.close();
  }
}
