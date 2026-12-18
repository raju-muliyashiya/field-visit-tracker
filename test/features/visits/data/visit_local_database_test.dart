import 'dart:io';

import 'package:fieldline/core/database/app_database.dart';
import 'package:fieldline/core/errors/app_exceptions.dart';
import 'package:fieldline/features/visits/data/datasources/visit_local_datasource.dart';
import 'package:fieldline/features/visits/data/models/visit_model.dart';
import 'package:fieldline/features/visits/data/repositories/visit_repository_impl.dart';
import 'package:fieldline/features/visits/domain/entities/visit.dart';
import 'package:fieldline/features/visits/domain/repositories/visit_repository.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common/sqflite.dart';
import 'package:test/test.dart';

import '../../../support/visit_fixture.dart';
import '../../../support/sqflite_test_setup.dart';

void main() {
  initializeSqfliteForTests();

  group('Visit local database', () {
    late AppDatabase database;
    late VisitLocalDataSource localDataSource;
    late VisitRepository repository;

    setUp(() {
      database = AppDatabase(databasePath: inMemoryDatabasePath);
      localDataSource = VisitLocalDataSource(database);
      repository = VisitRepositoryImpl(localDataSource);
    });

    tearDown(() async {
      await localDataSource.dispose();
      await database.close();
    });

    test('saves and retrieves a visit with every field persisted', () async {
      final visit = buildVisit(
        id: 'visit-persisted',
        shopName: 'Lake Road Foods',
        outcome: VisitOutcome.followUpRequired,
        note: 'Send the revised price list.',
        createdAt: DateTime(2026, 12, 19, 14, 45),
        syncStatus: VisitSyncStatus.failed,
        retryCount: 2,
        lastSyncAttempt: DateTime(2026, 12, 19, 14, 47),
        lastSyncError: 'The sync request timed out.',
      );

      await repository.saveVisit(visit);

      final stored = await repository.getVisit(visit.id);
      expect(stored, equals(visit));

      final rows = await (await database.database).query('visits');
      expect(rows, hasLength(1));
      expect(rows.single['shop_name'], 'Lake Road Foods');
      expect(rows.single['outcome'], 'follow_up_required');
      expect(rows.single['local_day'], '2026-12-19');
      expect(rows.single['sync_status'], 'failed');
      expect(rows.single['retry_count'], 2);
      expect(rows.single['last_sync_error'], 'The sync request timed out.');
    });

    test('filters by the stored local calendar day', () async {
      final today = buildVisit(
        id: 'today',
        createdAt: DateTime(2026, 12, 19, 23, 59),
      );
      final yesterday = buildVisit(
        id: 'yesterday',
        createdAt: DateTime(2026, 12, 18, 23, 59),
      );
      final explicitLocalDay = buildVisit(
        id: 'explicit-local-day',
        createdAt: DateTime.utc(2026, 12, 19, 23, 30),
        localDay: '2026-12-19',
      );

      await repository.saveVisit(yesterday);
      await repository.saveVisit(today);
      await repository.saveVisit(explicitLocalDay);

      final visits = await repository.getVisitsForDay('2026-12-19');

      expect(
        visits.map((visit) => visit.id),
        containsAll(<String>['today', 'explicit-local-day']),
      );
      expect(visits.map((visit) => visit.id), isNot(contains('yesterday')));
      expect(visits, hasLength(2));
    });

    test('returns newest visits first', () async {
      await repository.saveVisit(
        buildVisit(id: 'earlier', createdAt: DateTime(2026, 12, 19, 9)),
      );
      await repository.saveVisit(
        buildVisit(id: 'later', createdAt: DateTime(2026, 12, 19, 17)),
      );

      final visits = await repository.getVisitsForDay('2026-12-19');

      expect(visits.map((visit) => visit.id), <String>['later', 'earlier']);
    });

    test('counts synchronization status across every stored day', () async {
      await repository.saveVisit(
        buildVisit(id: 'pending-today', createdAt: DateTime(2026, 12, 19, 9)),
      );
      await repository.saveVisit(
        buildVisit(
          id: 'failed-yesterday',
          createdAt: DateTime(2026, 12, 18, 17),
          syncStatus: VisitSyncStatus.failed,
          retryCount: 1,
        ),
      );
      await repository.saveVisit(
        buildVisit(
          id: 'synced-today',
          createdAt: DateTime(2026, 12, 19, 11),
          syncStatus: VisitSyncStatus.synced,
        ),
      );

      final counts = await repository.getSyncCounts();

      expect(counts.pending, 1);
      expect(counts.synced, 1);
      expect(counts.failed, 1);
      expect(counts.unsynced, 2);
    });

    test('watch emits only when the selected day changes', () async {
      final emissions = <List<VisitModel>>[];
      final subscription = localDataSource
          .watchVisitsForDay('2026-12-19')
          .listen(emissions.add);

      await _waitUntil(() => emissions.length == 1);

      await repository.saveVisit(
        buildVisit(id: 'watch-today', createdAt: DateTime(2026, 12, 19, 9)),
      );
      await _waitUntil(() => emissions.length == 2);

      await repository.markSynced('watch-today', DateTime(2026, 12, 19, 9, 1));
      await _waitUntil(() => emissions.length == 3);
      expect(emissions.last.single.syncStatus, VisitSyncStatus.synced);

      await repository.saveVisit(
        buildVisit(
          id: 'watch-yesterday',
          createdAt: DateTime(2026, 12, 18, 17),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emissions, hasLength(3));

      await subscription.cancel();
    });

    test('keeps the original row when a duplicate UUID is rejected', () async {
      final original = buildVisit(id: 'same-id', shopName: 'Original Shop');
      final duplicate = buildVisit(id: 'same-id', shopName: 'Duplicate Shop');

      await repository.saveVisit(original);

      await expectLater(
        repository.saveVisit(duplicate),
        throwsA(isA<VisitPersistenceException>()),
      );
      expect((await repository.getVisit('same-id'))?.shopName, 'Original Shop');
      expect(await repository.getVisitsForDay('2026-12-19'), hasLength(1));
    });

  });

  test('keeps visits after the database is closed and reopened', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fieldline_db_test_',
    );
    final databasePath = path.join(directory.path, 'visits.db');
    final visit = buildVisit(id: 'restart-safe', shopName: 'Restart Safe Shop');

    final firstDatabase = AppDatabase(databasePath: databasePath);
    final firstDataSource = VisitLocalDataSource(firstDatabase);
    final firstRepository = VisitRepositoryImpl(firstDataSource);
    await firstRepository.saveVisit(visit);
    await firstDataSource.dispose();
    await firstDatabase.close();

    final secondDatabase = AppDatabase(databasePath: databasePath);
    final secondDataSource = VisitLocalDataSource(secondDatabase);
    final secondRepository = VisitRepositoryImpl(secondDataSource);
    final restored = await secondRepository.getVisit(visit.id);

    expect(restored, equals(visit));

    await secondDataSource.dispose();
    await secondDatabase.close();
    await directory.delete(recursive: true);
  });
}

Future<void> _waitUntil(bool Function() condition) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    if (condition()) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  fail('The expected database stream emission did not arrive.');
}
